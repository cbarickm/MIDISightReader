//
//  AudioEngine.swift
//  MIDISightReader
//

import AVFoundation
import Foundation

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
            observeConfigurationChanges()
        } catch {
            print("AudioEngine setup failed: \(error)")
        }
    }

    /// Name and bank of the SoundFont actually loaded, for the debug overlay.
    private(set) var loadedFontName: String?
    private(set) var loadedBankDescription: String?

    /// Watches for output-device changes, which stop and uninitialise the engine.
    private var configurationObserver: NSObjectProtocol?

    /// When the output device is removed or its format changes, the engine stops
    /// and uninitialises itself while keeping the old formats on its connections.
    /// Nothing restarts it, so the graph is rebuilt on the new device here.
    private func observeConfigurationChanges() {
        configurationObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: engine,
            queue: .main
        ) { [weak self] _ in
            // Bind strongly before hopping: a weak `self` is a mutable capture,
            // which Swift 6 rejects inside the concurrently-executing Task.
            guard let self else { return }
            Task { @MainActor in
                self.restart()
            }
        }
    }

    /// Reconnects the graph against whatever output device is current and starts
    /// the engine. Safe to call when the device is still missing: the start
    /// throws, and the next device change (or the next note) tries again.
    func restart() {
        engine.stop()

        // The connections may carry the dead device's format; remake them with
        // `nil` so both pick up the current hardware format.
        engine.disconnectNodeOutput(sampler)
        engine.disconnectNodeOutput(reverb)
        engine.connect(sampler, to: reverb, format: nil)
        engine.connect(reverb, to: engine.mainMixerNode, format: nil)
        engine.prepare()

        do {
            try engine.start()
            if loadedFontName != nil {
                print("AudioEngine restarted on the current output device")
            }
        } catch {
            // Expected while no output device exists; the next change retries.
            print("AudioEngine could not restart: \(error)")
        }
    }

    /// Loads the piano preset out of the bundle's SoundFont.
    private func loadPiano() throws {
        guard let url = pianoSoundBankURL() else {
            print("No piano SoundFont in the bundle — add a .sf2 file to the Xcode target")
            return
        }

        // AVAudioUnitSampler addresses sound-bank presets through the melodic
        // bank (MSB 121) and maps that onto the font's bank 0. Asking for 0/0
        // directly fails with -10851 ("Unable to find patch 0 bank 0x0/0") on
        // a single-preset piano font, so melodic goes first and 0/0 is only the
        // fallback for fonts that refuse the melodic address.
        let banks: [(msb: UInt8, lsb: UInt8)] = [
            (UInt8(kAUSampler_DefaultMelodicBankMSB), UInt8(kAUSampler_DefaultBankLSB)),
            (0, 0)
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
        ensureRunning()
        sampler.startNote(note, withVelocity: velocity, onChannel: 0)
    }

    /// The engine stops itself when the output device goes away, and macOS does
    /// not always deliver the configuration-change notification for that, so
    /// every attempt to make sound also checks the engine is actually running.
    private func ensureRunning() {
        if !engine.isRunning {
            restart()
        }
    }

    func noteOff(note: UInt8) {
        sampler.stopNote(note, onChannel: 0)
    }

    /// A short rising chime for a completed streak. Reuses the sampler, so it
    /// stays silent until the piano soundfont is present in the bundle.
    func chime() {
        ensureRunning()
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
        ensureRunning()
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
