//
//  AccidentalGlyph.swift
//  MIDISightReader
//
//  Vector shapes for ♯ ♭ ♮. Drawn as paths rather than text so the signs render
//  identically at every zoom and never depend on a font shipping the glyphs.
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

    switch accidental {
    case .sharp:
        return [
            GlyphStroke(commands: [
                .move(CGPoint(x: x - 0.22 * s, y: y - 0.60 * s)),
                .line(CGPoint(x: x - 0.22 * s, y: y + 0.60 * s))
            ], lineWidth: 1.5),
            GlyphStroke(commands: [
                .move(CGPoint(x: x + 0.22 * s, y: y - 0.60 * s)),
                .line(CGPoint(x: x + 0.22 * s, y: y + 0.60 * s))
            ], lineWidth: 1.5),
            GlyphStroke(commands: [
                .move(CGPoint(x: x - 0.52 * s, y: y - 0.16 * s)),
                .line(CGPoint(x: x + 0.52 * s, y: y - 0.34 * s))
            ], lineWidth: 1.9),
            GlyphStroke(commands: [
                .move(CGPoint(x: x - 0.52 * s, y: y + 0.34 * s)),
                .line(CGPoint(x: x + 0.52 * s, y: y + 0.16 * s))
            ], lineWidth: 1.9)
        ]

    case .flat:
        return [
            GlyphStroke(commands: [
                .move(CGPoint(x: x - 0.10 * s, y: y - 0.75 * s)),
                .line(CGPoint(x: x - 0.10 * s, y: y + 0.50 * s))
            ], lineWidth: 1.6),
            GlyphStroke(commands: [
                .move(CGPoint(x: x - 0.10 * s, y: y - 0.75 * s)),
                .curve(to: CGPoint(x: x + 0.42 * s, y: y - 0.30 * s),
                       control1: CGPoint(x: x + 0.24 * s, y: y - 0.75 * s),
                       control2: CGPoint(x: x + 0.42 * s, y: y - 0.55 * s)),
                .curve(to: CGPoint(x: x - 0.10 * s, y: y + 0.05 * s),
                       control1: CGPoint(x: x + 0.42 * s, y: y - 0.12 * s),
                       control2: CGPoint(x: x + 0.16 * s, y: y + 0.05 * s))
            ], lineWidth: 1.6)
        ]

    case .natural:
        return [
            GlyphStroke(commands: [
                .move(CGPoint(x: x - 0.22 * s, y: y - 0.28 * s)),
                .line(CGPoint(x: x - 0.22 * s, y: y + 0.62 * s))
            ], lineWidth: 1.5),
            GlyphStroke(commands: [
                .move(CGPoint(x: x + 0.22 * s, y: y - 0.62 * s)),
                .line(CGPoint(x: x + 0.22 * s, y: y + 0.28 * s))
            ], lineWidth: 1.5),
            GlyphStroke(commands: [
                .move(CGPoint(x: x - 0.48 * s, y: y - 0.28 * s)),
                .line(CGPoint(x: x + 0.22 * s, y: y - 0.40 * s))
            ], lineWidth: 1.7),
            GlyphStroke(commands: [
                .move(CGPoint(x: x - 0.22 * s, y: y + 0.28 * s)),
                .line(CGPoint(x: x + 0.48 * s, y: y + 0.16 * s))
            ], lineWidth: 1.7)
        ]
    }
}
