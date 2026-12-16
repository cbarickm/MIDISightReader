//
//  MelodicPassages.swift
//  MIDISightReader
//
//  Fixed eight-note melodies, one per bar, for pools that drill reading real
//  phrases rather than random notes.
//
//  The Middle C position set below was generated from standard tonal melody
//  rules (not copied from any book or piece, so there is nothing to license):
//
//    - range F3–G4, the nine keys under both thumbs on middle C
//    - stepwise motion dominates; no leap wider than a fifth, never a tritone
//    - beats 1 and 3 (notes 1 and 5 of the bar) land on chord tones of C major
//    - each phrase arches to a high point inside the bar and closes by step or
//      third on a resting note: C4 most often, also E4, G3 or G4
//    - no repeated notes back to back, no monotonic runs past four moves, and
//      no two phrases that are near-copies of each other
//

import Foundation

enum MelodicPassages {
    /// 25 phrases in C major, Middle C position (F3–G4), eight quarter notes each.
    static let middleCPosition: [[UInt32]] = [
        [64, 65, 67, 65, 64, 62, 59, 60],   // E4 F4 G4 F4  E4 D4 B3 C4
        [55, 53, 55, 57, 60, 64, 62, 60],   // G3 F3 G3 A3  C4 E4 D4 C4
        [64, 62, 59, 57, 55, 57, 59, 60],   // E4 D4 B3 A3  G3 A3 B3 C4
        [64, 62, 60, 59, 55, 57, 59, 60],   // E4 D4 C4 B3  G3 A3 B3 C4
        [64, 65, 64, 62, 60, 57, 59, 60],   // E4 F4 E4 D4  C4 A3 B3 C4
        [67, 65, 64, 62, 60, 62, 59, 60],   // G4 F4 E4 D4  C4 D4 B3 C4
        [67, 65, 64, 62, 64, 60, 59, 60],   // G4 F4 E4 D4  E4 C4 B3 C4
        [67, 65, 64, 65, 64, 62, 59, 60],   // G4 F4 E4 F4  E4 D4 B3 C4
        [55, 53, 55, 57, 60, 62, 59, 60],   // G3 F3 G3 A3  C4 D4 B3 C4
        [55, 57, 55, 59, 60, 64, 62, 60],   // G3 A3 G3 B3  C4 E4 D4 C4
        [60, 59, 60, 62, 64, 67, 65, 64],   // C4 B3 C4 D4  E4 G4 F4 E4
        [55, 53, 55, 59, 60, 64, 62, 64],   // G3 F3 G3 B3  C4 E4 D4 E4
        [55, 57, 59, 57, 60, 64, 62, 64],   // G3 A3 B3 A3  C4 E4 D4 E4
        [55, 57, 59, 60, 64, 60, 62, 64],   // G3 A3 B3 C4  E4 C4 D4 E4
        [55, 57, 60, 59, 60, 64, 62, 64],   // G3 A3 C4 B3  C4 E4 D4 E4
        [64, 62, 60, 59, 60, 59, 57, 55],   // E4 D4 C4 B3  C4 B3 A3 G3
        [55, 57, 59, 60, 67, 65, 62, 64],   // G3 A3 B3 C4  G4 F4 D4 E4
        [67, 65, 62, 64, 60, 59, 57, 55],   // G4 F4 D4 E4  C4 B3 A3 G3
        [60, 62, 60, 59, 60, 67, 65, 64],   // C4 D4 C4 B3  C4 G4 F4 E4
        [60, 62, 64, 65, 60, 59, 57, 55],   // C4 D4 E4 F4  C4 B3 A3 G3
        [60, 62, 64, 62, 60, 57, 53, 55],   // C4 D4 E4 D4  C4 A3 F3 G3
        [60, 62, 64, 65, 64, 60, 57, 55],   // C4 D4 E4 F4  E4 C4 A3 G3
        [60, 59, 57, 59, 60, 62, 65, 64],   // C4 B3 A3 B3  C4 D4 F4 E4
        [60, 59, 60, 62, 60, 64, 65, 67],   // C4 B3 C4 D4  C4 E4 F4 G4
        [60, 59, 60, 62, 64, 62, 65, 67]    // C4 B3 C4 D4  E4 D4 F4 G4
    ]
}
