//
//  AccidentalGlyph.swift
//  MIDISightReader
//
//  Vector shapes for ♯ ♭ ♮. Drawn as paths rather than text so the signs render
//  identically at every zoom and never depend on a font shipping the glyphs.
//
//  Proportions follow standard music engraving (cf. Gould, Behind Bars, and
//  the SMuFL accidental registration): a sharp and natural are about 2.5
//  staff spaces tall, a flat's loop is centred on the notehead's line/space
//  with its stem rising about 2.5 spaces, and all three are centred on the
//  notehead vertically. The old glyphs were only ~1.2 spaces tall and the flat
//  stem ran well below its loop.
//

import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

enum GlyphCommand: Equatable {
    case move(CGPoint)
    case line(CGPoint)
    case curve(to: CGPoint, control1: CGPoint, control2: CGPoint)

    /// Every point this command touches, including control points.
    var points: [CGPoint] {
        switch self {
        case .move(let p), .line(let p):
            return [p]
        case .curve(let to, let c1, let c2):
            return [to, c1, c2]
        }
    }
}

struct GlyphStroke: Equatable {
    var commands: [GlyphCommand]
    var lineWidth: CGFloat
}

/// Strokes for an accidental centred on `centre`, sized against `spacing`
/// (one staff line gap). Widths and offsets are fractions of the spacing so
/// the sign keeps its proportions at any zoom.
func accidentalGlyph(_ accidental: NoteAccidental,
                     at centre: CGPoint,
                     spacing: CGFloat) -> [GlyphStroke] {
    let s = spacing
    let x = centre.x
    let y = centre.y
    // Stroke weights scale with the staff; never thinner than a staff line.
    let thin = max(1.2, 0.14 * s)
    let thick = max(1.4, 0.16 * s)

    switch accidental {
    case .sharp:
        // Two vertical stems crossed by two bars that rise to the right.
        // Total height ~2.5 spaces, centred on the notehead's line or space.
        return [
            GlyphStroke(commands: [
                .move(CGPoint(x: x - 0.20 * s, y: y - 1.25 * s)),
                .line(CGPoint(x: x - 0.20 * s, y: y + 1.25 * s))
            ], lineWidth: thin),
            GlyphStroke(commands: [
                .move(CGPoint(x: x + 0.20 * s, y: y - 1.25 * s)),
                .line(CGPoint(x: x + 0.20 * s, y: y + 1.25 * s))
            ], lineWidth: thin),
            GlyphStroke(commands: [
                .move(CGPoint(x: x - 0.48 * s, y: y - 0.38 * s)),
                .line(CGPoint(x: x + 0.48 * s, y: y - 0.62 * s))
            ], lineWidth: thick),
            GlyphStroke(commands: [
                .move(CGPoint(x: x - 0.48 * s, y: y + 0.62 * s)),
                .line(CGPoint(x: x + 0.48 * s, y: y + 0.38 * s))
            ], lineWidth: thick)
        ]

    case .flat:
        // Stem rises ~2.5 spaces; the loop is centred on the notehead and
        // closes back onto the stem at its bottom (no descender below it).
        return [
            GlyphStroke(commands: [
                .move(CGPoint(x: x - 0.22 * s, y: y - 1.55 * s)),
                .line(CGPoint(x: x - 0.22 * s, y: y + 0.50 * s))
            ], lineWidth: thin),
            GlyphStroke(commands: [
                .move(CGPoint(x: x - 0.22 * s, y: y - 0.50 * s)),
                .curve(to: CGPoint(x: x + 0.36 * s, y: y),
                       control1: CGPoint(x: x + 0.20 * s, y: y - 0.50 * s),
                       control2: CGPoint(x: x + 0.36 * s, y: y - 0.24 * s)),
                .curve(to: CGPoint(x: x - 0.22 * s, y: y + 0.50 * s),
                       control1: CGPoint(x: x + 0.36 * s, y: y + 0.24 * s),
                       control2: CGPoint(x: x + 0.14 * s, y: y + 0.50 * s))
            ], lineWidth: thick)
        ]

    case .natural:
        // Two offset verticals joined by two rising bars, ~2.5 spaces tall.
        return [
            GlyphStroke(commands: [
                .move(CGPoint(x: x - 0.20 * s, y: y - 0.45 * s)),
                .line(CGPoint(x: x - 0.20 * s, y: y + 1.25 * s))
            ], lineWidth: thin),
            GlyphStroke(commands: [
                .move(CGPoint(x: x + 0.20 * s, y: y - 1.25 * s)),
                .line(CGPoint(x: x + 0.20 * s, y: y + 0.45 * s))
            ], lineWidth: thin),
            GlyphStroke(commands: [
                .move(CGPoint(x: x - 0.45 * s, y: y - 0.45 * s)),
                .line(CGPoint(x: x + 0.20 * s, y: y - 0.65 * s))
            ], lineWidth: thick),
            GlyphStroke(commands: [
                .move(CGPoint(x: x - 0.20 * s, y: y + 0.65 * s)),
                .line(CGPoint(x: x + 0.45 * s, y: y + 0.45 * s))
            ], lineWidth: thick)
        ]
    }
}
