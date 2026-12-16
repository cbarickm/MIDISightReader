//
//  AudioEngine.swift
//  MIDISightReader
//

import AVFoundation
import Foundation

final class AudioEngine {
    private let engine = AVAudioEngine()
    private let sampler = AVAudioUnitSampler()
    /// Peak level of what the mixer actually produced, for the log.
    private let meter = AudioMeter()
    private var meterTask: Task<Void, Never>?

    init() {
        engine.attach(sampler)

        // Straight sampler → main mixer. A reverb unit used to sit in this path;
        // it was removed because notes were reaching a running engine with the
        // font loaded and still coming out silent, leaving it as the one
        // non-essential node that could swallow the signal.
        engine.connect(sampler, to: engine.mainMixerNode, format: nil)

        // The meter measured peaks above 2.0 with dense playing, which clips at
        // the output. Pull the sampler down 8 dB so the mix has headroom.
        sampler.masterGain = -8

        log("engine init: attaching sampler → main mixer (no reverb) — pid \(ProcessInfo.processInfo.processIdentifier)")
        do {
#if os(iOS)
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
#endif
            try engine.start()
            log("engine started — output \(outputFormatSummary()), mixer volume \(engine.mainMixerNode.outputVolume), sampler gain \(sampler.masterGain) dB")
            installMeter()
            startMeterReporting()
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
        engine.connect(sampler, to: engine.mainMixerNode, format: nil)
        engine.prepare()

        do {
            try engine.start()
            log("restart ok — running=\(engine.isRunning), output \(outputFormatSummary()), font=\(loadedFontName ?? "none")")
            installMeter()
        } catch {
            // Expected while no output device exists; the next change retries.
            log("restart FAILED: \(error)")
        }
    }

    /// Taps the main mixer to measure what the engine actually renders. This is
    /// the only way to tell "rendering silence" apart from "rendering sound the
    /// user cannot hear".
    private func installMeter() {
        let mixer = engine.mainMixerNode
        let format = mixer.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            log("meter: mixer has no output format yet — tap not installed")
            return
        }
        mixer.removeTap(onBus: 0)
        mixer.installTap(onBus: 0, bufferSize: 1024, format: format) { [meter] buffer, _ in
            guard let samples = buffer.floatChannelData?[0] else { return }
            let count = Int(buffer.frameLength)
            guard count > 0 else { return }
            var peak: Float = 0
            for i in 0..<count {
                let value = abs(samples[i])
                if value > peak { peak = value }
            }
            meter.record(peak)
        }
        log("meter: tap installed on main mixer (\(format.sampleRate) Hz, \(format.channelCount) ch)")
    }

    /// Reports the measured peak twice a second whenever notes are playing.
    private func startMeterReporting() {
        meterTask?.cancel()
        meterTask = Task { [weak self] in
            var lastNotes = -1
            var silentWindowsWithNotes = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                guard let self else { return }
                let peak = self.meter.take()
                let notes = self.notesRequested
                if notes != lastNotes || peak > 0 {
                    self.log(String(format: "meter: peak %.4f over the last 0.5 s — %d notes requested, %d held", peak, notes, self.heldNotes.count))
                }
                // Notes started in a window that rendered (near) nothing is the
                // voice-starvation signature. Two windows in a row and the
                // sampler is stuck: free its voices so the next key sounds.
                if notes != lastNotes {
                    if peak < 0.0005 { silentWindowsWithNotes += 1 } else { silentWindowsWithNotes = 0 }
                } else {
                    silentWindowsWithNotes = 0
                }
                if silentWindowsWithNotes >= 2 {
                    self.log("audio STALLED: notes requested but mixer silent — held=\(self.heldNotes.count); sending All Notes Off + All Sound Off")
                    self.panicStopAll()
                    silentWindowsWithNotes = 0
                }
                lastNotes = notes
            }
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
    /// Keys we have told the sampler to start and not yet told to stop. A count
    /// that climbs without bound is the voice-pile-up signature.
    private var heldNotes: Set<UInt8> = []

    func noteOn(note: UInt8, velocity: UInt8) {
        ensureRunning(reason: "noteOn \(note)")
        notesRequested += 1
        heldNotes.insert(note)
        // Every note is logged: the file rotates on size, so a full 500-note
        // evaluation is kept and an earlier session is moved aside, not lost.
        log("noteOn \(note) vel \(velocity) #\(notesRequested) — running=\(engine.isRunning), held=\(heldNotes.count), font=\(loadedFontName ?? "none")")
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
        heldNotes.remove(note)
        log("noteOff \(note) — held=\(heldNotes.count)")
        sampler.stopNote(note, onChannel: 0)
    }

    /// Frees the sampler's voices: stops every held note and sends All Notes Off
    /// (CC 123) and All Sound Off (CC 120). Used when the meter shows notes
    /// being requested while the mixer renders nothing.
    private func panicStopAll() {
        for note in heldNotes {
            sampler.stopNote(note, onChannel: 0)
        }
        sampler.sendController(123, withValue: 0, onChannel: 0)   // All Notes Off
        sampler.sendController(120, withValue: 0, onChannel: 0)   // All Sound Off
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
