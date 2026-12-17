//
//  MIDIManager.swift
//  MIDISightReader
//

import CoreMIDI
import Foundation
import Observation

@Observable
final class MIDIManager {
    var feedbackText: String? = nil
    var isConnected: Bool = false
    var currentPool: Set<UInt32> = NotePool.allPools[0].notes {
        didSet { dealNewMeasure() }
    }
    var currentSpelling: SpellingPreference = NotePool.allPools[0].spelling
    /// Fixed melodies for the selected pool; empty means notes are drawn at random.
    private var currentPassages: [[UInt32]] = []
    /// Fixed chord passages for the selected pool (each step is 1+ notes).
    private var currentChordPassages: [[[UInt32]]] = []
    /// Shuffled non-repeating order for the selected pool's passages.
    private var passageDeck = PassageDeck()

    /// Switches to a pool: its notes, its spelling and its passages. The notes
    /// are set last because that assignment deals the first bar.
    func select(_ pool: NotePool) {
        cancelChordCollection()
        currentPassages = pool.passages
        currentChordPassages = pool.chordPassages
        var generator = SystemRandomNumberGenerator()
        passageDeck.reset(count: pool.passageCount, using: &generator)
        currentSpelling = pool.spelling
        currentPool = pool.notes
    }

    /// Which direction the drill runs. Switching discards the current bar so
    /// the player never carries a half-answered measure across modes.
    var mode: DrillMode = .nameTheNote {
        didSet { if mode != oldValue { beginNewTask() } }
    }

    /// Where the last staff click landed (diatonic position) and whether it was
    /// right — the staff draws its mark from these in place-the-note mode. The
    /// mark lives on the measure, so advancing or restarting the bar clears it.
    var placedPosition: Int? { measure.placedPosition }
    var placedCorrect: Bool { measure.placedCorrect }

    /// Consecutive-correct tracking.
    private(set) var streak = StreakTracker()
    /// Set when a run completes; the view plays it once and ignores repeats.
    private(set) var celebration: StreakCelebration?

    var streakCount: Int { streak.current }
    var completedStreaks: Int { streak.completedRuns }
    var correctCount: Int { streak.correctTotal }
    var missedCount: Int { streak.missedTotal }
    /// The bar of notes being read, one step per correct answer. A step is a
    /// single note or a chord.
    private(set) var measure = Measure()
    /// The notes the player must answer right now (one note, or a chord).
    var currentGroup: [UInt32] {
        mode == .evaluation ? [evaluationNote] : (measure.currentGroup ?? [60])
    }
    /// The lowest note of the current prompt, for single-note callers.
    var currentNote: UInt32 { currentGroup.first ?? 60 }
    var activeNotes: Set<UInt32> = []

    // MARK: Evaluation run

    /// Per-note scoring for the current evaluation, emptied on mode change.
    private(set) var evaluationStats = EvaluationStats()
    /// The note the run is asking for; replaced after every right answer.
    private(set) var evaluationNote: UInt32 = 60
    /// When the prompt appeared, so the right answer can be timed.
    private var promptStartedAt = Date()

    /// Logs every input and judgement into the audio log, so a silent-audio
    /// report shows exactly which keypress reached the manager and how it was
    /// judged. The log rotates on size, so nothing is lost by being verbose.
    private func logInput(_ message: String) {
        AudioLog.shared.write(message)
    }

    var evaluationProgress: Int { evaluationStats.completed }
    var evaluationFinished: Bool { mode == .evaluation && evaluationStats.finished }

    nonisolated let audioEngine = AudioEngine()

    private var client: MIDIClientRef = 0
    private var inputPort: MIDIPortRef = 0

    init() {
        setupMIDI()
        dealNewMeasure()
    }

    /// Deals the next bar: the pool's next fixed chord passage, next fixed
    /// melody, or eight notes drawn at random from its notes. Fixed passages
    /// come from a shuffled deck, so none repeats until the whole pool has
    /// been cycled through.
    private func dealNewMeasure() {
        var generator = SystemRandomNumberGenerator()
        if !currentChordPassages.isEmpty {
            let index = passageDeck.next(count: currentChordPassages.count, using: &generator)
            measure = Measure(groups: currentChordPassages[index])
            return
        }
        if !currentPassages.isEmpty {
            let index = passageDeck.next(count: currentPassages.count, using: &generator)
            measure = Measure(notes: currentPassages[index])
            return
        }
        measure = Measure.random(from: currentPool, using: &generator)
    }

