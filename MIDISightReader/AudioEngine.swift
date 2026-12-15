//
//  AudioEngine.swift
//  MIDISightReader
//

import AVFoundation

final class AudioEngine {
    private let engine = AVAudioEngine()
    private let sampler = AVAudioUnitSampler()
    private let reverb = AVAudioUnitReverb()

    init() {
        engine.attach(sampler)
        engine.attach(reverb)

        // Piano samples are recorded close to the strings; a little room
        // ambience stops them sounding flat and lifeless on headphones.
        reverb.loadFactoryPreset(.mediumRoom)
        reverb.wetDryMix = 14

        engine.connect(sampler, to: reverb, format: nil)
        engine.connect(reverb, to: engine.mainMixerNode, format: nil)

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

    /// Name and bank of the SoundFont actually loaded, for the debug overlay.
    private(set) var loadedFontName: String?
    private(set) var loadedBankDescription: String?

    /// Loads the piano preset out of the bundle's SoundFont.
    private func loadPiano() throws {
        guard let url = pianoSoundBankURL() else {
            print("No piano SoundFont in the bundle — add a .sf2 file to the Xcode target")
            return
        }

        // A single-instrument piano font keeps its grand at bank 0 / program 0 —
        // the literal place to ask for. General MIDI banks, on the other hand,
        // answer to the melodic default bank, so keep that as the fallback.
        let banks: [(msb: UInt8, lsb: UInt8)] = [
            (0, 0),
            (UInt8(kAUSampler_DefaultMelodicBankMSB), UInt8(kAUSampler_DefaultBankLSB))
        ]
        var lastError: Error?
        for bank in banks {
            do {
                try sampler.loadSoundBankInstrument(at: url,
                                                    program: 0,
                                                    bankMSB: bank.msb,
                                                    bankLSB: bank.lsb)
                print("Loaded \(url.lastPathComponent) — bank \(bank.msb)/\(bank.lsb), program 0")
                loadedFontName = url.lastPathComponent
                loadedBankDescription = "bank \(bank.msb)/\(bank.lsb)"
                return
            } catch {
                lastError = error
            }
        }
        if let lastError { throw lastError }
    }

    /// The piano SoundFont: `piano.sf2` if present, otherwise any `.sf2` in the
    /// bundle, so a differently named download still plays.
    private func pianoSoundBankURL() -> URL? {
        let urls = Bundle.main.urls(forResourcesWithExtension: "sf2", subdirectory: nil) ?? []
        guard let name = pianoSoundBankName(among: urls.map(\.lastPathComponent)) else { return nil }
        return urls.first { $0.lastPathComponent == name }
    }

    func noteOn(note: UInt8, velocity: UInt8) {
        sampler.startNote(note, withVelocity: velocity, onChannel: 0)
    }

    func noteOff(note: UInt8) {
        sampler.stopNote(note, onChannel: 0)
    }

    /// A short rising chime for a completed streak. Reuses the sampler, so it
    /// stays silent until the piano soundfont is present in the bundle.
    func chime() {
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

    /// The wrong-answer cue: a low open fifth crushed into a semitone cluster,
    /// so it reads as a buzz rather than as music.
    func errorCue() {
        Task {
            let notes: [UInt8] = [40, 41, 45]   // E2, F2, A2 — dissonant cluster
            for note in notes {
                sampler.startNote(note, withVelocity: 96, onChannel: 0)
            }
            try? await Task.sleep(for: .milliseconds(260))
            for note in notes {
                sampler.stopNote(note, onChannel: 0)
            }
        }
    }
}
