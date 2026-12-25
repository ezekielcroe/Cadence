//
//  StudyPalette.swift
//  Cadence
//
//  Each running study gets its own colour. Buttons use the deep shade
//  behind white text; marks use a lighter shade in dark mode.
//

import SwiftUI

enum StudyPalette {

    private static let shades: [(deep: String, light: String)] = [
        ("#5452CF", "#A5A3FF"),
        ("#0B7560", "#5FD3B8"),
        ("#B04A12", "#FF9D66"),
        ("#A2387F", "#F08CCF"),
        ("#1F6FB5", "#7DBDF5"),
        ("#8A5A24", "#DCAE76"),
    ]

    static var size: Int { shades.count }

    private static func shade(_ index: Int) -> (deep: String, light: String) {
        shades[((index % size) + size) % size]
    }

    static func button(_ index: Int) -> Color { Color(hex: shade(index).deep) }

    static func mark(_ index: Int, in scheme: ColorScheme) -> Color {
        Color(hex: scheme == .dark ? shade(index).light : shade(index).deep)
    }
}
