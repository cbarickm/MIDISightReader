	//
//  NotePool.swift
//  MIDISightReader
//

private let midiNoteNames = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]

func midiNoteName(_ note: UInt32) -> String {
    let octave = Int(note / 12) - 1
    let name = midiNoteNames[Int(note % 12)]
    return "\(name)\(octave)"
}

// Returns diatonic step position relative to C4 (= 0).
// E4 (treble staff bottom line) = 2. Each step = half a staff-line-spacing.
// The spelling decides which line or space a black key sits on: F♯ is on the
// F line, B♭ on the B line. The default keeps the sharp reading used by the
// evaluation.
func staffPosition(for note: UInt32, spelling: SpellingPreference = .sharps) -> Int {
    let octave = Int(note / 12) - 1
    let diatonicInOctave: Int
    switch NoteSpelling(note: note, preferring: spelling).letter {
    case .c: diatonicInOctave = 0
    case .d: diatonicInOctave = 1
    case .e: diatonicInOctave = 2
    case .f: diatonicInOctave = 3
    case .g: diatonicInOctave = 4
    case .a: diatonicInOctave = 5
    case .b: diatonicInOctave = 6
    }
    return (octave - 4) * 7 + diatonicInOctave
}

/// The three groups shown in the Note Pool selector.
enum NotePoolGroup: String, CaseIterable, Identifiable, Sendable {
    case alfred = "Alfred's"
    case sightReading = "Sight Reading (SR)"
    case custom = "Custom Note Pools"

    var id: String { rawValue }
}

struct NotePool: Identifiable, Hashable {
    let title: String
    let notes: Set<UInt32>
    /// How black keys in this pool are spelled. Drives both the accidental
    /// glyph on the staff and which keystroke counts as a correct answer.
    var spelling: SpellingPreference = .sharps
    /// Fixed eight-note melodies, dealt in order instead of drawing notes at
    /// random. Empty means the pool shuffles its notes as before.
    var passages: [[UInt32]] = []
    /// Fixed chord passages: each step is one answer and may contain several
    /// simultaneous notes. Used by the C-position chord pool.
    var chordPassages: [[[UInt32]]] = []

    var id: String { title }

    /// True when the pool deals fixed passages rather than random notes.
    var isPreprogrammed: Bool { !passages.isEmpty || !chordPassages.isEmpty }

    /// Number of fixed passages in the pool (0 for random pools).
    var passageCount: Int {
        !chordPassages.isEmpty ? chordPassages.count : passages.count
    }

    /// Title shown in the Note Pool picker, with the passage count when the
    /// pool is pre-programmed.
    var pickerTitle: String {
        guard isPreprogrammed else { return title }
        let noun = passageCount == 1 ? "passage" : "passages"
        return "\(title) — \(passageCount) \(noun)"
    }

    /// Which dropdown group this pool belongs to.
    var group: NotePoolGroup {
        if title.hasPrefix("1A ·") || title.hasPrefix("1B ·") { return .alfred }
        if title.hasPrefix("SR ·") { return .sightReading }
        return .custom
    }

    /// Pools in one selector group, in their original order.
    static func pools(in group: NotePoolGroup) -> [NotePool] {
        allPools.filter { $0.group == group }
    }

