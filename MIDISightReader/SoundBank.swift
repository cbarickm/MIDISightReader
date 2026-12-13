//
//  SoundBank.swift
//  MIDISightReader
//
//  Which SoundFont in the app bundle to load.
//

import Foundation

/// Chooses the SoundFont file to load from those present in the bundle.
/// `piano.sf2` wins when it exists; otherwise the first `.sf2` alphabetically,
/// so dropping in any piano font under any name still produces sound.
func pianoSoundBankName(among files: [String]) -> String? {
    let fonts = files.filter { $0.lowercased().hasSuffix(".sf2") }.sorted()
    if let preferred = fonts.first(where: { $0.lowercased() == "piano.sf2" }) {
        return preferred
    }
    return fonts.first
}
