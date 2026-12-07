//
//  TypingNoteInput.swift
//  MIDISightReader
//
//  Lets a standard typing keyboard answer the drill:
//
//      F              -> F natural
//      UpArrow + F    -> F sharp
//      DownArrow + F  -> F flat
//
//  The arrows act as held modifiers: the accidental applies for as long as
//  the arrow is down, matching how a shift key behaves.
//

import Foundation

/// A note letter that can be typed on a standard keyboard.
enum NoteLetter: String, CaseIterable, Sendable {
    case c, d, e, f, g, a, b

    /// Pitch class of the natural note (C = 0 … B = 11).
    var pitchClass: Int {
        switch self {
        case .c: return 0
        case .d: return 2
        case .e: return 4
        case .f: return 5
        case .g: return 7
        case .a: return 9
        case .b: return 11
        }
    }

    /// Builds a letter from a typed character, or nil if it isn't a note letter.
    init?(character: Character) {
        guard let value = NoteLetter(rawValue: String(character).lowercased()) else {
            return nil
        }
        self = value
    }
}

/// The accidental applied to a typed letter.
enum NoteAccidental: Int, Sendable {
    case flat = -1
    case natural = 0
    case sharp = 1
}

extension NoteAccidental {
    /// Music glyph for display.
    var symbol: String {
        switch self {
        case .flat: return "\u{266D}"
        case .natural: return "\u{266E}"
        case .sharp: return "\u{266F}"
        }
    }
}

/// Pitch class (0…11) of a letter with an accidental applied.
func pitchClass(for letter: NoteLetter, accidental: NoteAccidental) -> Int {
    let raw = letter.pitchClass + accidental.rawValue
    return ((raw % 12) + 12) % 12
}

/// Whether the black keys are spelled as sharps (C♯) or flats (B♭).
enum SpellingPreference: String, Sendable {
    case sharps
    case flats
}

/// How a MIDI note number is spelled: a letter plus an accidental.
struct NoteSpelling: Equatable {
    var letter: NoteLetter
    var accidental: NoteAccidental

    /// Sharp spellings, for C, G and D major.
    private static let sharpTable: [NoteSpelling] = [
        NoteSpelling(letter: .c, accidental: .natural),   // 0
        NoteSpelling(letter: .c, accidental: .sharp),     // 1
        NoteSpelling(letter: .d, accidental: .natural),   // 2
        NoteSpelling(letter: .d, accidental: .sharp),     // 3
        NoteSpelling(letter: .e, accidental: .natural),   // 4
        NoteSpelling(letter: .f, accidental: .natural),   // 5
        NoteSpelling(letter: .f, accidental: .sharp),     // 6
        NoteSpelling(letter: .g, accidental: .natural),   // 7
        NoteSpelling(letter: .g, accidental: .sharp),     // 8
        NoteSpelling(letter: .a, accidental: .natural),   // 9
        NoteSpelling(letter: .a, accidental: .sharp),     // 10
        NoteSpelling(letter: .b, accidental: .natural)    // 11
    ]

    /// Flat spellings, for F and B♭ major.
    private static let flatTable: [NoteSpelling] = [
        NoteSpelling(letter: .c, accidental: .natural),   // 0
        NoteSpelling(letter: .d, accidental: .flat),      // 1
        NoteSpelling(letter: .d, accidental: .natural),   // 2
        NoteSpelling(letter: .e, accidental: .flat),      // 3
        NoteSpelling(letter: .e, accidental: .natural),   // 4
        NoteSpelling(letter: .f, accidental: .natural),   // 5
        NoteSpelling(letter: .g, accidental: .flat),      // 6
        NoteSpelling(letter: .g, accidental: .natural),   // 7
        NoteSpelling(letter: .a, accidental: .flat),      // 8
        NoteSpelling(letter: .a, accidental: .natural),   // 9
        NoteSpelling(letter: .b, accidental: .flat),      // 10
        NoteSpelling(letter: .b, accidental: .natural)    // 11
    ]

    init(letter: NoteLetter, accidental: NoteAccidental) {
        self.letter = letter
        self.accidental = accidental
    }

    /// Spelling of a MIDI note number, e.g. 61 -> C♯ in a sharp key,
    /// 70 -> B♭ in a flat one.
    init(note: UInt32, preferring preference: SpellingPreference = .sharps) {
        let pitchClass = Int(note % 12)
        self = preference == .flats
            ? NoteSpelling.flatTable[pitchClass]
            : NoteSpelling.sharpTable[pitchClass]
    }

    /// True when a typed letter and held accidental name this spelling.
    func matches(letter typedLetter: NoteLetter, accidental typedAccidental: NoteAccidental) -> Bool {
        letter == typedLetter && accidental == typedAccidental
    }

    /// Display name with accidental and octave, e.g. "C#4".
    func name(octave: Int) -> String {
        let base = letter.rawValue.uppercased()
        let suffix = accidental == .natural ? "" : accidental.symbol
        return "\(base)\(suffix)\(octave)"
    }
}