    /// Clears the task on screen when the drill changes direction. Totals and
    /// the streak survive: they are session statistics, not this bar's state.
    private func beginNewTask() {
        // Cancel whatever the previous task still had queued.
        judgementSerial += 1
        cancelChordCollection()
        isAwaitingAdvance = false
        feedbackText = nil
        dealNewMeasure()
        if mode == .evaluation {
            startEvaluation()
        } else {
            // Leaving evaluation drops its results rather than leaving a stale
            // table waiting behind the staff.
            evaluationStats = EvaluationStats()
        }
    }

    /// Starts a fresh 500-note run over the white keys of C1–C6.
    private func startEvaluation() {
        evaluationStats = EvaluationStats()
        promptNextEvaluationNote()
    }

    private func promptNextEvaluationNote() {
        evaluationNote = evaluationNotes.randomElement() ?? 60
        promptStartedAt = Date()
    }

    private func setupMIDI() {
        MIDIClientCreateWithBlock("MIDISightReader" as CFString, &client) { [weak self] notification in
            self?.handleSetupChange(notification)
        }

        MIDIInputPortCreateWithProtocol(
            client,
            "InputPort" as CFString,
            MIDIProtocolID._1_0,
            &inputPort
        ) { [weak self] eventList, _ in
            self?.handleEventList(eventList)
        }

        connectAllSources()
    }

    private func connectAllSources() {
        let sourceCount = MIDIGetNumberOfSources()
        for i in 0..<sourceCount {
            let source = MIDIGetSource(i)
            MIDIPortConnectSource(inputPort, source, nil)
        }
        Task { @MainActor in
            self.isConnected = MIDIGetNumberOfSources() > 0
        }
    }

    private func handleSetupChange(_ notification: UnsafePointer<MIDINotification>) {
        let messageID = notification.pointee.messageID
        guard messageID == .msgObjectAdded || messageID == .msgObjectRemoved else { return }
        connectAllSources()
    }

    private func handleEventList(_ eventList: UnsafePointer<MIDIEventList>) {
        let list = eventList.pointee
        var packet = list.packet
        for _ in 0..<list.numPackets {
            handleUMPPacket(packet.words.0)
            packet = MIDIEventPacketNext(&packet).pointee
        }
    }

    private func handleUMPPacket(_ word: UInt32) {
        let messageType = (word >> 28) & 0xF
        guard messageType == 0x2 else { return }

        let status = (word >> 16) & 0xFF
        let statusType = status & 0xF0
        let noteNumber = (word >> 8) & 0xFF
        let velocity = word & 0xFF

        if statusType == 0x90 && velocity > 0 {
            handleNoteOn(note: noteNumber, velocity: velocity)
        } else if statusType == 0x80 || (statusType == 0x90 && velocity == 0) {
            handleNoteOff(note: noteNumber)
        }
    }

    // MARK: - Typing keyboard

    /// Judges a note typed on a standard keyboard against the note currently
    /// on the staff, and sounds the typed note so a wrong answer is audible.
    nonisolated func handleTypedNote(letter: NoteLetter, accidental: NoteAccidental) {
        // Timed at the keypress, not after the audition, so the evaluation's
        // per-note times are the player's, not the audio engine's.
        let answeredAt = Date()
        Task { @MainActor in
            // Sound first and unconditionally: every key pressed is heard, in
            // every mode and whatever the drill is showing or grading.
            // Played in the octave of a matching target note when there is one
            // (chords can span hands), otherwise the current note's octave.
            let targetGroup = self.currentGroup
            let matchingTarget = targetGroup.first {
                NoteSpelling(note: $0, preferring: self.currentSpelling)
                    .matches(letter: letter, accidental: accidental)
            }
            let octaveBase = ((matchingTarget ?? self.currentNote) / 12) * 12
            let played = min(octaveBase + UInt32(pitchClass(for: letter, accidental: accidental)), 127)
            self.audioEngine.noteOn(note: UInt8(clamping: played), velocity: 100)
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(220))
                self.audioEngine.noteOff(note: UInt8(clamping: played))
            }

