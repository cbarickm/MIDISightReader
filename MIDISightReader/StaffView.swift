//
//  StaffView.swift
//  MIDISightReader
//

import SwiftUI

struct StaffView: View {
    /// The measure being read, drawn left to right. Each element is one step:
    /// a single note or a chord of simultaneous notes.
    let groups: [[UInt32]]
    /// Which step of that measure the player must answer now.
    let currentIndex: Int
    let feedbackText: String?
    let showBassStaff: Bool

    /// Display magnification. Geometry is laid out in logical points and scaled
    /// by the canvas transform, so every proportion below stays scale-independent.
    var scale: CGFloat = 1.0

    /// How black keys are spelled in the current pool, which decides whether an
    /// accidental sign is drawn and whether it is a sharp or a flat.
    var spelling: SpellingPreference = .sharps

    /// When on, only the note being answered is drawn, so nothing on the staff
    /// gives the answer away.
    var hideOtherNotes: Bool = false

    /// Lowest diatonic position the current pool can ask for. The canvas is
    /// sized from it rather than from the measure on screen, so deep ledger
    /// lines never clip and the staff does not resize between measures.
    var deepestPoolPosition: Int? = nil

    /// Place-the-note mode: the target is hidden and the player clicks a
    /// position on the staff instead, so nothing drawn here gives the answer.
    var placementMode: Bool = false
    /// Where the last click landed, and whether it was right — drives the mark.
    var placedPosition: Int? = nil
    var placedCorrect: Bool = true
    /// Called with the diatonic position of a click, in placement mode only.
    var onPlace: ((Int) -> Void)? = nil

    /// When the current answer feedback began; nil when nothing is playing.
    @State private var feedbackStartedAt: Date?

    private let staffLineSpacing: CGFloat = 12.0
    private let topMargin: CGFloat = 60.0
    /// Headroom above the staff so high ledger-line notes and their spark
    /// burst are not clipped by the top of the canvas.
    private let canvasTopPadding: CGFloat = 24.0
    private let leftPadding: CGFloat = 20.0
    private let clefRegionWidth: CGFloat = 60.0

    /// Diatonic position of each staff's lowest line, in `staffPosition(for:)` terms.
    private let trebleBottomPosition = 2    // E4
    private let bassBottomPosition = -10    // G2
    /// Half-steps (staff steps) from the lowest line to the highest: four lines apart.
    private let staffSpan = 8

    /// Barlines come from the note values: every step is drawn as a quarter
    /// note (or quarter-note chord), in 4/4, so a bar closes every four steps.
    private let beatsPerBar: Double = 4
    private let noteBeats: Double = 1

