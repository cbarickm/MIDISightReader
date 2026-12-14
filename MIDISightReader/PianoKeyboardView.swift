//
//  PianoKeyboardView.swift
//  MIDISightReader
//
//  The full 88-key board along the bottom of the window, with the key the drill
//  is asking for lit up.
//

import SwiftUI

struct PianoKeyboardView: View {
    /// The key the drill is asking the player to place on the staff.
    var highlightedNote: UInt32? = nil
    /// Keys currently held down on a MIDI controller, shown as a soft tint.
    var pressedNotes: Set<UInt32> = []
    var height: CGFloat = 96

    private var highlightedColour: Color { .accentColor }

    var body: some View {
        GeometryReader { proxy in
            let geometry = KeyboardGeometry(width: Double(proxy.size.width),
                                            height: Double(height))
            Canvas { context, _ in
                drawWhiteKeys(context: context, geometry: geometry)
                drawBlackKeys(context: context, geometry: geometry)
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityLabel("Piano keyboard")
    }

    private func drawWhiteKeys(context: GraphicsContext, geometry: KeyboardGeometry) {
        for note in pianoLowestNote...pianoHighestNote where isWhiteKey(note) {
            let frame = geometry.frame(for: note)
            let rect = CGRect(x: frame.x, y: 0, width: frame.width, height: frame.height)
            let path = Path(roundedRect: rect, cornerRadius: 2)
            let isLit = note == highlightedNote

            context.fill(path, with: .color(isLit ? highlightedColour : .white))
            context.stroke(path, with: .color(.black.opacity(0.35)), lineWidth: 0.8)

            if !isLit && pressedNotes.contains(note) {
                context.fill(path, with: .color(highlightedColour.opacity(0.25)))
            }

            // Octave marks under each C, so the player can find their place.
            if note % 12 == 0 {
                context.draw(
                    Text("C\(note / 12 - 1)")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(isLit ? Color.white : Color.black.opacity(0.45)),
                    at: CGPoint(x: rect.midX, y: rect.maxY - 9)
                )
            }
        }
    }

    private func drawBlackKeys(context: GraphicsContext, geometry: KeyboardGeometry) {
        for note in pianoLowestNote...pianoHighestNote where isBlackKey(note) {
            let frame = geometry.frame(for: note)
            let rect = CGRect(x: frame.x, y: 0, width: frame.width, height: frame.height)
            let path = Path(roundedRect: rect, cornerRadius: 2)
            let isLit = note == highlightedNote

            context.fill(path, with: .color(isLit ? highlightedColour : .black))

            if !isLit && pressedNotes.contains(note) {
                context.fill(path, with: .color(highlightedColour.opacity(0.45)))
            }
        }
    }
}

#Preview {
    VStack {
        PianoKeyboardView(highlightedNote: 60)
        PianoKeyboardView(highlightedNote: 66, pressedNotes: [64, 67])
    }
    .padding()
}
