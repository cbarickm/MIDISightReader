//
//  ContentView.swift
//  MIDISightReader
//
//  Created by Connor Barickman on 2/20/26.
//

import SwiftUI
#if os(macOS)
import AppKit
#endif

struct ContentView: View {
    @State private var midiManager = MIDIManager()
    @State private var selectedGroup: NotePoolGroup = .alfred
    @State private var selectedPool: NotePool = NotePool.pools(in: .alfred).first ?? NotePool.allPools[0]
    @State private var showMIDIDebug = false

    @FocusState private var keyboardFocused: Bool
    @State private var heldAccidental: NoteAccidental = .natural
    @AppStorage("staffScalePercent") private var staffScalePercent = 100
    @AppStorage("hideUpcomingNotes") private var hideUpcomingNotes = false
    @AppStorage("drillMode") private var drillModeRaw = DrillMode.nameTheNote.rawValue

    /// The drill direction, persisted between launches.
    private var drillMode: Binding<DrillMode> {
        Binding(
            get: { DrillMode(rawValue: drillModeRaw) ?? .nameTheNote },
            set: { drillModeRaw = $0.rawValue }
        )
    }

    var body: some View {
        VStack(spacing: 18) {
            // Row 1 — what to practise: pool group, then pool.
            HStack(spacing: 20) {
                Picker("Group", selection: $selectedGroup) {
                    ForEach(NotePoolGroup.allCases) { group in
                        Text(group.rawValue).tag(group)
                    }
                }
                .pickerStyle(.menu)
                .onChange(of: selectedGroup) { _, newGroup in
                    guard let first = NotePool.pools(in: newGroup).first else { return }
                    selectedPool = first
                    keyboardFocused = true
                }

                Picker("Note Pool", selection: $selectedPool) {
                    ForEach(NotePool.pools(in: selectedGroup)) { pool in
                        Text(pool.pickerTitle).tag(pool)
                    }
                }
                .pickerStyle(.menu)
                .onChange(of: selectedPool) { _, newPool in
                    midiManager.select(newPool)
                    midiManager.feedbackText = nil
                    keyboardFocused = true
                }
            }

            // Row 2 — how to practise: drill direction and staff size.
            HStack(spacing: 20) {
                Picker("Mode", selection: drillMode) {
                    ForEach(DrillMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .onChange(of: drillModeRaw) { _, raw in
                    midiManager.mode = DrillMode(rawValue: raw) ?? .nameTheNote
                    keyboardFocused = true
                }

                Picker("Size", selection: $staffScalePercent) {
                    Text("100%").tag(100)
                    Text("150%").tag(150)
                    Text("200%").tag(200)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .onChange(of: staffScalePercent) { _, _ in
                    keyboardFocused = true
                }
            }

            // Row 3 — session status and controls.
            HStack(spacing: 18) {
                HStack(spacing: 8) {
                    Text("STREAK")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Text("\(midiManager.streakCount)")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(midiManager.streakCount >= StreakTracker.streakLength
                                         ? Color.green : Color.primary)
                        .contentTransition(.numericText())
                    if midiManager.completedStreaks > 0 {
                        Text("×\(midiManager.completedStreaks)")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                }

                counter("Correct", value: midiManager.correctCount, colour: .green)
                counter("Missed", value: midiManager.missedCount, colour: .red)

                Toggle("Focus", isOn: $hideUpcomingNotes)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .help("Show only the note you are answering")

                Button("Reset") {
                    midiManager.resetCounters()
                    keyboardFocused = true
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            if midiManager.mode == .evaluation {
                HStack(spacing: 18) {
                    Text("EVALUATION \(midiManager.evaluationProgress) / \(evaluationLength)")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.secondary)
                    if let mean = midiManager.evaluationStats.meanCorrectSeconds {
                        Text("MEAN \(String(format: "%.2f", mean)) s")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    if midiManager.evaluationStats.misses > 0 {
                        Text("\(midiManager.evaluationStats.misses) MISSED")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundStyle(.red)
                    }
                    ProgressView(value: Double(midiManager.evaluationProgress),
                                 total: Double(evaluationLength))
                        .frame(width: 180)
                }
            }

            if midiManager.evaluationFinished {
                // The run is over: the scores replace the staff.
                EvaluationResultsView(stats: midiManager.evaluationStats) {
                    midiManager.resetCounters()
                    keyboardFocused = true
                }
                .transition(.opacity)
            } else {
                let isEvaluation = midiManager.mode == .evaluation
                StaffView(
                    // An evaluation prompts one note at a time; the bar only
                    // exists for the drills that read across it.
                    groups: isEvaluation ? [[midiManager.currentNote]] : midiManager.measure.groups,
                    currentIndex: isEvaluation ? 0 : midiManager.measure.index,
                    feedbackText: midiManager.feedbackText,
                    showBassStaff: isEvaluation || selectedPool.notes.contains(where: { $0 < 60 }),
                    scale: CGFloat(staffScalePercent) / 100,
                    spelling: isEvaluation ? .sharps : selectedPool.spelling,
                    // Focus is part of an evaluation: one note, nothing to read
                    // ahead into.
                    hideOtherNotes: isEvaluation || hideUpcomingNotes,
                    deepestPoolPosition: isEvaluation
                        ? staffPosition(for: evaluationNotes.first ?? 36)
                        : selectedPool.notes.map { staffPosition(for: $0, spelling: selectedPool.spelling) }.min(),
                    placementMode: midiManager.mode == .placeTheNote,
                    placedPosition: midiManager.placedPosition,
                    placedCorrect: midiManager.placedCorrect,
                    onPlace: { position in
                        midiManager.handleStaffClick(position: position, accidental: heldAccidental)
                    }
                )
                .overlay {
                    StreakCelebrationView(celebration: midiManager.celebration)
                }

                Text(instruction)
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                if midiManager.mode == .placeTheNote {
                    PianoKeyboardView(highlightedNote: midiManager.currentNote,
                                      pressedNotes: midiManager.activeNotes)
                        .padding(.horizontal, 4)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .animation(.easeOut(duration: 0.2), value: midiManager.mode)
        .onAppear {
            midiManager.mode = DrillMode(rawValue: drillModeRaw) ?? .nameTheNote
        }
        .padding()
        .contentShape(Rectangle())
        .onTapGesture { keyboardFocused = true }
        .focusable()
        .focused($keyboardFocused)
        .focusEffectDisabled()
        .onAppear { keyboardFocused = true }
        .onChange(of: keyboardFocused) { _, isFocused in
            if !isFocused {
                heldAccidental = .natural
            }
        }
        .onKeyPress(.upArrow, phases: .down) { _ in
            heldAccidental = .sharp
            return .handled
        }
        .onKeyPress(.upArrow, phases: .up) { _ in
            heldAccidental = .natural
            return .handled
        }
        .onKeyPress(.downArrow, phases: .down) { _ in
            heldAccidental = .flat
            return .handled
        }
        .onKeyPress(.downArrow, phases: .up) { _ in
            heldAccidental = .natural
            return .handled
        }
        .onKeyPress(phases: .down) { press in
            guard let character = press.characters.first,
                  let letter = NoteLetter(character: character) else {
                return .ignored
            }
            midiManager.handleTypedNote(letter: letter, accidental: heldAccidental)
            return .handled
        }
        .overlay(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: 4) {
                Button {
                    showMIDIDebug.toggle()
                } label: {
                    Image(systemName: "pianokeys")
                        .font(.system(size: 16))
                        .foregroundStyle(showMIDIDebug ? Color.primary : Color.secondary)
                }

                if showMIDIDebug {
                    Text(midiManager.audioEngine.loadedFontName.map {
                        "SF2 \($0) · \(midiManager.audioEngine.loadedBankDescription ?? "")"
                    } ?? "SF2 none loaded — silent")
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(midiManager.audioEngine.loadedFontName == nil ? Color.red : Color.secondary)

                    Text(midiManager.audioEngine.statusLine)
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 8) {
                        Button("Test tone") {
                            midiManager.audioEngine.selfTest()
                        }
                        .controlSize(.mini)
#if os(macOS)
                        Button("Reveal log") {
                            NSWorkspace.shared.activateFileViewerSelecting(
                                [URL(fileURLWithPath: midiManager.audioEngine.logPath)]
                            )
                        }
                        .controlSize(.mini)
#endif
                    }

                    ForEach(midiManager.activeNotes.sorted(), id: \.self) { note in
                        Text("MIDI \(note) · \(midiNoteName(note))")
                            .font(.system(size: 12, weight: .medium, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(12)
            .offset(y: -64)
        }
        .overlay(alignment: .topTrailing) {
            HStack(spacing: 6) {
                Circle()
                    .fill(midiManager.isConnected ? Color.green : Color.red)
                    .frame(width: 8, height: 8)
                Text(midiManager.isConnected ? "MIDI CONNECTED" : "NO MIDI DEVICE")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(midiManager.isConnected ? Color.green : Color.red)
            }
            .padding(12)
        }
    }
    /// One line telling the player what to do right now.
    private var instruction: String {
        if midiManager.mode == .nameTheNote && midiManager.currentGroup.count > 1 {
            return "Play the chord together  ·  or type its letters quickly"
        }
        return midiManager.mode.instruction
    }

    /// One "LABEL n" pair for the session counters.
    private func counter(_ title: String, value: Int, colour: Color) -> some View {
        HStack(spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
            Text("\(value)")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(colour)
                .contentTransition(.numericText())
        }
    }
}

#Preview {
    ContentView()
}
