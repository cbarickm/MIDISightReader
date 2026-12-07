//
//  StaffView.swift
//  MIDISightReader
//

import SwiftUI

struct StaffView: View {
    let note: UInt32
    let feedbackText: String?
    let showBassStaff: Bool

    private let staffLineSpacing: CGFloat = 12.0
    private let topMargin: CGFloat = 60.0
    private let leftPadding: CGFloat = 20.0
    private let clefRegionWidth: CGFloat = 60.0

    var body: some View {
        Canvas { context, size in
            let bottomLineY = topMargin + 4 * staffLineSpacing
            let noteX = leftPadding + clefRegionWidth + 28

            let gLineY     = bottomLineY - staffLineSpacing
            let clefHeight = (gLineY - (topMargin - staffLineSpacing)) / 0.6511 * 1.242
            let clefWidth  = clefHeight * (95.116 / 153.12)
            let clefRect   = CGRect(x: leftPadding, y: gLineY - 0.6511 * clefHeight,
                                    width: clefWidth, height: clefHeight)
            context.draw(context.resolve(Image("Treble_clef")), in: clefRect)

            drawStaffLines(context: context, size: size, bottomLineY: bottomLineY)
            drawNote(context: context, bottomLineY: bottomLineY, noteX: noteX, note: note)

            // Bass staff
            if showBassStaff {
                let staffGap        = staffLineSpacing * 2
                let bassBottomLineY = bottomLineY + staffGap + 4 * staffLineSpacing
                let bassFLineY      = bassBottomLineY - 3 * staffLineSpacing
                let bassClefHeight  = (bassBottomLineY - bassFLineY) / (1.0 - 0.3372) * 0.80
                let bassClefWidth   = bassClefHeight * (41.161 / 47.605)
                let bassClefTop     = bassFLineY - 0.3372 * bassClefHeight
                let bassClefRect    = CGRect(x: leftPadding, y: bassClefTop,
                                            width: bassClefWidth, height: bassClefHeight)
                context.draw(context.resolve(Image("Bass_clef")), in: bassClefRect)
                drawStaffLines(context: context, size: size, bottomLineY: bassBottomLineY)
            }
        }
        .frame(height: showBassStaff
            ? topMargin + 10 * staffLineSpacing + 60
            : topMargin + 4 * staffLineSpacing + 60)
        .overlay(alignment: .bottom) {
            if let text = feedbackText {
                Text(text)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(text == "CORRECT" ? Color.green : Color.red)
                    .padding(.bottom, 4)
            }
        }
    }

    private func drawStaffLines(context: GraphicsContext, size: CGSize, bottomLineY: CGFloat) {
        let lineContext = context
        lineContext.stroke(
            staffLinePath(size: size, bottomLineY: bottomLineY),
            with: .color(.primary),
            lineWidth: 1.2
        )
    }

    private func staffLinePath(size: CGSize, bottomLineY: CGFloat) -> Path {
        var path = Path()
        for i in 0..<5 {
            let y = bottomLineY - CGFloat(i) * staffLineSpacing
            path.move(to: CGPoint(x: leftPadding, y: y))
            path.addLine(to: CGPoint(x: size.width - leftPadding, y: y))
        }
        return path
    }

    private func drawNote(context: GraphicsContext, bottomLineY: CGFloat, noteX: CGFloat, note: UInt32) {
        let position = staffPosition(for: note)
        let middleCY = bottomLineY + staffLineSpacing
        let noteY = middleCY - CGFloat(position) * (staffLineSpacing / 2)

        drawLedgerLines(context: context, position: position, noteX: noteX, middleCY: middleCY)

        let noteHeadWidth: CGFloat = 11
        let noteHeadHeight: CGFloat = 8
        let noteHeadRect = CGRect(
            x: noteX - noteHeadWidth / 2,
            y: noteY - noteHeadHeight / 2,
            width: noteHeadWidth,
            height: noteHeadHeight
        )
        context.fill(Path(ellipseIn: noteHeadRect), with: .color(.primary))

        // Stem up when below middle line (B4 = position 6), down when at or above
        let stemUp = position < 6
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

    private func drawLedgerLines(context: GraphicsContext, position: Int, noteX: CGFloat, middleCY: CGFloat) {
        let ledgerHalfWidth: CGFloat = 10

        // Below staff: ledger lines at even positions from 0 downward
        if position <= 0 {
            let lowest = position % 2 == 0 ? position : position + 1
            var p = 0
            while p >= lowest {
                let y = middleCY - CGFloat(p) * (staffLineSpacing / 2)
                context.stroke(Path { path in
                    path.move(to: CGPoint(x: noteX - ledgerHalfWidth, y: y))
                    path.addLine(to: CGPoint(x: noteX + ledgerHalfWidth, y: y))
                }, with: .color(.primary), lineWidth: 1.2)
                p -= 2
            }
        }

        // Above staff: ledger lines at even positions from 12 upward
        if position >= 12 {
            let highest = position % 2 == 0 ? position : position - 1
            var p = 12
            while p <= highest {
                let y = middleCY - CGFloat(p) * (staffLineSpacing / 2)
                context.stroke(Path { path in
                    path.move(to: CGPoint(x: noteX - ledgerHalfWidth, y: y))
                    path.addLine(to: CGPoint(x: noteX + ledgerHalfWidth, y: y))
                }, with: .color(.primary), lineWidth: 1.2)
                p += 2
            }
        }
    }
}

#Preview {
    VStack {
        StaffView(note: 60, feedbackText: nil,         showBassStaff: false) // C4
        StaffView(note: 64, feedbackText: "CORRECT",  showBassStaff: false) // E4
        StaffView(note: 67, feedbackText: "INCORRECT", showBassStaff: false) // G4
    }
    .padding()
}
