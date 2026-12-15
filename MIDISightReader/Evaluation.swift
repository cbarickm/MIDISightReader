//
//  Evaluation.swift
//  MIDISightReader
//
//  Scoring for evaluation mode: a fixed-length run over the white keys of
//  C major, scored per note, with the time each note took to answer correctly.
//

import Foundation

/// How long an evaluation runs, in answered notes.
let evaluationLength = 500

/// The notes an evaluation asks for: the white keys of C major, C1 to C6.
let evaluationNotes: [UInt32] = {
    let low: UInt32 = 24     // C1
    let high: UInt32 = 84    // C6
    let whiteSemitones: Set<Int> = [0, 2, 4, 5, 7, 9, 11]
    return (low...high).filter { whiteSemitones.contains(Int($0 % 12)) }
}()

/// Everything recorded for one note across a run.
struct NoteEvaluation: Equatable {
    /// Every answer given for this note, right or wrong.
    var attempts = 0
    /// Answers that were right.
    var correct = 0
    /// Answers that were wrong.
    var missed = 0
    /// Sum of the times taken by the right answers, in seconds.
    var correctSeconds: Double = 0

    /// Mean seconds to answer this note correctly, nil until it has been.
    var meanCorrectSeconds: Double? {
        correct > 0 ? correctSeconds / Double(correct) : nil
    }

    /// Share of attempts that were right, 0 when never attempted.
    var accuracy: Double {
        attempts > 0 ? Double(correct) / Double(attempts) : 0
    }
}

/// One line of the results table: a note and what the run recorded for it.
struct NoteRow: Identifiable, Equatable {
    let note: UInt32
    let record: NoteEvaluation

    var id: UInt32 { note }
}

/// The whole run: per-note records plus the run-level counters.
struct EvaluationStats: Equatable {
    /// Notes answered correctly so far out of `evaluationLength`.
    private(set) var completed = 0
    /// Wrong answers given, across every note.
    private(set) var misses = 0
    private(set) var records: [UInt32: NoteEvaluation] = [:]

    var finished: Bool { completed >= evaluationLength }
    var totalAnswered: Int { completed + misses }

    /// Means over the notes actually attempted.
    var meanCorrectSeconds: Double? {
        let answered = records.values.filter { $0.correct > 0 }
        guard !answered.isEmpty else { return nil }
        let seconds = answered.reduce(0.0) { $0 + $1.correctSeconds }
        let count = answered.reduce(0) { $0 + $1.correct }
        return count > 0 ? seconds / Double(count) : nil
    }

    /// Right answers over all answers given, across the run.
    var accuracy: Double {
        totalAnswered > 0 ? Double(completed) / Double(totalAnswered) : 0
    }

    /// One line of the results table.
    var rows: [NoteRow] {
        evaluationNotes.sorted().map { note in
            NoteRow(note: note, record: records[note] ?? NoteEvaluation())
        }
    }

    func record(for note: UInt32) -> NoteEvaluation {
        records[note] ?? NoteEvaluation()
    }

    /// Records a right answer, timed from the prompt. Ignored once the run is
    /// complete so a late keypress cannot inflate the score.
    mutating func recordCorrect(note: UInt32, seconds: Double) {
        guard !finished else { return }
        var entry = records[note] ?? NoteEvaluation()
        entry.attempts += 1
        entry.correct += 1
        entry.correctSeconds += max(0, seconds)
        records[note] = entry
        completed += 1
    }

    /// Records a wrong answer. The prompt stays up, so this does not advance
    /// the run — it only costs accuracy.
    mutating func recordMiss(note: UInt32) {
        guard !finished else { return }
        var entry = records[note] ?? NoteEvaluation()
        entry.attempts += 1
        entry.missed += 1
        records[note] = entry
        misses += 1
    }
}
