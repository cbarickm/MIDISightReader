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

        log("engine init: attaching sampler → reverb → mixer")
        do {
#if os(iOS)
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
#endif
            try engine.start()
            log("engine started — output \(outputFormatSummary())")
            try loadPiano()
            observeConfigurationChanges()
        } catch {
            log("engine setup FAILED: \(error)")
        }
    }

    // MARK: - Logging

    private func log(_ message: String) {
        AudioLog.shared.write(message)
    }

    /// The hardware output format the engine is currently rendering into.
    private func outputFormatSummary() -> String {
        let format = engine.outputNode.outputFormat(forBus: 0)
        return String(format: "%.0f Hz, %d ch", format.sampleRate, Int(format.channelCount))
    }

    /// One line for the debug overlay: is the engine actually running, on what
    /// format, with which font, and how many notes has it been asked to play.
    var statusLine: String {
        let state = engine.isRunning ? "running" : "STOPPED"
        return "ENG \(state) · \(outputFormatSummary()) · font \(loadedFontName ?? "none") · notes \(notesRequested)"
    }

    /// Where the log file lives, for the overlay's reveal button.
    var logPath: String { AudioLog.shared.fileURL.path }

    // MARK: - Font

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
                self.log("configuration-change notification (running=\(self.engine.isRunning))")
                self.restart(reason: "output device changed")
            }
        }
        log("observing \(Notification.Name.AVAudioEngineConfigurationChange.rawValue)")
    }

    /// Reconnects the graph against whatever output device is current and starts
    /// the engine. Safe to call when the device is still missing: the start
    /// throws, and the next device change (or the next note) tries again.
    func restart(reason: String = "manual") {
        log("restart (\(reason)): was running=\(engine.isRunning)")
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
            log("restart ok — running=\(engine.isRunning), output \(outputFormatSummary()), font=\(loadedFontName ?? "none")")
        } catch {
            // Expected while no output device exists; the next change retries.
            log("restart FAILED: \(error)")
        }
    }

    /// Loads the piano preset out of the bundle's SoundFont.
    private func loadPiano() throws {
        guard let url = pianoSoundBankURL() else {
            log("no piano SoundFont in the bundle — add a .sf2 file to the Xcode target")
            return
        }

        let bytes = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.intValue ?? 0
        log(String(format: "soundfont: loading %@ (%.1f MB)", url.lastPathComponent, Double(bytes) / 1_048_576))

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
                log("soundfont loaded: \(url.lastPathComponent) — bank \(bank.msb)/\(bank.lsb), program 0")
                loadedFontName = url.lastPathComponent
                loadedBankDescription = "bank \(bank.msb)/\(bank.lsb)"
                return
            } catch {
                log("soundfont bank \(bank.msb)/\(bank.lsb) refused: \(error)")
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

    // MARK: - Playing

    private var notesRequested = 0

    func noteOn(note: UInt8, velocity: UInt8) {
        ensureRunning(reason: "noteOn \(note)")
        notesRequested += 1
        // First few notes and then every fiftieth: enough to prove the sampler
        // is being driven without turning a 500-note run into a wall of text.
        if notesRequested <= 5 || notesRequested % 50 == 0 {
            log("noteOn \(note) vel \(velocity) #\(notesRequested) — running=\(engine.isRunning), font=\(loadedFontName ?? "none")")
        }
        sampler.startNote(note, withVelocity: velocity, onChannel: 0)
    }

    /// The engine stops itself when the output device goes away, and macOS does
    /// not always deliver the configuration-change notification for that, so
    /// every attempt to make sound also checks the engine is actually running.
    private func ensureRunning(reason: String) {
        if !engine.isRunning {
            restart(reason: "engine stopped before \(reason)")
        }
    }

    func noteOff(note: UInt8) {
        sampler.stopNote(note, onChannel: 0)
    }

    /// Plays a plain middle C and logs the full state — the quickest way to tell
    /// "the app can't make sound" apart from "the MIDI input isn't reaching it".
    func selfTest() {
        log("self-test: running=\(engine.isRunning), output \(outputFormatSummary()), font=\(loadedFontName ?? "none") @ \(loadedBankDescription ?? "-")")
        // Dump the attached graph once: sampler → reverb → mixer → output.
        log("graph: \(engine)")
        ensureRunning(reason: "self-test")
        noteOn(note: 60, velocity: 100)
        Task {
            try? await Task.sleep(for: .milliseconds(500))
            self.noteOff(note: 60)
        }
    }

    /// A short rising chime for a completed streak. Reuses the sampler, so it
    /// stays silent until the piano soundfont is present in the bundle.
    func chime() {
        ensureRunning(reason: "chime")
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
        ensureRunning(reason: "errorCue")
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
