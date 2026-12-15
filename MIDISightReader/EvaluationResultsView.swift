//
//  EvaluationResultsView.swift
//  MIDISightReader
//
//  The scores at the end of an evaluation: one line per note of the range.
//

import SwiftUI

struct EvaluationResultsView: View {
    let stats: EvaluationStats
    var restart: () -> Void = {}

    private let columnWidth: CGFloat = 86

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Text("EVALUATION COMPLETE")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                Text("\(stats.completed) notes")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text("accuracy \(percent(stats.accuracy))")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(accuracyColour(stats.accuracy))
                Text("mean \(seconds(stats.meanCorrectSeconds))")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text("\(stats.misses) missed")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(stats.misses == 0 ? .green : .red)
            }

            ScrollView {
                LazyVStack(spacing: 0) {
                    headerRow
                    Divider()
                    ForEach(stats.rows, id: \.note) { row in
                        noteRow(row.note, row.record)
                    }
                }
            }
            .frame(maxHeight: 420)

            Button("Run again", action: restart)
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
        }
        .padding()
    }

    private var headerRow: some View {
        HStack(spacing: 0) {
            cell("NOTE", width: columnWidth, weight: .semibold)
            cell("ASKED", width: columnWidth)
            cell("RIGHT", width: columnWidth)
            cell("MISSED", width: columnWidth)
            cell("TIME", width: columnWidth)
            cell("ACCURACY", width: columnWidth)
        }
        .foregroundStyle(.secondary)
        .font(.system(size: 11, weight: .medium, design: .monospaced))
    }

    private func noteRow(_ note: UInt32, _ record: NoteEvaluation) -> some View {
        let untouched = record.attempts == 0
        return HStack(spacing: 0) {
            cell(midiNoteName(note), width: columnWidth, weight: .semibold)
            cell(untouched ? "—" : "\(record.attempts)", width: columnWidth)
            cell(untouched ? "—" : "\(record.correct)", width: columnWidth)
            cell(untouched ? "—" : "\(record.missed)", width: columnWidth,
                 colour: record.missed == 0 ? nil : .red)
            cell(untouched ? "—" : seconds(record.meanCorrectSeconds), width: columnWidth)
            cell(untouched ? "—" : percent(record.accuracy), width: columnWidth,
                 colour: untouched ? nil : accuracyColour(record.accuracy))
        }
        .font(.system(size: 13, weight: .regular, design: .monospaced))
        .padding(.vertical, 1)
    }

    private func cell(_ text: String,
                      width: CGFloat,
                      weight: Font.Weight = .regular,
                      colour: Color? = nil) -> some View {
        Text(text)
            .font(.system(size: 13, weight: weight, design: .monospaced))
            .foregroundStyle(colour ?? Color.primary)
            .frame(width: width, alignment: .leading)
    }

    private func percent(_ value: Double) -> String {
        String(format: "%.0f%%", value * 100)
    }

    private func seconds(_ value: Double?) -> String {
        guard let value else { return "—" }
        return String(format: "%.2f s", value)
    }

    private func accuracyColour(_ value: Double) -> Color {
        if value >= 0.9 { return .green }
        if value >= 0.7 { return .primary }
        return .red
    }
}

/// A small sample run for the preview.
private func previewStats() -> EvaluationStats {
    var stats = EvaluationStats()
    var generator = SystemRandomNumberGenerator()
    for _ in 0..<120 {
        guard let note = evaluationNotes.randomElement(using: &generator) else { continue }
        stats.recordCorrect(note: note, seconds: 1.4)
    }
    stats.recordMiss(note: 60)
    return stats
}

#Preview {
    EvaluationResultsView(stats: previewStats())
}
