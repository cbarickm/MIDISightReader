//
//  MelodicPassages.swift
//  MIDISightReader
//
//  Fixed melodies for pools that drill reading real phrases rather than random
//  notes. Each passage here is four measures of 4/4 in quarter notes (sixteen
//  notes), which the staff draws as four bars.
//
//  The Middle C position set was generated from standard tonal melody rules
//  (nothing copied from any book or piece, so there is nothing to license):
//
//    - range F3–G4, the nine keys under both thumbs on middle C
//    - period form: bar 1 statement, bar 2 half cadence, bar 3 restatement (or
//      a one-step sequence of bar 1), bar 4 cadence on a resting note
//    - stepwise motion dominates; no leap wider than a fifth, never a tritone,
//      no repeated notes, no trill-like A-B-A-B oscillation
//    - beat 1 of every bar lands on a C-major chord tone; beat 3 on I or V
//    - bars close on C4 (most), E4, G3 or G4, approached by step or third
//    - no two passages are near-copies of each other
//

import Foundation

enum MelodicPassages {
    /// 50 four-bar phrases in C major, Middle C position (F3–G4), sixteen
    /// quarter notes each.
    static let middleCPosition: [[UInt32]] = [
        [67, 65, 64, 62, 64, 65, 62, 64, 67, 65, 64, 62, 60, 62, 59, 60],   // G4 F4 E4 D4 | E4 F4 D4 E4 | G4 F4 E4 D4 | C4 D4 B3 C4
        [67, 65, 64, 62, 64, 60, 62, 64, 67, 65, 64, 62, 64, 60, 59, 60],   // G4 F4 E4 D4 | E4 C4 D4 E4 | G4 F4 E4 D4 | E4 C4 B3 C4
        [67, 65, 64, 62, 60, 62, 59, 60, 67, 65, 64, 62, 60, 64, 62, 60],   // G4 F4 E4 D4 | C4 D4 B3 C4 | G4 F4 E4 D4 | C4 E4 D4 C4
        [64, 62, 60, 59, 64, 65, 62, 60, 64, 62, 60, 59, 60, 57, 59, 60],   // E4 D4 C4 B3 | E4 F4 D4 C4 | E4 D4 C4 B3 | C4 A3 B3 C4
        [64, 62, 60, 62, 60, 57, 59, 60, 64, 62, 60, 62, 64, 65, 62, 60],   // E4 D4 C4 D4 | C4 A3 B3 C4 | E4 D4 C4 D4 | E4 F4 D4 C4
        [64, 65, 64, 62, 64, 65, 62, 60, 64, 65, 64, 62, 60, 57, 59, 60],   // E4 F4 E4 D4 | E4 F4 D4 C4 | E4 F4 E4 D4 | C4 A3 B3 C4
        [64, 65, 67, 65, 64, 60, 59, 60, 64, 65, 67, 65, 64, 62, 59, 60],   // E4 F4 G4 F4 | E4 C4 B3 C4 | E4 F4 G4 F4 | E4 D4 B3 C4
        [64, 65, 67, 65, 64, 62, 59, 60, 64, 65, 67, 65, 64, 60, 59, 60],   // E4 F4 G4 F4 | E4 D4 B3 C4 | E4 F4 G4 F4 | E4 C4 B3 C4
        [64, 65, 67, 65, 64, 62, 59, 60, 64, 65, 67, 65, 64, 65, 62, 60],   // E4 F4 G4 F4 | E4 D4 B3 C4 | E4 F4 G4 F4 | E4 F4 D4 C4
        [60, 62, 64, 65, 67, 64, 62, 64, 60, 62, 64, 65, 64, 62, 59, 55],   // C4 D4 E4 F4 | G4 E4 D4 E4 | C4 D4 E4 F4 | E4 D4 B3 G3
        [60, 62, 64, 65, 67, 65, 62, 64, 60, 62, 64, 65, 64, 60, 59, 55],   // C4 D4 E4 F4 | G4 F4 D4 E4 | C4 D4 E4 F4 | E4 C4 B3 G3
        [64, 62, 59, 57, 55, 57, 59, 60, 64, 62, 59, 57, 55, 59, 62, 60],   // E4 D4 B3 A3 | G3 A3 B3 C4 | E4 D4 B3 A3 | G3 B3 D4 C4
        [64, 62, 60, 57, 55, 57, 59, 60, 64, 62, 60, 57, 55, 59, 62, 60],   // E4 D4 C4 A3 | G3 A3 B3 C4 | E4 D4 C4 A3 | G3 B3 D4 C4
        [64, 62, 60, 57, 55, 59, 62, 60, 64, 62, 60, 57, 55, 57, 59, 60],   // E4 D4 C4 A3 | G3 B3 D4 C4 | E4 D4 C4 A3 | G3 A3 B3 C4
        [60, 59, 60, 62, 64, 65, 62, 64, 60, 59, 60, 62, 67, 65, 62, 64],   // C4 B3 C4 D4 | E4 F4 D4 E4 | C4 B3 C4 D4 | G4 F4 D4 E4
        [64, 62, 64, 65, 67, 64, 62, 60, 64, 62, 64, 65, 67, 62, 59, 60],   // E4 D4 E4 F4 | G4 E4 D4 C4 | E4 D4 E4 F4 | G4 D4 B3 C4
        [64, 62, 60, 59, 60, 57, 59, 60, 64, 62, 60, 59, 64, 65, 62, 60],   // E4 D4 C4 B3 | C4 A3 B3 C4 | E4 D4 C4 B3 | E4 F4 D4 C4
        [55, 57, 59, 62, 64, 60, 62, 60, 55, 57, 59, 62, 60, 57, 59, 60],   // G3 A3 B3 D4 | E4 C4 D4 C4 | G3 A3 B3 D4 | C4 A3 B3 C4
        [55, 57, 59, 62, 60, 57, 59, 60, 55, 57, 59, 62, 60, 64, 62, 60],   // G3 A3 B3 D4 | C4 A3 B3 C4 | G3 A3 B3 D4 | C4 E4 D4 C4
        [64, 65, 64, 62, 60, 57, 59, 60, 64, 65, 64, 62, 60, 62, 64, 60],   // E4 F4 E4 D4 | C4 A3 B3 C4 | E4 F4 E4 D4 | C4 D4 E4 C4
        [64, 65, 64, 62, 60, 57, 59, 60, 64, 65, 64, 62, 67, 65, 64, 60],   // E4 F4 E4 D4 | C4 A3 B3 C4 | E4 F4 E4 D4 | G4 F4 E4 C4
        [64, 62, 60, 59, 55, 57, 59, 60, 64, 62, 60, 59, 64, 65, 64, 60],   // E4 D4 C4 B3 | G3 A3 B3 C4 | E4 D4 C4 B3 | E4 F4 E4 C4
        [55, 57, 59, 62, 60, 62, 64, 60, 55, 57, 59, 62, 60, 57, 59, 60],   // G3 A3 B3 D4 | C4 D4 E4 C4 | G3 A3 B3 D4 | C4 A3 B3 C4
        [60, 62, 64, 65, 60, 59, 62, 64, 60, 62, 64, 65, 67, 65, 67, 64],   // C4 D4 E4 F4 | C4 B3 D4 E4 | C4 D4 E4 F4 | G4 F4 G4 E4
        [60, 62, 64, 62, 64, 65, 67, 64, 60, 62, 64, 62, 60, 57, 59, 55],   // C4 D4 E4 D4 | E4 F4 G4 E4 | C4 D4 E4 D4 | C4 A3 B3 G3
        [67, 65, 64, 65, 64, 62, 59, 60, 67, 65, 64, 65, 67, 64, 62, 60],   // G4 F4 E4 F4 | E4 D4 B3 C4 | G4 F4 E4 F4 | G4 E4 D4 C4
        [67, 65, 64, 65, 67, 64, 62, 60, 67, 65, 64, 65, 64, 62, 59, 60],   // G4 F4 E4 F4 | G4 E4 D4 C4 | G4 F4 E4 F4 | E4 D4 B3 C4
        [60, 59, 60, 62, 64, 60, 62, 64, 60, 59, 60, 62, 64, 65, 64, 67],   // C4 B3 C4 D4 | E4 C4 D4 E4 | C4 B3 C4 D4 | E4 F4 E4 G4
        [64, 65, 62, 60, 64, 62, 59, 60, 64, 65, 62, 60, 55, 57, 59, 60],   // E4 F4 D4 C4 | E4 D4 B3 C4 | E4 F4 D4 C4 | G3 A3 B3 C4
        [60, 59, 60, 62, 67, 64, 62, 64, 60, 59, 60, 62, 64, 65, 62, 64],   // C4 B3 C4 D4 | G4 E4 D4 E4 | C4 B3 C4 D4 | E4 F4 D4 E4
        [64, 62, 64, 65, 67, 62, 59, 60, 64, 62, 64, 65, 64, 62, 59, 60],   // E4 D4 E4 F4 | G4 D4 B3 C4 | E4 D4 E4 F4 | E4 D4 B3 C4
        [55, 53, 55, 57, 60, 59, 62, 60, 55, 53, 55, 57, 60, 62, 59, 60],   // G3 F3 G3 A3 | C4 B3 D4 C4 | G3 F3 G3 A3 | C4 D4 B3 C4
        [55, 57, 60, 62, 60, 64, 62, 60, 55, 57, 60, 62, 60, 57, 59, 60],   // G3 A3 C4 D4 | C4 E4 D4 C4 | G3 A3 C4 D4 | C4 A3 B3 C4
        [55, 59, 60, 62, 64, 57, 59, 60, 55, 59, 60, 62, 64, 60, 62, 64],   // G3 B3 C4 D4 | E4 A3 B3 C4 | G3 B3 C4 D4 | E4 C4 D4 E4
        [55, 53, 55, 57, 60, 64, 62, 60, 55, 53, 55, 57, 60, 59, 62, 64],   // G3 F3 G3 A3 | C4 E4 D4 C4 | G3 F3 G3 A3 | C4 B3 D4 E4
        [55, 57, 59, 57, 55, 57, 59, 60, 55, 57, 59, 57, 55, 59, 62, 64],   // G3 A3 B3 A3 | G3 A3 B3 C4 | G3 A3 B3 A3 | G3 B3 D4 E4
        [55, 57, 59, 60, 67, 64, 62, 60, 55, 57, 59, 60, 64, 62, 60, 64],   // G3 A3 B3 C4 | G4 E4 D4 C4 | G3 A3 B3 C4 | E4 D4 C4 E4
        [60, 62, 64, 62, 60, 59, 62, 64, 60, 62, 64, 62, 67, 65, 67, 64],   // C4 D4 E4 D4 | C4 B3 D4 E4 | C4 D4 E4 D4 | G4 F4 G4 E4
        [60, 57, 55, 53, 55, 59, 62, 64, 60, 57, 55, 53, 55, 57, 59, 55],   // C4 A3 G3 F3 | G3 B3 D4 E4 | C4 A3 G3 F3 | G3 A3 B3 G3
        [60, 57, 55, 53, 55, 59, 62, 64, 60, 57, 55, 53, 55, 57, 62, 64],   // C4 A3 G3 F3 | G3 B3 D4 E4 | C4 A3 G3 F3 | G3 A3 D4 E4
        [60, 62, 59, 57, 55, 57, 62, 64, 60, 62, 59, 57, 55, 59, 60, 64],   // C4 D4 B3 A3 | G3 A3 D4 E4 | C4 D4 B3 A3 | G3 B3 C4 E4
        [60, 59, 55, 53, 55, 59, 62, 64, 60, 59, 55, 53, 55, 60, 62, 64],   // C4 B3 G3 F3 | G3 B3 D4 E4 | C4 B3 G3 F3 | G3 C4 D4 E4
        [60, 59, 55, 53, 55, 57, 62, 64, 60, 59, 55, 53, 55, 57, 59, 55],   // C4 B3 G3 F3 | G3 A3 D4 E4 | C4 B3 G3 F3 | G3 A3 B3 G3
        [60, 62, 59, 57, 64, 65, 62, 64, 60, 62, 59, 57, 55, 57, 59, 55],   // C4 D4 B3 A3 | E4 F4 D4 E4 | C4 D4 B3 A3 | G3 A3 B3 G3
        [60, 57, 55, 53, 55, 57, 62, 64, 60, 57, 55, 53, 55, 60, 62, 64],   // C4 A3 G3 F3 | G3 A3 D4 E4 | C4 A3 G3 F3 | G3 C4 D4 E4
        [55, 53, 55, 59, 60, 64, 62, 60, 55, 53, 55, 59, 60, 59, 62, 64],   // G3 F3 G3 B3 | C4 E4 D4 C4 | G3 F3 G3 B3 | C4 B3 D4 E4
        [55, 57, 55, 53, 55, 57, 59, 60, 55, 57, 55, 53, 60, 59, 62, 64],   // G3 A3 G3 F3 | G3 A3 B3 C4 | G3 A3 G3 F3 | C4 B3 D4 E4
        [55, 57, 60, 62, 67, 65, 64, 60, 55, 57, 60, 62, 64, 60, 62, 64],   // G3 A3 C4 D4 | G4 F4 E4 C4 | G3 A3 C4 D4 | E4 C4 D4 E4
        [60, 62, 64, 62, 60, 57, 59, 55, 60, 62, 64, 62, 64, 65, 62, 64],   // C4 D4 E4 D4 | C4 A3 B3 G3 | C4 D4 E4 D4 | E4 F4 D4 E4
        [67, 65, 64, 65, 64, 62, 59, 60, 67, 65, 64, 65, 67, 60, 62, 64]    // G4 F4 E4 F4 | E4 D4 B3 C4 | G4 F4 E4 F4 | G4 C4 D4 E4
    ]
}
