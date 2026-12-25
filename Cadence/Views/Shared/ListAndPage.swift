//
//  ListAndPage.swift
//  Cadence
//
//  A list, and the page for whatever is opened from it. When there's room
//  and the space is wide they sit side by side, either side of the fold on
//  iPhone Duo. Otherwise the page is pushed over the list.
//

import SwiftUI

struct ListAndPage<Page: Hashable, Content: View, PageContent: View>: View {
    /// What was opened from the list. Nil again on going back to it.
    @Binding var opened: Page?
    /// Beside the list until something is opened. Never pushed over it.
    let standIn: Page?
    /// For a list with controls at the top, which leave no room for a large one.
    var hasSmallTitle = false
    /// Given the page that's beside the list, to highlight its row. Nil when
    /// the list is alone.
    @ViewBuilder let list: (_ highlighted: Page?) -> Content
    /// It mustn't bring a `NavigationStack`, as links in it would do nothing
    /// once the page is pushed over the list.
    @ViewBuilder let page: (Page) -> PageContent

    @Environment(\.hasRoomForTwo) private var hasRoomForTwo

    var body: some View {
        GeometryReader { area in
            let isBeside = hasRoomForTwo && area.isWide
            columns(isBeside: isBeside)
                // In a tall space the system would lay the list over the page.
                .environment(\.horizontalSizeClass, isBeside ? .regular : .compact)
        }
        // The columns stop short of iPad's tab bar, which would sit on white.
        .background { Paper() }
    }

    private func columns(isBeside: Bool) -> some View {
        // The list has no set width: with one, the system no longer moves the
        // divide onto the fold when iPhone Duo is partly open.
        //
        // Alone, the list always comes first and what's opened is pushed over
        // it, so there's a way back after folding the phone.
        NavigationSplitView(columnVisibility: .constant(.all),
                            preferredCompactColumn: .constant(.sidebar)) {
            list(isBeside ? opened ?? standIn : nil)
                .navigationBarTitleDisplayMode(isBeside || hasSmallTitle ? .inline : .automatic)
                .toolbar(removing: .sidebarToggle)
                .navigationDestination(item: $opened) { opened in
                    page(opened).id(opened)   // each page starts afresh
                }
        } detail: {
            NavigationStack {
                if let standIn { page(standIn) } else { Paper() }
            }
            .id(standIn)
        }
        .navigationSplitViewStyle(.balanced)
    }
}

extension View {
    /// For every row of a list in `ListAndPage`, as the system would make
    /// them grey beside a page. Highlighted, it's the row of that page.
    func cardRow(isHighlighted: Bool = false) -> some View {
        listRowBackground(isHighlighted ? Color.well : .card)
    }
}
