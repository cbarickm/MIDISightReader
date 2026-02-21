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
}
