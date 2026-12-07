//
//  ContentView.swift
//  MIDISightReader
//
//  Created by Connor Barickman on 2/20/26.
//

import SwiftUI

struct ContentView: View {
    @State private var midiManager = MIDIManager()
    @State private var selectedPool: NotePool = NotePool.allPools[0]
    @State private var showMIDIDebug = false

    var body: some View {
        VStack(spacing: 24) {
            Picker("Note Pool", selection: $selectedPool) {
                ForEach(NotePool.allPools) { pool in
                    Text(pool.title).tag(pool)
                }
            }
            .pickerStyle(.menu)
            .onChange(of: selectedPool) { _, newPool in
                midiManager.currentPool = newPool.notes
                midiManager.currentNote = newPool.notes.randomElement() ?? midiManager.currentNote
                midiManager.feedbackText = nil
            }

            StaffView(
                note: midiManager.currentNote,
                feedbackText: midiManager.feedbackText,
                showBassStaff: selectedPool.notes.contains(where: { $0 < 60 })
            )
        }
        .padding()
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
}

#Preview {
    ContentView()
}
