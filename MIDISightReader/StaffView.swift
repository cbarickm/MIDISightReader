//
//  StaffView.swift
//  MIDISightReader
//

import SwiftUI

struct StaffView: View {
    let note: UInt32
    let feedbackText: String?
    let showBassStaff: Bool

    /// Display magnification. Geometry is laid out in logical points and scaled
    /// by the canvas transform, so every proportion below stays scale-independent.
    var scale: CGFloat = 1.0

    private let staffLineSpacing: CGFloat = 12.0
    private let topMargin: CGFloat = 60.0
    private let leftPadding: CGFloat = 20.0
    private let clefRegionWidth: CGFloat = 60.0

    /// Diatonic position of each staff's lowest line, in `staffPosition(for:)` terms.
    private let trebleBottomPosition = 2    // E4
    private let bassBottomPosition = -10    // G2
    /// Half-steps (staff steps) from the lowest line to the highest: four lines apart.
    private let staffSpan = 8

    /// Notes below middle C belong to the bass staff when one is shown.
    private let bassCutoff: UInt32 = 60

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: scale, y: scale)
            // The canvas is `scale` times the logical layout, so divide before
            // laying anything out or the staff lines would run off the view.
            let logicalWidth = size.width / scale

            let trebleBottomY = topMargin + 4 * staffLineSpacing
            let noteX = leftPadding + clefRegionWidth + 28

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

            // Draw the note last so it sits on top of both staves. Left-hand
            // notes are placed on the bass staff; middle C and above use treble.
            if let bassBottomY, note < bassCutoff {
                drawNote(context: context, bottomLineY: bassBottomY,
                         bottomPosition: bassBottomPosition, noteX: noteX, note: note)
            } else {
                drawNote(context: context, bottomLineY: trebleBottomY,
                         bottomPosition: trebleBottomPosition, noteX: noteX, note: note)
            }
        }
        .frame(height: (showBassStaff
            ? topMargin + 10 * staffLineSpacing + 60
            : topMargin + 4 * staffLineSpacing + 60) * scale)
        .overlay(alignment: .bottom) {
            if let text = feedbackText {
                Text(text)
                    .font(.system(size: 28 * scale, weight: .bold))
                    .foregroundStyle(text == "CORRECT" ? Color.green : Color.red)
                    .padding(.bottom, 4 * scale)
            }
        }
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

    private func drawNote(context: GraphicsContext,
                          bottomLineY: CGFloat,
                          bottomPosition: Int,
                          noteX: CGFloat,
                          note: UInt32) {
        let position = staffPosition(for: note)
        let noteY = yPosition(for: position, bottomLineY: bottomLineY, bottomPosition: bottomPosition)

        drawLedgerLines(context: context, position: position, bottomLineY: bottomLineY,
                        bottomPosition: bottomPosition, noteX: noteX)

        let noteHeadWidth: CGFloat = 11
        let noteHeadHeight: CGFloat = 8
        let noteHeadRect = CGRect(
            x: noteX - noteHeadWidth / 2,
            y: noteY - noteHeadHeight / 2,
            width: noteHeadWidth,
            height: noteHeadHeight
        )
        context.fill(Path(ellipseIn: noteHeadRect), with: .color(.primary))

        // Stem up below the middle line, down at or above it.
        let middlePosition = bottomPosition + 4
        let stemUp = position < middlePosition
        if stemUp {
            let stemX = noteX + noteHeadWidth / 2 - 1
            let stemPath = Path { p in
                p.move(to: CGPoint(x: stemX, y: noteY))
                p.addLine(to: CGPoint(x: stemX, y: noteY - staffLineSpacing * 3.5))
            }
            context.stroke(stemPath, with: .color(.primary), lineWidth: 1.4)
        } else {
            let stemX = noteX - noteHeadWidth / 2 + 1
            let stemPath = Path { p in
                p.move(to: CGPoint(x: stemX, y: noteY))
                p.addLine(to: CGPoint(x: stemX, y: noteY + staffLineSpacing * 3.5))
            }
            context.stroke(stemPath, with: .color(.primary), lineWidth: 1.4)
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
        StaffView(note: 60, feedbackText: nil,          showBassStaff: false) // C4
        StaffView(note: 67, feedbackText: "INCORRECT",  showBassStaff: false) // G4
        StaffView(note: 48, feedbackText: "CORRECT",    showBassStaff: true)  // C3, bass staff
        StaffView(note: 43, feedbackText: nil,          showBassStaff: true)  // G2, lowest bass line
    }
    .padding()
}