    /// Notes below middle C belong to the bass staff when one is shown.
    private let bassCutoff: UInt32 = 60

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0,
                                paused: feedbackStartedAt == nil)) { timeline in
            Canvas { context, size in
                context.scaleBy(x: scale, y: scale)
                // Everything below is laid out from the top of the staff area,
                // so shift the whole picture down into the headroom.
                context.translateBy(x: 0, y: canvasTopPadding)
                // The canvas is `scale` times the logical layout, so divide before
                // laying anything out or the staff lines would run off the view.
                let logicalWidth = size.width / scale

                let trebleBottomY = topMargin + 4 * staffLineSpacing
                let feedback = currentFeedback(at: timeline.date)

                let gLineY     = trebleBottomY - staffLineSpacing
                let clefHeight = (gLineY - (topMargin - staffLineSpacing)) / 0.6511 * 1.242
                let clefWidth  = clefHeight * (95.116 / 153.12)
                let clefRect   = CGRect(x: leftPadding, y: gLineY - 0.6511 * clefHeight,
                                        width: clefWidth, height: clefHeight)
                context.draw(context.resolve(Image("Treble_clef")), in: clefRect)

                drawStaffLines(context: context, width: logicalWidth, bottomLineY: trebleBottomY)

                var bassBottomY: CGFloat? = nil
                if showBassStaff {
                    let staffGap        = staffLineSpacing * 2
                    let bottomY         = trebleBottomY + staffGap + 4 * staffLineSpacing
                    let bassFLineY      = bottomY - 3 * staffLineSpacing
                    let bassClefHeight  = (bottomY - bassFLineY) / (1.0 - 0.3372) * 0.80
                    let bassClefWidth   = bassClefHeight * (41.161 / 47.605)
                    let bassClefTop     = bassFLineY - 0.3372 * bassClefHeight
                    let bassClefRect    = CGRect(x: leftPadding, y: bassClefTop,
                                                width: bassClefWidth, height: bassClefHeight)
                    context.draw(context.resolve(Image("Bass_clef")), in: bassClefRect)
                    drawStaffLines(context: context, width: logicalWidth, bottomLineY: bottomY)
                    bassBottomY = bottomY
                }

                // Lay the measure out across the staff: the first step starts a
                // fixed inset after the clef, the last stops short of the edge.
                let firstNoteX = leftPadding + clefRegionWidth + 28
                let lastNoteX = logicalWidth - leftPadding - 24
                let count = max(groups.count, 1)
                let step = count > 1 ? (lastNoteX - firstNoteX) / CGFloat(count - 1) : 0

                // Barlines fall where the accumulated note values close a bar.
                for x in barlineXPositions(noteCount: groups.count,
                                           firstNoteX: firstNoteX,
                                           lastNoteX: lastNoteX,
                                           rightLimit: logicalWidth - leftPadding,
                                           beatsPerBar: beatsPerBar,
                                           noteBeats: noteBeats) {
                    drawBarline(context: context, x: x,
                                trebleBottomY: trebleBottomY, bassBottomY: bassBottomY)
                }

                // Draw the steps last so they sit on top of both staves. Left-hand
                // notes are placed on the bass staff; middle C and above use treble.
                for (index, group) in groups.enumerated() {
                    // In focus mode the staff shows nothing but the step to play.
                    if hideOtherNotes && index != currentIndex { continue }
                    // Placing a note means the note itself must not be visible —
                    // and neither may notes already answered, or they read as
                    // answers still sitting on the staff.
                    if placementMode { continue }
                    let noteX = firstNoteX + CGFloat(index) * step
                    // Steps already answered fade back; the step being asked and
                    // the ones still to read stay fully visible to read ahead.
                    let noteOpacity = index < currentIndex ? 0.25 : 1.0
                    let noteFeedback = index == currentIndex ? feedback : NoteFeedback()
                    drawGroup(context: context,
                              group: group,
                              noteX: noteX,
                              noteOpacity: noteOpacity,
                              feedback: noteFeedback,
                              trebleBottomY: trebleBottomY,
                              bassBottomY: bassBottomY)
                }

                // The player's click, drawn in the slot the note belongs in so
                // the mark lands where they pointed, not where the answer is.
                if placementMode, let placedPosition {
                    let markX = firstNoteX + CGFloat(currentIndex) * step
                    drawPlacementMark(context: context,
                                      position: placedPosition,
                                      noteX: markX,
                                      trebleBottomY: trebleBottomY,
                                      bassBottomY: bassBottomY,
                                      feedback: feedback,
                                      correct: placedCorrect)
                }
            }
        }
        .frame(height: (showBassStaff
            ? topMargin + canvasTopPadding + 10 * staffLineSpacing + bottomClearance
            : topMargin + canvasTopPadding + 4 * staffLineSpacing + bottomClearance) * scale)
        .gesture(SpatialTapGesture().onEnded { value in
            guard placementMode, let onPlace else { return }
            onPlace(clickedPosition(at: value.location))
        })
        .overlay(alignment: .bottom) {
            if let text = feedbackText {
                Text(text)
                    .font(.system(size: 28 * scale, weight: .bold))
                    .foregroundStyle(text == "CORRECT" ? Color.green : Color.red)
                    .padding(.bottom, 4 * scale)
            }
        }
        .onChange(of: feedbackText) { _, newValue in
            feedbackStartedAt = newValue == nil ? nil : Date()
        }
    }

    /// Motion for the note at this frame, or a still note when idle.
    private func currentFeedback(at date: Date) -> NoteFeedback {
        guard let started = feedbackStartedAt, let text = feedbackText else {
            return NoteFeedback()
        }
        return noteFeedback(elapsed: date.timeIntervalSince(started), correct: text == "CORRECT")
    }

    private func drawStaffLines(context: GraphicsContext, width: CGFloat, bottomLineY: CGFloat) {
        context.stroke(
            staffLinePath(width: width, bottomLineY: bottomLineY),
            with: .color(.primary),
            lineWidth: 1.2
        )
    }

    private func staffLinePath(width: CGFloat, bottomLineY: CGFloat) -> Path {
        var path = Path()
        for i in 0..<5 {
            let y = bottomLineY - CGFloat(i) * staffLineSpacing
            path.move(to: CGPoint(x: leftPadding, y: y))
            path.addLine(to: CGPoint(x: width - leftPadding, y: y))
        }
        return path
    }

    /// Vertical position of a diatonic step for a staff whose lowest line is
    /// `bottomPosition` and sits at `bottomLineY`. Y grows downward, so steps
    /// above the lowest line subtract half a line spacing each.
    private func yPosition(for position: Int, bottomLineY: CGFloat, bottomPosition: Int) -> CGFloat {
        bottomLineY - CGFloat(position - bottomPosition) * (staffLineSpacing / 2)
    }

    /// Room below the staves: the deepest ledger-line note the pool can ask
    /// for, plus its spark burst and the note head's half-height. Never less
    /// than the 60 pt the staff reserved before, so existing pools keep their
    /// exact layout.
    private var bottomClearance: CGFloat {
        let allNotes = groups.flatMap { $0 }
        let lowest = deepestPoolPosition ?? allNotes.map { staffPosition(for: $0, spelling: spelling) }.min() ?? 0
        let bottomPosition = showBassStaff ? bassBottomPosition : trebleBottomPosition
        let drop = CGFloat(max(0, bottomPosition - lowest)) * (staffLineSpacing / 2)
        return max(60, drop + 44)
    }

    /// Diatonic position of a click, converting from view points — which carry
    /// the display scale — back into the canvas's logical coordinates. Named
    /// apart from `staffPosition(for:)`: a member sharing that base name shadows
    /// the global function everywhere else in this type.
    private func clickedPosition(at location: CGPoint) -> Int {
        staffPositionForClick(atY: Double(location.y / scale - canvasTopPadding),
                              trebleBottomY: Double(topMargin + 4 * staffLineSpacing),
                              spacing: Double(staffLineSpacing),
                              trebleBottomPosition: trebleBottomPosition)
    }

    /// The note the player placed, in green or red, with the same burst and
    /// shake the name-the-note drill uses for its feedback.
    private func drawPlacementMark(context: GraphicsContext,
                                   position: Int,
                                   noteX: CGFloat,
                                   trebleBottomY: CGFloat,
                                   bassBottomY: CGFloat?,
                                   feedback: NoteFeedback,
                                   correct: Bool) {
        let note = naturalNote(atStaffPosition: position)
        let onBass = bassBottomY != nil && note < bassCutoff
        let bottomY = onBass ? (bassBottomY ?? trebleBottomY) : trebleBottomY
        let bottomPosition = onBass ? bassBottomPosition : trebleBottomPosition
        let y = yPosition(for: position, bottomLineY: bottomY, bottomPosition: bottomPosition)

        // Ledger lines are staff furniture: they stay put while the mark moves.
        drawLedgerLines(context: context, position: position, bottomLineY: bottomY,
                        bottomPosition: bottomPosition, noteX: noteX)

        let colour = correct ? Color.green : Color.red
        let centre = CGPoint(x: noteX + feedback.offsetX, y: y)

        context.drawLayer { layer in
            layer.opacity = feedback.opacity
            layer.translateBy(x: centre.x, y: centre.y)
            layer.scaleBy(x: feedback.scale, y: feedback.scale)
            layer.translateBy(x: -centre.x, y: -centre.y)

            let head = CGRect(x: centre.x - 5.5, y: centre.y - 4, width: 11, height: 8)
            layer.fill(Path(ellipseIn: head), with: .color(colour))

            var stem = Path()
            stem.move(to: CGPoint(x: centre.x + 4.5, y: centre.y))
            stem.addLine(to: CGPoint(x: centre.x + 4.5, y: centre.y - staffLineSpacing * 3.5))
            layer.stroke(stem, with: .color(colour), lineWidth: 1.4)
        }

        // A right answer sparks; a wrong one only shakes, so the two never look
        // alike even with the sound off.
        if correct, let burst = feedback.burst {
            drawBurst(context: context, centre: CGPoint(x: noteX, y: y), progress: burst)
        }
    }

    /// Draws one step: normally a single note, or a chord of simultaneous
    /// notes. Notes below middle C go on the bass staff when it is shown;
    /// middle C and above go on the treble staff.
    private func drawGroup(context: GraphicsContext,
                           group: [UInt32],
                           noteX: CGFloat,
                           noteOpacity: Double,
                           feedback: NoteFeedback,
                           trebleBottomY: CGFloat,
                           bassBottomY: CGFloat?) {
        let sorted = group.sorted()
        var bassNotes: [UInt32] = []
        var trebleNotes: [UInt32] = []
        if bassBottomY != nil {
            for note in sorted {
                if note < bassCutoff { bassNotes.append(note) } else { trebleNotes.append(note) }
            }
        } else {
            trebleNotes = sorted
        }
        if !trebleNotes.isEmpty {
            drawChordOnStaff(context: context,
                             notes: trebleNotes,
                             bottomLineY: trebleBottomY,
                             bottomPosition: trebleBottomPosition,
                             noteX: noteX,
                             noteOpacity: noteOpacity,
                             feedback: feedback)
        }
        if !bassNotes.isEmpty, let bassBottomY {
            drawChordOnStaff(context: context,
                             notes: bassNotes,
                             bottomLineY: bassBottomY,
                             bottomPosition: bassBottomPosition,
                             noteX: noteX,
                             noteOpacity: noteOpacity,
                             feedback: feedback)
        }

        if let burst = feedback.burst {
            let ys = sorted.map { note -> CGFloat in
                let onBass = bassBottomY != nil && note < bassCutoff
                let bottomY = onBass ? (bassBottomY ?? trebleBottomY) : trebleBottomY
                let bottomPos = onBass ? bassBottomPosition : trebleBottomPosition
                return yPosition(for: staffPosition(for: note, spelling: spelling),
                                 bottomLineY: bottomY, bottomPosition: bottomPos)
            }
            let minY = ys.min() ?? 0
            let maxY = ys.max() ?? 0
            drawBurst(context: context,
                      centre: CGPoint(x: noteX, y: (minY + maxY) / 2),
                      progress: burst)
        }
    }

    /// Draws one chord (one or more notes) on a single staff with a shared
    /// stem, proper accidental columns, and the answer feedback applied to the
    /// whole chord as one object.
    private func drawChordOnStaff(context: GraphicsContext,
                                  notes: [UInt32],
                                  bottomLineY: CGFloat,
                                  bottomPosition: Int,
                                  noteX: CGFloat,
                                  noteOpacity: Double,
                                  feedback: NoteFeedback) {
        let items: [(note: UInt32, position: Int, accidental: NoteAccidental)] = notes.sorted().map { note in
            let noteSpelling = NoteSpelling(note: note, preferring: spelling)
            return (note, staffPosition(for: note, spelling: spelling), noteSpelling.accidental)
        }
        guard !items.isEmpty else { return }

        let noteHeadWidth: CGFloat = 11
        let noteHeadHeight: CGFloat = 8
        let middlePosition = bottomPosition + 4
        let s = staffLineSpacing

        // Noteheads a second apart are offset sideways so they do not overlap,
        // as in engraved sheet music. Alternate sides in a cluster of seconds.
        var headX: [CGFloat] = Array(repeating: noteX, count: items.count)
        var lastOffset: CGFloat = 0
        for i in 1..<items.count {
            if items[i].position - items[i - 1].position == 1 {
                let offset: CGFloat = lastOffset == 0 ? 0.55 * noteHeadWidth : 0
                headX[i] = noteX + offset
                lastOffset = offset
            } else {
                lastOffset = 0
            }
        }

        let ys = items.map { yPosition(for: $0.position, bottomLineY: bottomLineY, bottomPosition: bottomPosition) }
        let minY = ys.min() ?? 0
        let maxY = ys.max() ?? 0
        let centre = CGPoint(x: noteX, y: (minY + maxY) / 2)

        // Stem direction: the note farthest from the middle line decides; a
        // tie (including a single note on the middle line) points down.
        let maxUp = items.map { $0.position - middlePosition }.max() ?? 0
        let maxDown = items.map { middlePosition - $0.position }.max() ?? 0
        let stemUp = maxDown > maxUp

        // Accidentals: highest accidental closest to the noteheads (column 0);
        // lower ones shift left when a glyph would collide vertically.
        var accidentalColumns: [Int: Int] = [:]
        var columns: [[Int]] = []
        let accidentalIndices = items.indices
            .filter { items[$0].accidental != .natural }
            .sorted { items[$0].position > items[$1].position }
        for idx in accidentalIndices {
            let pos = items[idx].position
            var placed = false
            for col in columns.indices {
                if columns[col].allSatisfy({ abs($0 - pos) >= 5 }) {
                    columns[col].append(pos)
                    accidentalColumns[idx] = col
                    placed = true
                    break
                }
            }
            if !placed {
                accidentalColumns[idx] = columns.count
                columns.append([pos])
            }
        }

        // Ledger lines are staff furniture: they stay put while the chord moves.
        for (i, item) in items.enumerated() {
            drawLedgerLines(context: context, position: item.position, bottomLineY: bottomLineY,
                            bottomPosition: bottomPosition, noteX: headX[i])
        }

        let accidentalColumnWidth = 1.0 * s + 0.15 * s
        let accidentalGap = 0.20 * s

        context.drawLayer { layer in
            layer.opacity = feedback.opacity * noteOpacity
            layer.translateBy(x: feedback.offsetX, y: 0)
            layer.translateBy(x: centre.x, y: centre.y)
            layer.scaleBy(x: feedback.scale, y: feedback.scale)
            layer.translateBy(x: -centre.x, y: -centre.y)

            // Accidentals sit immediately left of their notehead, in columns.
            for (i, item) in items.enumerated() {
                guard item.accidental != .natural, let col = accidentalColumns[i] else { continue }
                let rightExtent = accidentalRightExtent(item.accidental) * s
                let centreX = headX[i] - noteHeadWidth / 2 - accidentalGap - rightExtent
                    - CGFloat(col) * accidentalColumnWidth
                drawAccidental(item.accidental, context: layer, at: CGPoint(x: centreX, y: ys[i]))
            }

            // Noteheads.
            for (i, _) in items.enumerated() {
                let rect = CGRect(x: headX[i] - noteHeadWidth / 2,
                                  y: ys[i] - noteHeadHeight / 2,
                                  width: noteHeadWidth,
                                  height: noteHeadHeight)
                layer.fill(Path(ellipseIn: rect), with: .color(.primary))
            }

            // One shared stem for the chord.
            let stemX: CGFloat
            let stemStartY: CGFloat
            let stemEndY: CGFloat
            if stemUp {
                stemX = (headX.max() ?? noteX) + noteHeadWidth / 2 - 1
                stemStartY = maxY
                stemEndY = minY - s * 3.5
            } else {
                stemX = (headX.min() ?? noteX) - noteHeadWidth / 2 + 1
                stemStartY = minY
                stemEndY = maxY + s * 3.5
            }
            var stemPath = Path()
            stemPath.move(to: CGPoint(x: stemX, y: stemStartY))
            stemPath.addLine(to: CGPoint(x: stemX, y: stemEndY))
            layer.stroke(stemPath, with: .color(.primary), lineWidth: 1.4)
        }
    }

    /// How far an accidental extends to the right of its centre, in staff
    /// spaces, so its right edge can sit a fixed gap from the notehead.
    private func accidentalRightExtent(_ accidental: NoteAccidental) -> CGFloat {
        switch accidental {
        case .sharp: return 0.48
        case .flat: return 0.36
        case .natural: return 0.45
        }
    }

    /// A barline joining the five lines of each visible staff.
    private func drawBarline(context: GraphicsContext, x: CGFloat,
                             trebleBottomY: CGFloat, bassBottomY: CGFloat?) {
        var path = Path()
        path.move(to: CGPoint(x: x, y: trebleBottomY - 4 * staffLineSpacing))
        path.addLine(to: CGPoint(x: x, y: trebleBottomY))
        if let bassBottomY {
            path.move(to: CGPoint(x: x, y: bassBottomY - 4 * staffLineSpacing))
            path.addLine(to: CGPoint(x: x, y: bassBottomY))
        }
        context.stroke(path, with: .color(.primary), lineWidth: 1.2)
    }

    /// Stamp an accidental sign from its vector strokes, so it stays crisp at
    /// every zoom and never depends on a font carrying the glyph.
    private func drawAccidental(_ accidental: NoteAccidental,
                                context: GraphicsContext,
                                at centre: CGPoint) {
        for stroke in accidentalGlyph(accidental, at: centre, spacing: staffLineSpacing) {
            var path = Path()
            for command in stroke.commands {
                switch command {
                case .move(let point):
                    path.move(to: point)
                case .line(let point):
                    path.addLine(to: point)
                case .curve(let to, let control1, let control2):
                    path.addCurve(to: to, control1: control1, control2: control2)
                }
            }
            context.stroke(path, with: .color(.primary), lineWidth: stroke.lineWidth)
        }
    }

    /// Sparks flying out from the note head when the answer is right.
    private func drawBurst(context: GraphicsContext, centre: CGPoint, progress: Double) {
        guard progress < 1 else { return }
        var spark = context
        spark.opacity = 1 - progress

        let count = 12
        let maxRadius: CGFloat = 34
        for i in 0..<count {
            let angle = Double(i) * (2 * Double.pi / Double(count)) + 0.35
            // Vary the reach so the ring doesn't look mechanical.
            let reach = CGFloat(0.7 + 0.3 * sin(Double(i) * 2.399))
            let radius = CGFloat(progress) * maxRadius * reach
            let x = centre.x + CGFloat(cos(angle)) * radius
            let y = centre.y + CGFloat(sin(angle)) * radius
            let size = CGFloat(4 * (1 - progress)) + 1
            let rect = CGRect(x: x - size / 2, y: y - size / 2, width: size, height: size)
            spark.fill(Path(ellipseIn: rect), with: .color(.primary))
        }
    }

    private func drawLedgerLines(context: GraphicsContext,
                                 position: Int,
                                 bottomLineY: CGFloat,
                                 bottomPosition: Int,
                                 noteX: CGFloat) {
        let ledgerHalfWidth: CGFloat = 10
        let topPosition = bottomPosition + staffSpan

        func drawLedger(at step: Int) {
            let y = yPosition(for: step, bottomLineY: bottomLineY, bottomPosition: bottomPosition)
            context.stroke(Path { path in
                path.move(to: CGPoint(x: noteX - ledgerHalfWidth, y: y))
                path.addLine(to: CGPoint(x: noteX + ledgerHalfWidth, y: y))
            }, with: .color(.primary), lineWidth: 1.2)
        }

        // Below the staff: the first ledger sits two steps under the lowest line.
        if position <= bottomPosition - 2 {
            var step = bottomPosition - 2
            while step >= position {
                drawLedger(at: step)
                step -= 2
            }
        }

        // Above the staff: the first ledger sits two steps over the highest line.
        if position >= topPosition + 2 {
            var step = topPosition + 2
            while step <= position {
                drawLedger(at: step)
                step += 2
            }
        }
    }
}

#Preview {
    VStack {
        StaffView(groups: [[60], [62], [64], [65], [67], [69], [71], [72]], currentIndex: 0,
                  feedbackText: nil, showBassStaff: false)      // a full treble measure
        StaffView(groups: [[48], [50], [52], [53], [55], [57], [59], [60]], currentIndex: 3,
                  feedbackText: "INCORRECT", showBassStaff: true) // bass measure, mid-bar
        StaffView(groups: [[67]], currentIndex: 0,
                  feedbackText: "CORRECT", showBassStaff: false)  // single-note pool
        StaffView(groups: [[43], [45], [47], [48], [50]], currentIndex: 4,
                  feedbackText: nil, showBassStaff: true)         // short measure
        StaffView(groups: [[60, 64, 67], [62], [64, 67], [60], [48, 52, 55], [50], [53], [55]],
                  currentIndex: 0, feedbackText: nil, showBassStaff: true) // chords
    }
    .padding()
}
