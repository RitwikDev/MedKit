//
//  SplitDetailColumn.swift
//  MedKit
//
//  Created by Rishik Dev on 04/12/26.
//

import SwiftUI

/// A tab's list + detail navigation, driven by the `NavigationRouter` in the environment.
///
/// With room for two columns, the list sits beside the detail. When narrow (e.g. a folded iPhone Duo), it's a
/// plain navigation stack with the detail pushed on top of the list. `NavigationSplitView`'s own collapsed mode
/// isn't used: with screens pushed inside the detail column it reports the visible column unreliably, which
/// left the wrong screen on top after Back or Save.
struct AdaptiveSplitView<ListContent: View, Placeholder: View>: View {
    @Environment(NavigationRouter.self) private var router
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @ViewBuilder let list: ListContent
    @ViewBuilder let placeholder: Placeholder
    /// The size class the layout was last built for. Not observed, as it's only used to notice the switch.
    @State private var layoutSizeClass = LayoutSizeClass()

    var body: some View {
        @Bindable var router = router

        // Noticed here, before the new layout's navigation stack is created, because that stack reports an
        // empty path as soon as it appears.
        if layoutSizeClass.value != horizontalSizeClass {
            if layoutSizeClass.value != nil {
                router.beginLayoutSwitch()
            }
            layoutSizeClass.value = horizontalSizeClass
        }

        return layout
            .onChange(of: horizontalSizeClass) {
                // Once the new layout has appeared.
                DispatchQueue.main.async {
                    router.endLayoutSwitch()
                }
            }
    }

    @ViewBuilder
    private var layout: some View {
        @Bindable var router = router

        if horizontalSizeClass == .compact {
            NavigationStack(path: $router.stack) {
                list
                    .navigationDestination(for: NavigationPathEnum.self) { route in
                        route.destination
                    }
            }
        } else {
            NavigationSplitView {
                list
            } detail: {
                SplitDetailColumn {
                    placeholder
                }
            }
        }
    }
}

private final class LayoutSizeClass {
    var value: UserInterfaceSizeClass?
}

/// The detail column of a two-column layout: a navigation stack rooted at the router's current detail screen.
/// Screens pushed with `NavigationRouter.navigate(to:)` stack up inside this column.
private struct SplitDetailColumn<Placeholder: View>: View {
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
