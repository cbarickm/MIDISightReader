//
//  StaffView.swift
//  MIDISightReader
//

import SwiftUI

struct StaffView: View {
    let note: UInt32
    let feedbackText: String?

    private let staffLineSpacing: CGFloat = 12.0
    private let topMargin: CGFloat = 60.0
    private let leftPadding: CGFloat = 20.0
    private let clefRegionWidth: CGFloat = 60.0

    var body: some View {
        Canvas { context, size in
            let bottomLineY = topMargin + 4 * staffLineSpacing
            let noteX = leftPadding + clefRegionWidth + 28

            drawStaffLines(context: context, size: size, bottomLineY: bottomLineY)
            drawTrebleClef(context: context, bottomLineY: bottomLineY)
            drawNote(context: context, bottomLineY: bottomLineY, noteX: noteX, note: note)
        }
        .frame(height: topMargin + 4 * staffLineSpacing + 60)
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

    private func drawTrebleClef(context: GraphicsContext, bottomLineY: CGFloat) {
        let s = staffLineSpacing
        let gLineY = bottomLineY - s          // G4: 2nd line from bottom
        let cx = leftPadding + s * 1.5        // horizontal centre of the circle
        let r = s * 0.85                      // circle radius
        let k = CGFloat(0.5523)               // cubic bezier circle constant

        // --- 1. Circle around G line (4-segment bezier approximation) ---
        var circle = Path()
        circle.move(to: CGPoint(x: cx, y: gLineY - r))
        circle.addCurve(to: CGPoint(x: cx + r, y: gLineY),
                        control1: CGPoint(x: cx + k * r, y: gLineY - r),
                        control2: CGPoint(x: cx + r,     y: gLineY - k * r))
        circle.addCurve(to: CGPoint(x: cx, y: gLineY + r),
                        control1: CGPoint(x: cx + r,     y: gLineY + k * r),
                        control2: CGPoint(x: cx + k * r, y: gLineY + r))
        circle.addCurve(to: CGPoint(x: cx - r, y: gLineY),
                        control1: CGPoint(x: cx - k * r, y: gLineY + r),
                        control2: CGPoint(x: cx - r,     y: gLineY + k * r))
        circle.addCurve(to: CGPoint(x: cx, y: gLineY - r),
                        control1: CGPoint(x: cx - r,     y: gLineY - k * r),
                        control2: CGPoint(x: cx - k * r, y: gLineY - r))
        context.stroke(circle, with: .color(.primary), lineWidth: 1.8)

        // --- 2. Main vertical stroke (top to bottom, slight S-curve) ---
        var stroke = Path()
        stroke.move(to: CGPoint(x: cx, y: gLineY - s * 4.0))
        stroke.addCurve(to: CGPoint(x: cx, y: gLineY + s * 2.3),
                        control1: CGPoint(x: cx + s * 0.4, y: gLineY - s * 1.5),
                        control2: CGPoint(x: cx + s * 0.2, y: gLineY + s * 0.8))
        context.stroke(stroke, with: .color(.primary), lineWidth: 1.8)

        // --- 3. Top flag (curls right then hooks back down-left) ---
        var flag = Path()
        flag.move(to: CGPoint(x: cx, y: gLineY - s * 4.0))
        flag.addCurve(to: CGPoint(x: cx + s * 0.85, y: gLineY - s * 3.7),
                      control1: CGPoint(x: cx + s * 0.25, y: gLineY - s * 4.35),
                      control2: CGPoint(x: cx + s * 0.9,  y: gLineY - s * 4.2))
        flag.addCurve(to: CGPoint(x: cx + s * 0.4,  y: gLineY - s * 3.1),
                      control1: CGPoint(x: cx + s * 0.85, y: gLineY - s * 3.3),
                      control2: CGPoint(x: cx + s * 0.6,  y: gLineY - s * 3.0))
        context.stroke(flag, with: .color(.primary), lineWidth: 1.8)

        // --- 4. Bottom tail (curves left, loops under the staff) ---
        var tail = Path()
        tail.move(to: CGPoint(x: cx, y: gLineY + s * 2.3))
        tail.addCurve(to: CGPoint(x: cx - s * 0.5, y: gLineY + s * 2.0),
                      control1: CGPoint(x: cx + s * 0.35, y: gLineY + s * 2.9),
                      control2: CGPoint(x: cx - s * 0.55, y: gLineY + s * 2.8))
        tail.addCurve(to: CGPoint(x: cx + s * 0.1, y: gLineY + s * 1.3),
                      control1: CGPoint(x: cx - s * 0.7, y: gLineY + s * 1.5),
                      control2: CGPoint(x: cx - s * 0.1, y: gLineY + s * 1.1))
        context.stroke(tail, with: .color(.primary), lineWidth: 1.8)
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
        StaffView(note: 60, feedbackText: nil)        // C4
        StaffView(note: 64, feedbackText: "CORRECT")  // E4
        StaffView(note: 67, feedbackText: "INCORRECT") // G4
    }
    .padding()
}
