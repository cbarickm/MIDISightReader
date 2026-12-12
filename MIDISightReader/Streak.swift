//
//  Streak.swift
//  MIDISightReader
//
//  Consecutive-correct tracking, the milestone that fires on every eighth
//  correct answer, and the vector note glyph that celebrates it.
//

import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// A run of consecutive correct answers.
struct StreakTracker: Equatable {
    /// Correct answers in the current run.
    private(set) var current = 0
    /// How many times a run has reached `streakLength`.
    private(set) var completedRuns = 0
    /// Totals for the session, independent of the current run.
    private(set) var correctTotal = 0
    private(set) var missedTotal = 0

    /// Correct answers needed to complete a run.
    static let streakLength = 8

    /// Records a correct answer. Returns the note to celebrate with when this
    /// answer completes a run, or nil on ordinary answers.
    mutating func recordCorrect() -> StreakNoteKind? {
        current += 1
        correctTotal += 1
        guard current % StreakTracker.streakLength == 0 else { return nil }
        completedRuns += 1
        return completedRuns == 1 ? .eighth : .quarter
    }

    /// A wrong answer ends the run and counts against the session totals.
    mutating func recordWrong() {
        current = 0
        missedTotal += 1
    }

    /// Clears the run, the completed-run count and both totals, as if the
    /// session had just started — so the next run of eight celebrates with an
    /// eighth note again.
    mutating func reset() {
        self = StreakTracker()
    }

    /// Correct answers still needed to complete the current run.
    var remaining: Int {
        StreakTracker.streakLength - (current % StreakTracker.streakLength)
    }
}

/// Which note marks a completed run: an eighth note the first time, a quarter
/// note from the second time on.
enum StreakNoteKind: Int, Equatable, Sendable {
    case eighth
    case quarter
}

/// A one-shot celebration the UI plays when a run completes.
struct StreakCelebration: Equatable, Identifiable {
    let id = UUID()
    let kind: StreakNoteKind
}

// MARK: - Glyph

/// A filled note head plus the strokes that make up the rest of the note.
struct NoteGlyph {
    var head: CGRect
    var strokes: [GlyphStroke]
}

/// Vector geometry for an eighth or quarter note, sized to `height` and
/// centred on `centre`. Fractions of the height keep it crisp at any zoom.
func noteGlyph(_ kind: StreakNoteKind,
               at centre: CGPoint,
               height: CGFloat) -> NoteGlyph {
    let h = height
    let headWidth = 0.55 * h
    let headHeight = 0.38 * h
    let headCentre = CGPoint(x: centre.x - 0.12 * h, y: centre.y + 0.28 * h)
    let head = CGRect(x: headCentre.x - headWidth / 2,
                      y: headCentre.y - headHeight / 2,
                      width: headWidth,
                      height: headHeight)

    // The stem rises from the right edge of the head.
    let stemX = headCentre.x + headWidth / 2 - 0.02 * h
    let stemBottom = headCentre.y
    let stemTop = centre.y - 0.50 * h
    let stemWidth = max(1.2, 0.045 * h)

    var strokes = [
        GlyphStroke(commands: [
            .move(CGPoint(x: stemX, y: stemBottom)),
            .line(CGPoint(x: stemX, y: stemTop))
        ], lineWidth: stemWidth)
    ]

    if kind == .eighth {
        // Flag: curls out from the top of the stem and drops back in.
        strokes.append(GlyphStroke(commands: [
            .move(CGPoint(x: stemX, y: stemTop)),
            .curve(to: CGPoint(x: stemX + 0.30 * h, y: stemTop + 0.24 * h),
                   control1: CGPoint(x: stemX + 0.26 * h, y: stemTop - 0.02 * h),
                   control2: CGPoint(x: stemX + 0.34 * h, y: stemTop + 0.10 * h)),
            .curve(to: CGPoint(x: stemX + 0.10 * h, y: stemTop + 0.36 * h),
                   control1: CGPoint(x: stemX + 0.24 * h, y: stemTop + 0.32 * h),
                   control2: CGPoint(x: stemX + 0.17 * h, y: stemTop + 0.34 * h))
        ], lineWidth: stemWidth))
    }

    return NoteGlyph(head: head, strokes: strokes)
}
