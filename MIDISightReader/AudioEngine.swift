//
//  AudioEngine.swift
//  MIDISightReader
//

import AVFoundation

final class AudioEngine: @unchecked Sendable {
    private let engine = AVAudioEngine()
    private let sampler = AVAudioUnitSampler()

    init() {
        engine.attach(sampler)
        engine.connect(sampler, to: engine.mainMixerNode, format: nil)

        do {
#if os(iOS)
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
#endif
            try engine.start()
            try loadPiano()
        } catch {
            print("AudioEngine setup failed: \(error)")
        }
    }

    private func loadPiano() throws {
        guard let url = Bundle.main.url(forResource: "piano", withExtension: "sf2") else {
            print("piano.sf2 not found in bundle — add a piano SF2 file to the Xcode target")
            return
        }
        try sampler.loadSoundBankInstrument(
            at: url,
            program: 0,
            bankMSB: UInt8(kAUSampler_DefaultMelodicBankMSB),
            bankLSB: UInt8(kAUSampler_DefaultBankLSB)
        )
    }

    nonisolated func noteOn(note: UInt8, velocity: UInt8) {
        sampler.startNote(note, withVelocity: velocity, onChannel: 0)
    }

    nonisolated func noteOff(note: UInt8) {
        sampler.stopNote(note, onChannel: 0)
    }

    /// A short rising chime for a completed streak. Reuses the sampler, so it
    /// stays silent until the piano soundfont is present in the bundle.
    nonisolated func chime() {
        Task {
            let notes: [UInt8] = [84, 88, 91, 96]   // C6, E6, G6, C7
            for note in notes {
                sampler.startNote(note, withVelocity: 80, onChannel: 0)
                try? await Task.sleep(for: .milliseconds(60))
            }
            try? await Task.sleep(for: .milliseconds(220))
            for note in notes {
                sampler.stopNote(note, onChannel: 0)
            }
        }
    }
}
