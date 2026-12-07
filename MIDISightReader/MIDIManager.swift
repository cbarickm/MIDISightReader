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
    var currentPool: Set<UInt32> = NotePool.allPools[0].notes
    var currentNote: UInt32 = NotePool.allPools[0].notes.randomElement() ?? 60
    var activeNotes: Set<UInt32> = []

    nonisolated let audioEngine = AudioEngine()

    private var client: MIDIClientRef = 0
    private var inputPort: MIDIPortRef = 0

    init() {
        setupMIDI()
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

    private func pickRandomNote() -> UInt32 {
        currentPool.randomElement() ?? currentNote
    }

    nonisolated private func handleNoteOn(note: UInt32, velocity: UInt32) {
        audioEngine.noteOn(note: UInt8(note), velocity: UInt8(velocity))
        Task { @MainActor in
            guard self.activeNotes.insert(note).inserted else { return }
            if note == self.currentNote {
                self.feedbackText = "CORRECT"
                self.currentNote = self.pickRandomNote()
                try? await Task.sleep(for: .seconds(1))
                self.feedbackText = nil
            } else {
                self.feedbackText = "INCORRECT"
            }
        }
    }

    nonisolated private func handleNoteOff(note: UInt32) {
        audioEngine.noteOff(note: UInt8(note))
        Task { @MainActor in
            self.activeNotes.remove(note)
        }
    }
}