    static let allPools: [NotePool] = [
        // MARK: Lesson Book 1A
        // Alfred 1A teaches three five-finger positions, in this order:
        // Middle C (both thumbs on C4), then C, then G. Where the book
        // introduces the right hand first and the left hand a lesson or two
        // later, the pools keep that order.
        NotePool(title: "1A · Middle C Position",
                 notes: [53, 55, 57, 59, 60, 62, 64, 65, 67]),
                 // LH: thumb C4 down to F3; RH: thumb C4 up to G4
        NotePool(title: "1A · Middle C Position - Melodic",
                 notes: [53, 55, 57, 59, 60, 62, 64, 65, 67],
                 passages: MelodicPassages.middleCPosition),
                 // Same nine keys, dealt as 50 fixed four-bar phrases in C major

        NotePool(title: "1A · C Position, RH",
                 notes: [60, 62, 64, 65, 67]),        // C4–G4
        NotePool(title: "1A · C Position, LH",
                 notes: [48, 50, 52, 53, 55]),        // C3–G3
        NotePool(title: "1A · C Position, Both Hands",
                 notes: [48, 50, 52, 53, 55,  60, 62, 64, 65, 67]),

        NotePool(title: "1A · G Position, RH",
                 notes: [67, 69, 71, 72, 74]),        // G4–D5
        NotePool(title: "1A · G Position, LH",
                 notes: [43, 45, 47, 48, 50]),        // G2–D3, low in the bass
        NotePool(title: "1A · G Position, Both Hands",
                 notes: [43, 45, 47, 48, 50,  67, 69, 71, 72, 74]),

        // MARK: Lesson Book 1B
        // 1B opens by moving the left hand up exactly one octave, which adds
        // D above middle C as the new note, then introduces Middle D, then
        // builds the C and G major scales from tetrachords.
        NotePool(title: "1B · G Position, LH (Octave Higher)",
                 notes: [55, 57, 59, 60, 62]),        // G3–D4
        NotePool(title: "1B · G Position, Both Hands",
                 notes: [55, 57, 59, 60, 62,  67, 69, 71, 72, 74]),
                 // LH: G3–D4, RH unchanged from 1A

        NotePool(title: "1B · Middle D Position",
                 notes: [55, 57, 59, 60, 62,  64, 65, 67, 69]),
                 // Both thumbs on D4: LH down to G3, RH up to A4

        NotePool(title: "1B · C Major Scale",
                 notes: [48, 50, 52, 53, 55, 57, 59, 60, 62, 64, 65, 67, 69, 71, 72]),

        NotePool(title: "1B · G Major Scale",
                 notes: [55, 57, 59, 60, 62, 64, 66, 67]),
                 // G3–G4 with F♯

        // MARK: Full range
        NotePool(title: "Treble Notes",
                 notes: [60, 62, 64, 65, 67, 69, 71, 72, 74, 76, 77, 79, 81]),
                 // C4–A5, the white keys of C major only
        NotePool(title: "Upper Treble",
                 notes: [71, 72, 74, 76, 77, 79, 81]),
                 // B4–A5, the top of that range: B4 C5 D5 E5 F5 G5 A5
        // MARK: Below middle C
        NotePool(title: "C2 to C3",
                 notes: [36, 38, 40, 41, 43, 45, 47, 48]),
                 // C2–C3, the octave below the bass staff's lower half:
                 // C2 D2 E2 F2 G2 A2 B2 C3 — two ledger lines under the staff
        NotePool(title: "Bass Notes",
                 notes: [48, 50, 52, 53, 55, 57, 59, 60]),
                 // C3–C4, the octave below middle C: C3 D3 E3 F3 G3 A3 B3 C4
        NotePool(title: "Bass Notes (Upper)",
                 notes: [55, 57, 59, 60]),
                 // G3–C4, the top half of that octave: G3 A3 B3 C4
        NotePool(title: "Bass Notes (Lower)",
                 notes: [48, 50, 52, 53]),
                 // C3–F3, the bottom half: C3 D3 E3 F3

        // MARK: Sight-reading drills
        // Graded exercise pools mirroring the progression of free online
        // sight-reading curricula (sight-reading-practice.app, epiano.org,
        // pebblepiano.com, songtive.com, clefsight.com) and the historical
        // public-domain Sight Reading Exercises Op.45 (Sartorio/Schäfer).
        // Each pool deals original four-bar phrases from SightReadingPassages.
        NotePool(title: "SR · Treble 5 Notes (C4–G4)",
                 notes: [60, 62, 64, 65, 67],
                 passages: SightReadingPassages.trebleFive),
        NotePool(title: "SR · Bass 5 Notes (C3–G3)",
                 notes: [48, 50, 52, 53, 55],
                 passages: SightReadingPassages.bassFive),
        NotePool(title: "SR · Treble Staff (E4–F5)",
                 notes: [64, 65, 67, 69, 71, 72, 74, 76, 77],
                 passages: SightReadingPassages.trebleStaff),
        NotePool(title: "SR · Bass Staff (G2–A3)",
                 notes: [43, 45, 47, 48, 50, 52, 53, 55, 57],
                 passages: SightReadingPassages.bassStaff),
        NotePool(title: "SR · Steps & Skips (Treble, C4–C5)",
                 notes: [60, 62, 64, 65, 67, 69, 71, 72],
                 passages: SightReadingPassages.stepsSkipsTreble),
        NotePool(title: "SR · Steps & Skips (Bass, C3–B3)",
                 notes: [48, 50, 52, 53, 55, 57, 59],
                 passages: SightReadingPassages.stepsSkipsBass),
        NotePool(title: "SR · Ledger Lines (Treble, A3–C6)",
                 notes: [57, 59, 60, 62, 64, 65, 67, 69, 71, 72, 74, 76, 77, 79, 81, 83, 84],
                 passages: SightReadingPassages.ledgerTreble),
        NotePool(title: "SR · Grand Staff (C3–C5)",
                 notes: [48, 50, 52, 53, 55, 57, 59, 60, 62, 64, 65, 67, 69, 71, 72],
                 passages: SightReadingPassages.grandStaff),
        NotePool(title: "SR · Accidentals · F♯ (G Major)",
                 notes: [55, 57, 59, 60, 62, 64, 66, 67],
                 spelling: .sharps,
                 passages: SightReadingPassages.gMajorAccidentals),
        NotePool(title: "SR · Accidentals · B♭ (F Major)",
                 notes: [53, 55, 57, 58, 60, 62, 64, 65],
                 spelling: .flats,
                 passages: SightReadingPassages.fMajorAccidentals),

        // MARK: Custom chord pool
        // C position in both hands, with simultaneous notes: each step is a
        // single note or a 2-3 note chord, read and played together.
        NotePool(title: "Custom · C Position Chords (Both Hands)",
                 notes: [48, 50, 52, 53, 55, 60, 62, 64, 65, 67],
                 chordPassages: ChordPassages.cPositionChords),

        // MARK: Practice extras beyond the 1A/1B positions
        NotePool(title: "Extra · C-Position, RH Octave", notes: [60, 62, 64, 65, 67, 69, 71, 72]),
        NotePool(title: "Extra · C-Position, LH Octave", notes: [48, 50, 52, 53, 55, 57, 59, 60]),
        NotePool(title: "Extra · G Major, RH Octave", notes: [67, 69, 71, 72, 74, 76, 78, 79]),
        NotePool(title: "Extra · F Position, RH (Level 2)", notes: [65, 67, 69, 70, 72], spelling: .flats)
    ]
}
