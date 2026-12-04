//
//  SplitDetailColumn.swift
//  MedKit
//
//  Created by Rishik Dev on 04/12/26.
//

import SwiftUI

/// The detail column of a tab's split view: a navigation stack rooted at the router's current detail screen.
/// Screens pushed with `NavigationRouter.navigate(to:)` stack up inside this column.
struct SplitDetailColumn<Placeholder: View>: View {
    @Environment(NavigationRouter.self) private var router
    @ViewBuilder let placeholder: Placeholder

    var body: some View {
        @Bindable var router = router

        NavigationStack(path: $router.path) {
            Group {
                if let detail = router.detail {
                    detail.destination
                        // A new identity per `show(_:)`, so forms start with fresh state.
                        .id(router.detailID)
                } else {
                    placeholder
                }
            }
            .navigationDestination(for: NavigationPathEnum.self) { route in
                route.destination
            }
        }
    }
}

/// Tracks the list column of a tab's split view so the router knows when the user goes Back to the list
/// while the split view is collapsed (e.g. a folded iPhone Duo).
private struct SplitListColumnModifier: ViewModifier {
    @Environment(NavigationRouter.self) private var router
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    /// Set when a detail screen covers the list in the collapsed layout.
    @State private var isCoveredByDetail = false

    func body(content: Content) -> some View {
        content
            .onDisappear {
                isCoveredByDetail = horizontalSizeClass == .compact && router.compactColumn == .detail
            }
            .onAppear {
                // The list is back on screen after a detail covered it, so the user went Back.
                if isCoveredByDetail {
                    isCoveredByDetail = false
                    router.popToRoot()
                }
            }
    }
}

extension View {
    /// Attach to the content of a split view's list column. See `SplitListColumnModifier`.
    func splitListColumn() -> some View {
        modifier(SplitListColumnModifier())
    }
}
