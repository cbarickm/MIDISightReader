//
//  MIDIManager.swift
//  MIDISightReader
//

import CoreMIDI
import Observation

@Observable
final class MIDIManager {
    var feedbackText: String? = nil
    var isConnected: Bool = false
    var currentPool: Set<UInt32> = NotePool.allPools[0].notes {
        didSet { dealNewMeasure() }
    }
    var currentSpelling: SpellingPreference = NotePool.allPools[0].spelling

    /// Consecutive-correct tracking.
    private(set) var streak = StreakTracker()
    /// Set when a run completes; the view plays it once and ignores repeats.
    private(set) var celebration: StreakCelebration?

    var streakCount: Int { streak.current }
    var completedStreaks: Int { streak.completedRuns }
    var correctCount: Int { streak.correctTotal }
    var missedCount: Int { streak.missedTotal }
    /// The bar of notes being read, one note per correct answer.
    private(set) var measure = Measure()
    /// The note the player must name right now.
    var currentNote: UInt32 { measure.currentNote ?? 60 }
    var activeNotes: Set<UInt32> = []

    nonisolated let audioEngine = AudioEngine()

    private var client: MIDIClientRef = 0
    private var inputPort: MIDIPortRef = 0

    init() {
        setupMIDI()
        dealNewMeasure()
    }

    /// Deals a fresh measure from the current pool.
    private func dealNewMeasure() {
        var generator = SystemRandomNumberGenerator()
        measure = Measure.random(from: currentPool, using: &generator)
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
        Task { @MainActor in
            // Play in the staff note's octave so the comparison is like for like,
            // clamped to the valid MIDI range for high notes.
            let octaveBase = (self.currentNote / 12) * 12
            let played = min(octaveBase + UInt32(pitchClass(for: letter, accidental: accidental)), 127)
            self.audioEngine.noteOn(note: UInt8(clamping: played), velocity: 100)
            try? await Task.sleep(for: .milliseconds(220))
            self.audioEngine.noteOff(note: UInt8(clamping: played))

            self.judge(typed: letter, accidental: accidental)
        }
    }

    @MainActor
    private func judge(typed letter: NoteLetter, accidental: NoteAccidental) {
        guard !isAwaitingAdvance else { return }
        let target = NoteSpelling(note: currentNote, preferring: currentSpelling)
        if target.matches(letter: letter, accidental: accidental) {
            registerCorrectAnswer()
        } else {
            registerWrongAnswer()
        }
    }

    // MARK: - Feedback

    /// True while the correct-answer burst is playing. Input is ignored until
    /// the next note is dealt, so a fast double-press can't score twice.
    private var isAwaitingAdvance = false

    @MainActor
    private func registerCorrectAnswer() {
        guard !isAwaitingAdvance else { return }
        isAwaitingAdvance = true
        feedbackText = "CORRECT"

        if let kind = streak.recordCorrect() {
            celebration = StreakCelebration(kind: kind)
            audioEngine.chime()
        }
        Task { @MainActor in
            // Let the note burst before the next one is dealt, so the effect
            // lands on the note that was actually answered.
            try? await Task.sleep(for: correctAnswerDebounce)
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
        streak.recordWrong()
        feedbackText = "INCORRECT"
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            if self.feedbackText == "INCORRECT" {
                self.feedbackText = nil
            }
            // A wrong note sends the player back to the top of the bar. The
            // shake plays on the note they answered before the bar rewinds.
            self.measure.restart()
        }
    }

    /// Clears the streak, the completed-run count, the correct/missed totals
    /// and any feedback still on screen.
    @MainActor
    func resetCounters() {
        streak.reset()
        celebration = nil
        feedbackText = nil
        measure.restart()
    }

    nonisolated private func handleNoteOn(note: UInt32, velocity: UInt32) {
        Task { @MainActor in
            self.audioEngine.noteOn(note: UInt8(clamping: note),
                                    velocity: UInt8(clamping: velocity))
            guard self.activeNotes.insert(note).inserted else { return }
            guard !self.isAwaitingAdvance else { return }
            if note == self.currentNote {
                self.registerCorrectAnswer()
            } else {
                self.registerWrongAnswer()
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
