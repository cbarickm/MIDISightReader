//
//  StaffView.swift
//  MIDISightReader
//

import SwiftUI

struct StaffView: View {
    /// The measure being read, drawn left to right.
    let notes: [UInt32]
    /// Which note of that measure the player must answer now.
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

    /// Barlines come from the note values: every note is drawn as a quarter
    /// note, in 4/4, so a bar closes every four notes.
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

                // Lay the measure out across the staff: the first note starts a
                // fixed inset after the clef, the last stops short of the edge.
                let firstNoteX = leftPadding + clefRegionWidth + 28
                let lastNoteX = logicalWidth - leftPadding - 24
                let count = max(notes.count, 1)
                let step = count > 1 ? (lastNoteX - firstNoteX) / CGFloat(count - 1) : 0

                // Barlines fall where the accumulated note values close a bar.
                for x in barlineXPositions(noteCount: notes.count,
                                           firstNoteX: firstNoteX,
                                           lastNoteX: lastNoteX,
                                           rightLimit: logicalWidth - leftPadding,
                                           beatsPerBar: beatsPerBar,
                                           noteBeats: noteBeats) {
                    drawBarline(context: context, x: x,
                                trebleBottomY: trebleBottomY, bassBottomY: bassBottomY)
                }

                // Draw the notes last so they sit on top of both staves. Left-hand
                // notes are placed on the bass staff; middle C and above use treble.
                for (index, note) in notes.enumerated() {
                    // In focus mode the staff shows nothing but the note to play.
                    if hideOtherNotes && index != currentIndex { continue }
                    // Placing a note means the note itself must not be visible —
                    // and neither may notes already answered, or they read as
                    // answers still sitting on the staff.
                    if placementMode { continue }
                    let noteX = firstNoteX + CGFloat(index) * step
                    // Notes already answered fade back; the note being asked and
                    // the ones still to read stay fully visible to read ahead.
                    let noteOpacity = index < currentIndex ? 0.25 : 1.0
                    let noteFeedback = index == currentIndex ? feedback : NoteFeedback()

                    if let bassBottomY, note < bassCutoff {
                        drawNote(context: context, bottomLineY: bassBottomY,
                                 bottomPosition: bassBottomPosition, noteX: noteX,
                                 note: note, noteOpacity: noteOpacity,
                                 feedback: noteFeedback)
                    } else {
                        drawNote(context: context, bottomLineY: trebleBottomY,
                                 bottomPosition: trebleBottomPosition, noteX: noteX,
                                 note: note, noteOpacity: noteOpacity,
                                 feedback: noteFeedback)
                    }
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
        let lowest = deepestPoolPosition ?? notes.map { staffPosition(for: $0, spelling: spelling) }.min() ?? 0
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

    private func drawNote(context: GraphicsContext,
                          bottomLineY: CGFloat,
                          bottomPosition: Int,
                          noteX: CGFloat,
                          note: UInt32,
                          noteOpacity: Double = 1,
                          feedback: NoteFeedback) {
        let position = staffPosition(for: note, spelling: spelling)
        let noteY = yPosition(for: position, bottomLineY: bottomLineY, bottomPosition: bottomPosition)

        // Ledger lines are staff furniture: they stay put while the note moves.
        drawLedgerLines(context: context, position: position, bottomLineY: bottomLineY,
                        bottomPosition: bottomPosition, noteX: noteX)

        let noteHeadWidth: CGFloat = 11
        let noteHeadHeight: CGFloat = 8
        let centre = CGPoint(x: noteX + feedback.offsetX, y: noteY)
        let noteSpelling = NoteSpelling(note: note, preferring: spelling)

        context.drawLayer { layer in
            layer.opacity = feedback.opacity * noteOpacity
            // Scale about the note head so it grows and collapses in place.
            layer.translateBy(x: centre.x, y: centre.y)
            layer.scaleBy(x: feedback.scale, y: feedback.scale)
            layer.translateBy(x: -centre.x, y: -centre.y)

            let headRect = CGRect(x: centre.x - noteHeadWidth / 2,
                                  y: centre.y - noteHeadHeight / 2,
                                  width: noteHeadWidth,
                                  height: noteHeadHeight)
            layer.fill(Path(ellipseIn: headRect), with: .color(.primary))

            // The accidental sits in its own column, left of the note head,
            // and shares the head's motion during feedback.
            if noteSpelling.accidental != .natural {
                drawAccidental(noteSpelling.accidental,
                               context: layer,
                               at: CGPoint(x: centre.x - noteHeadWidth / 2 - 11,
                                           y: centre.y))
            }

            // Stem up below the middle line, down at or above it.
            let middlePosition = bottomPosition + 4
            let stemUp = position < middlePosition
            if stemUp {
                let stemX = centre.x + noteHeadWidth / 2 - 1
                let stemPath = Path { p in
                    p.move(to: CGPoint(x: stemX, y: centre.y))
                    p.addLine(to: CGPoint(x: stemX, y: centre.y - staffLineSpacing * 3.5))
                }
                layer.stroke(stemPath, with: .color(.primary), lineWidth: 1.4)
            } else {
                let stemX = centre.x - noteHeadWidth / 2 + 1
                let stemPath = Path { p in
                    p.move(to: CGPoint(x: stemX, y: centre.y))
                    p.addLine(to: CGPoint(x: stemX, y: centre.y + staffLineSpacing * 3.5))
                }
                layer.stroke(stemPath, with: .color(.primary), lineWidth: 1.4)
            }
        }

        if let burst = feedback.burst {
            drawBurst(context: context, centre: CGPoint(x: noteX, y: noteY), progress: burst)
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
        StaffView(notes: [60, 62, 64, 65, 67, 69, 71, 72], currentIndex: 0,
                  feedbackText: nil, showBassStaff: false)      // a full treble measure
        StaffView(notes: [48, 50, 52, 53, 55, 57, 59, 60], currentIndex: 3,
                  feedbackText: "INCORRECT", showBassStaff: true) // bass measure, mid-bar
        StaffView(notes: [67], currentIndex: 0,
                  feedbackText: "CORRECT", showBassStaff: false)  // single-note pool
        StaffView(notes: [43, 45, 47, 48, 50], currentIndex: 4,
                  feedbackText: nil, showBassStaff: true)         // short measure
    }
    .padding()
}
