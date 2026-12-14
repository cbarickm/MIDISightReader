//
//  DrillMode.swift
//  MIDISightReader
//

import Foundation

/// The two directions the drill can run.
enum DrillMode: String, CaseIterable, Identifiable, Sendable {
    /// A note is drawn on the staff; the player names it.
    case nameTheNote
    /// A key is lit on the keyboard; the player places that note on the staff.
    case placeTheNote

    var id: String { rawValue }

    var title: String {
        switch self {
        case .nameTheNote: return "Name the note"
        case .placeTheNote: return "Place the note"
        }
    }

    /// One line telling the player what to do right now.
    var instruction: String {
        switch self {
        case .nameTheNote:
            return "Type a note letter  ·  hold ↑ for ♯  ·  hold ↓ for ♭"
        case .placeTheNote:
            return "Click the staff to place the lit key  ·  hold ↑ for ♯  ·  hold ↓ for ♭"
        }
    }
}
