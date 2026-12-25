//
//  Look.swift
//  Cadence
//
//  How Cadence looks: warm paper, brown ink, the icon's blue for anything
//  you can tap, and rounded type. The colours are in the asset catalogue,
//  each with a light and a dark version.
//
//  Ink is set on pages and pieces, never on the root or on a list: there it
//  would also take the blue off buttons and the red off Delete. For quieter
//  text use .inkSoft and .inkFaint, since .secondary is too pale here.
//

import SwiftUI

extension Color {
    /// What sits on the canvas. It's the system's own, so lists and cards
    /// always agree, in sheets as well.
    static let card = Color(.secondarySystemGroupedBackground)
}

extension View {
    /// Type and tint for everything inside. Set once, on the app's root.
    func cadenceLook() -> some View {
        self
            .fontDesign(.rounded)
            .tint(.accent)
            .toggleStyle(DeepToggleStyle())
    }

    /// The panel that groups things on a page.
    func card(padding: CGFloat = 16, fill: Color = .card) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(fill)
                    .strokeBorder(Color.ink.opacity(0.07), lineWidth: 1)
                    .shadow(color: .black.opacity(0.04), radius: 8, y: 2)
            }
    }

    /// For titles over a section that are more than one piece of text.
    func sectionTitleStyle() -> some View {
        self
            .font(.title3.weight(.semibold))
            .foregroundStyle(Color.ink)
    }

    /// Warm paper behind a list, a form or a page.
    func paper() -> some View {
        self
            .scrollContentBackground(.hidden)
            .headerProminence(.increased)
            .background { Paper() }
    }
}

/// The system's switch in the button blue, so its white knob stands out in
/// dark mode, where the lighter blue for text is too close to it.
private struct DeepToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Toggle(configuration)
            .toggleStyle(.switch)
            .tint(.action)
    }
}

/// The canvas, all the way to the edges and on under the keyboard.
struct Paper: View {
    var body: some View {
        Color.canvas.ignoresSafeArea()
    }
}

/// The title over a section of a list.
struct SectionTitle: View {
    let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) { self.title = title }

    var body: some View {
        Text(title).sectionTitleStyle()
    }
}

/// Amber icons on rows that lead somewhere.
struct WarmIconLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        Label {
            configuration.title.foregroundStyle(Color.ink)
        } icon: {
            configuration.icon.foregroundStyle(Color.amber)
        }
    }
}

extension Animation {
    /// The one speed things change at.
    static let quick = Animation.easeOut(duration: 0.2)
}

extension AnyTransition {
    /// For banners at the bottom. With Reduce Motion on, they only fade.
    static var banner: AnyTransition {
        UIAccessibility.isReduceMotionEnabled ? .opacity : .move(edge: .bottom).combined(with: .opacity)
    }
}

/// Navigation titles belong to UIKit, so they need telling separately.
enum BarTitles {
    static func apply() {
        let bar = UINavigationBar.appearance()
        bar.largeTitleTextAttributes = attributes(size: 34, style: .largeTitle, largest: 52)
        bar.titleTextAttributes = attributes(size: 17, style: .headline, largest: 23)
    }

    private static func attributes(size: CGFloat, style: UIFont.TextStyle, largest: CGFloat) -> [NSAttributedString.Key: Any] {
        let plain = UIFont.systemFont(ofSize: size, weight: .semibold)
        let rounded = plain.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: size) } ?? plain
        return [
            .font: UIFontMetrics(forTextStyle: style).scaledFont(for: rounded, maximumPointSize: largest),
            .foregroundColor: UIColor.ink,
        ]
    }
}
