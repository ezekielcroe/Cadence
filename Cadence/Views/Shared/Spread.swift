//
//  Spread.swift
//  Cadence
//
//  Two pages side by side, like an open book. It's for the open iPhone Duo,
//  where the gap between them sits on the fold, and for iPad.
//
//    Halves   two parts that each look after their own scrolling
//    Spread   a page of cards, on two pages when there's room and on one
//             when there isn't
//
//  Both go by the space there is, never by the device or its hinge.
//

import SwiftUI

/// Side by side when the space is wide, one above the other when it's tall.
struct Halves<First: View, Second: View>: View {
    @ViewBuilder let first: First
    @ViewBuilder let second: Second

    var body: some View {
        if #available(iOS 27.1, *) {
            // Keeps both off the fold while iPhone Duo is partly open.
            ArrangementView { first } secondary: { second }
                .arrangementViewStyle(.split)
                // A hard edge under the title would stop short between the two.
                .scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            GeometryReader { area in
                let layout = area.size.width > area.size.height
                    ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
                layout {
                    first.frame(maxWidth: .infinity, maxHeight: .infinity)
                    second.frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }
}

/// A page of cards that scrolls. On one page the second part follows the
/// first. Each part is told which it is, for a card that belongs in a
/// different place when there are two.
struct Spread<First: View, Second: View>: View {
    var spacing: CGFloat = 16
    @ViewBuilder let first: (_ hasTwoPages: Bool) -> First
    @ViewBuilder let second: (_ hasTwoPages: Bool) -> Second
    @Environment(\.hasRoomForTwo) private var hasRoomForTwo

    /// Two columns narrower than this squeeze the cards.
    private static var narrowest: CGFloat { 700 }

    var body: some View {
        GeometryReader { area in
            if hasRoomForTwo, area.size.width >= Self.narrowest, area.isWide {
                Halves {
                    page { first(true) }
                } second: {
                    page { second(true) }
                }
            } else {
                page {
                    first(false)
                    second(false)
                }
            }
        }
    }

    private func page(@ViewBuilder content: () -> some View) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: spacing, content: content)
                .frame(maxWidth: 640)
                .padding()
                .frame(maxWidth: .infinity)
        }
    }
}

extension GeometryProxy {
    /// Wider than it is tall, keyboard or not. The safe area is added back
    /// as the keyboard is taken out of the size.
    var isWide: Bool {
        size.width + safeAreaInsets.leading + safeAreaInsets.trailing
            > size.height + safeAreaInsets.top + safeAreaInsets.bottom
    }
}

extension EnvironmentValues {
    /// Room for two pages at once: the open iPhone Duo and iPad, but not an
    /// iPhone on its side, and not at text sizes that need the full width.
    var hasRoomForTwo: Bool {
        horizontalSizeClass == .regular && verticalSizeClass == .regular && !dynamicTypeSize.isAccessibilitySize
    }
}
