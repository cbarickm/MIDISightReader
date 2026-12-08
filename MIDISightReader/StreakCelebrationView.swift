//
//  StreakCelebrationView.swift
//  MIDISightReader
//
//  The spinning note that marks a completed streak of correct answers.
//

import SwiftUI

struct StreakCelebrationView: View {
    /// A new value each time a run completes; nil before the first one.
    let celebration: StreakCelebration?

    @State private var kind: StreakNoteKind?
    @State private var spin: Double = 0
    @State private var scale: CGFloat = 0.35
    @State private var opacity: Double = 0

    var body: some View {
        ZStack {
            if let kind {
                NoteShape(kind: kind)
                    .frame(width: 72, height: 72)
                    .rotationEffect(.degrees(spin))
                    .scaleEffect(scale)
                    .opacity(opacity)
            }
        }
        .allowsHitTesting(false)
        .onChange(of: celebration) { _, newValue in
            guard let newValue else { return }
            play(newValue.kind)
        }
    }

    private func play(_ newKind: StreakNoteKind) {
        kind = newKind
        spin = 0
        scale = 0.35
        opacity = 0

        withAnimation(.easeOut(duration: 0.22)) {
            opacity = 1
            scale = 1
        }
        withAnimation(.easeInOut(duration: 0.9)) {
            spin = 360
        }

        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(900))
            withAnimation(.easeIn(duration: 0.28)) {
                opacity = 0
                scale = 1.5
            }
            try? await Task.sleep(for: .milliseconds(300))
            kind = nil
        }
    }
}

/// Draws the note itself from the shared vector geometry.
private struct NoteShape: View {
    let kind: StreakNoteKind

    var body: some View {
        Canvas { context, size in
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            let glyph = noteGlyph(kind, at: centre, height: size.height)
            context.fill(Path(ellipseIn: glyph.head), with: .color(.primary))
            for stroke in glyph.strokes {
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
    }
}