            self.logInput("input typed \(letter.rawValue.uppercased()) — mode=\(self.mode.rawValue), awaiting=\(self.isAwaitingAdvance)")
            // Typing answers the naming drill and the evaluation, never placement.
            guard self.mode != .placeTheNote else { return }
            if self.mode == .nameTheNote && targetGroup.count > 1 {
                // A chord is typed as its letters in quick succession; each
                // letter sounds immediately and the set is judged together.
                self.collectTypedChord(letter: letter, accidental: accidental)
            } else {
                try? await Task.sleep(for: .milliseconds(220))
                self.judge(typed: letter, accidental: accidental, answeredAt: answeredAt)
            }
        }
    }

    @MainActor
    private func judge(typed letter: NoteLetter, accidental: NoteAccidental, answeredAt: Date) {
        guard !isAwaitingAdvance else { return }
        let target = NoteSpelling(note: currentNote, preferring: currentSpelling)
        let isCorrect = target.matches(letter: letter, accidental: accidental)
        logInput("judge \(midiNoteName(currentNote)): \(isCorrect ? "correct" : "wrong")")

        switch mode {
        case .evaluation:
            if isCorrect {
                registerEvaluationCorrect(answeredAt: answeredAt)
            } else {
                registerEvaluationMiss()
            }
        case .nameTheNote:
            if isCorrect { registerCorrectAnswer() } else { registerWrongAnswer() }
        case .placeTheNote:
            break   // the answer comes from the staff click
        }
    }

    // MARK: - Chord input

    /// Notes received from MIDI for the chord currently being collected.
    private var pendingChordNotes: Set<UInt32> = []
    /// Typed letters for the chord currently being collected, keyed by
    /// letter + accidental so C♯ and C♮ stay distinct.
    private var pendingTypedChord: Set<String> = []
    private var chordCollectionTask: Task<Void, Never>?
    private var typedChordTask: Task<Void, Never>?
    private var chordCollectionSerial = 0
    private var typedChordSerial = 0

    private func chordKey(_ letter: NoteLetter, _ accidental: NoteAccidental) -> String {
        "\(letter.rawValue)\(accidental.rawValue)"
    }

    private func targetChordKeys() -> Set<String> {
        Set(currentGroup.map { note in
            let spelling = NoteSpelling(note: note, preferring: currentSpelling)
            return chordKey(spelling.letter, spelling.accidental)
        })
    }

    /// Cancels any half-collected chord and clears both pending sets.
    private func cancelChordCollection() {
        chordCollectionTask?.cancel()
        chordCollectionTask = nil
        typedChordTask?.cancel()
        typedChordTask = nil
        chordCollectionSerial += 1
        typedChordSerial += 1
        pendingChordNotes.removeAll()
        pendingTypedChord.removeAll()
    }

    /// Collects simultaneous MIDI notes for a chord prompt. All notes pressed
    /// within a short window count as one answer; the chord is judged as soon
    /// as the exact target set has arrived, or when the window closes.
    @MainActor
    private func collectChordNote(_ note: UInt32) {
        guard !isAwaitingAdvance else { return }
        let target = Set(currentGroup)
        pendingChordNotes.insert(note)
        if pendingChordNotes == target {
            judgeChord()
            return
        }
        if chordCollectionTask == nil {
            chordCollectionSerial += 1
            let serial = chordCollectionSerial
            chordCollectionTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(140))
                guard self.chordCollectionSerial == serial, !self.isAwaitingAdvance else { return }
                self.judgeChord()
            }
        }
    }

    @MainActor
    private func judgeChord() {
        guard !isAwaitingAdvance else { return }
        chordCollectionTask?.cancel()
        chordCollectionTask = nil
        chordCollectionSerial += 1
        let target = Set(currentGroup)
        let played = pendingChordNotes
        pendingChordNotes.removeAll()
        let isCorrect = played == target
        let names = currentGroup.map { midiNoteName($0) }.joined(separator: "+")
        logInput("judge chord \(names): \(isCorrect ? "correct" : "wrong")")
        if isCorrect { registerCorrectAnswer() } else { registerWrongAnswer() }
    }

    /// Collects typed letters for a chord prompt. A wrong letter fails at once;
    /// the exact target set succeeds at once; a partial chord waits briefly
    /// for the remaining letters.
    @MainActor
    private func collectTypedChord(letter: NoteLetter, accidental: NoteAccidental) {
        guard !isAwaitingAdvance else { return }
        let target = targetChordKeys()
        let key = chordKey(letter, accidental)
        pendingTypedChord.insert(key)
        if !target.contains(key) || pendingTypedChord == target {
            judgeTypedChord()
            return
        }
        if typedChordTask == nil {
            typedChordSerial += 1
            let serial = typedChordSerial
            typedChordTask = Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(600))
                guard self.typedChordSerial == serial, !self.isAwaitingAdvance else { return }
                self.judgeTypedChord()
            }
        }
    }

    @MainActor
    private func judgeTypedChord() {
        guard !isAwaitingAdvance else { return }
        typedChordTask?.cancel()
        typedChordTask = nil
        typedChordSerial += 1
        let target = targetChordKeys()
        let played = pendingTypedChord
        pendingTypedChord.removeAll()
        let isCorrect = played == target
        let names = currentGroup.map { midiNoteName($0) }.joined(separator: "+")
        logInput("judge typed chord \(names): \(isCorrect ? "correct" : "wrong")")
        if isCorrect { registerCorrectAnswer() } else { registerWrongAnswer() }
    }

    // MARK: - Placing the note

    /// Judges a click on the staff against the lit key, and sounds what the
    /// player placed so a wrong guess is audible the moment it lands.
    @MainActor
    func handleStaffClick(position: Int, accidental: NoteAccidental) {
        guard mode == .placeTheNote else { return }

        let placed = placedNote(atStaffPosition: position, accidental: accidental)
        let pitch = UInt8(clamping: placed)
        // Heard first and always: extra clicks during feedback still sound.
        audioEngine.noteOn(note: pitch, velocity: 100)
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(180))
            self.audioEngine.noteOff(note: pitch)
        }

        // One prompt takes one judgement, so a burst of clicks scores once.
        guard !isAwaitingAdvance else { return }
        let target = currentGroup
        // Placement mode grades one note per click; a chord prompt needs
        // simultaneous input, so a single click cannot answer it.
        let isCorrect = target.count == 1 && placed == target[0]
        measure.place(at: position, correct: isCorrect)

        if isCorrect {
            registerCorrectAnswer()
        } else {
            // A low, sour half-step under the wrong note: distinct from the
            // pleasant chime and impossible to confuse with a right answer.
            audioEngine.errorCue()
            registerWrongAnswer()
        }
    }

    // MARK: - Evaluation scoring

    /// A right answer in evaluation: timed against the prompt, scored on its
    /// note, then straight on to the next prompt.
    @MainActor
    private func registerEvaluationCorrect(answeredAt: Date) {
        guard mode == .evaluation, !isAwaitingAdvance, !evaluationStats.finished else { return }
        isAwaitingAdvance = true
        judgementSerial += 1
        let serial = judgementSerial

        evaluationStats.recordCorrect(note: evaluationNote,
                                      seconds: answeredAt.timeIntervalSince(promptStartedAt))
        feedbackText = "CORRECT"

        Task { @MainActor in
            try? await Task.sleep(for: correctAnswerDebounce)
            guard self.judgementSerial == serial else { return }
            if self.feedbackText == "CORRECT" { self.feedbackText = nil }
            if !self.evaluationStats.finished {
                self.promptNextEvaluationNote()
            }
            self.isAwaitingAdvance = false
        }
    }

    /// A wrong answer in evaluation: scored against the note, but the prompt
    /// stays and nothing rewinds — the player carries on from where they are.
    /// The prompt clock keeps running, so a miss costs time as well as accuracy.
    @MainActor
    private func registerEvaluationMiss() {
        guard mode == .evaluation, !isAwaitingAdvance, !evaluationStats.finished else { return }
        isAwaitingAdvance = true
        judgementSerial += 1
        let serial = judgementSerial

        evaluationStats.recordMiss(note: evaluationNote)
        feedbackText = "INCORRECT"
        audioEngine.errorCue()

        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            guard self.judgementSerial == serial else { return }
            if self.feedbackText == "INCORRECT" { self.feedbackText = nil }
            self.isAwaitingAdvance = false
        }
    }

    // MARK: - Feedback

    /// True while an answer's feedback is playing. One prompt takes one
    /// judgement: a chord or a rolled keypress is heard in full but only its
    /// first note scores, so simultaneous input cannot stack misses, fire
    /// several error cues, or rewind the bar more than once.
    private var isAwaitingAdvance = false

    /// Bumped by every judgement and by every reset, so delayed work belonging
    /// to an earlier answer (a rewind, a new bar) can never land on a later one.
    private var judgementSerial = 0

    @MainActor
    private func registerCorrectAnswer() {
        guard !isAwaitingAdvance else { return }
        isAwaitingAdvance = true
        cancelChordCollection()
        judgementSerial += 1
        let serial = judgementSerial
        feedbackText = "CORRECT"

        if let kind = streak.recordCorrect() {
            celebration = StreakCelebration(kind: kind)
            audioEngine.chime()
        }
        Task { @MainActor in
            // Let the note burst before the next one is dealt, so the effect
            // lands on the note that was actually answered.
            try? await Task.sleep(for: correctAnswerDebounce)
            guard self.judgementSerial == serial else { return }
            if self.feedbackText == "CORRECT" {
                self.feedbackText = nil
            }
            // Advance along the bar; a finished measure is replaced by a new one.
            if self.measure.advance() {
                self.dealNewMeasure()
            }
            self.isAwaitingAdvance = false
        }
    }

    /// Clears itself so one wrong note doesn't leave the screen red forever.
    @MainActor
    private func registerWrongAnswer() {
        // One prompt, one judgement: extra notes from a chord are already
        // audible, but they neither stack misses nor rewind the bar again.
        guard !isAwaitingAdvance else { return }
        isAwaitingAdvance = true
        cancelChordCollection()
        judgementSerial += 1
        let serial = judgementSerial
        streak.recordWrong()
        feedbackText = "INCORRECT"
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            guard self.judgementSerial == serial else { return }
            if self.feedbackText == "INCORRECT" {
                self.feedbackText = nil
            }
            // A wrong note sends the player back to the top of the bar. The
            // shake plays on the note they answered before the bar rewinds.
            self.measure.restart()
            self.isAwaitingAdvance = false
        }
    }

    /// Clears the streak, the completed-run count, the correct/missed totals
    /// and any feedback still on screen. In evaluation it also starts a new run.
    @MainActor
    func resetCounters() {
        // Cancel whatever the previous answer still had queued.
        judgementSerial += 1
        cancelChordCollection()
        isAwaitingAdvance = false
        streak.reset()
        celebration = nil
        feedbackText = nil
        measure.restart()
        if mode == .evaluation {
            startEvaluation()
        }
    }

    nonisolated private func handleNoteOn(note: UInt32, velocity: UInt32) {
        let answeredAt = Date()
        Task { @MainActor in
            self.audioEngine.noteOn(note: UInt8(clamping: note),
                                    velocity: UInt8(clamping: velocity))
            self.logInput("input MIDI \(note) vel \(velocity) — mode=\(self.mode.rawValue), awaiting=\(self.isAwaitingAdvance)")
            guard self.activeNotes.insert(note).inserted else { return }
            guard !self.isAwaitingAdvance else { return }
            switch self.mode {
            case .placeTheNote:
                // In place-the-note mode the answer comes from the staff click;
                // a MIDI keypress only sounds and lights the board.
                return
            case .evaluation:
                if note == self.currentNote {
                    self.registerEvaluationCorrect(answeredAt: answeredAt)
                } else {
                    self.registerEvaluationMiss()
                }
            case .nameTheNote:
                let target = self.currentGroup
                if target.count > 1 {
                    self.collectChordNote(note)
                } else if note == self.currentNote {
                    self.registerCorrectAnswer()
                } else {
                    self.registerWrongAnswer()
                }
            }
        }
    }

    nonisolated private func handleNoteOff(note: UInt32) {
        Task { @MainActor in
            self.audioEngine.noteOff(note: UInt8(clamping: note))
            self.activeNotes.remove(note)
        }
    }
}