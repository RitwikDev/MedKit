//
//  NavigationRouter.swift
//  MedKit
//
//  Created by Ritwik Dev on 30/05/26.
//


import SwiftUI

/// Navigation state for one tab's list + detail split view.
///
/// `detail` is the screen at the root of the detail column, and `path` holds the screens pushed on top of it.
/// When the split view collapses to a single column (e.g. a folded iPhone Duo), `compactColumn` decides
/// whether the list or the detail is on top.
@Observable
class NavigationRouter {
    /// The screen at the root of the detail column. `nil` shows the placeholder.
    private(set) var detail: NavigationPathEnum?
    /// Changes every time a new detail is shown, so the detail screen is recreated
    /// with fresh state even when the same item is shown again.
    private(set) var detailID = UUID()
    /// Screens pushed on top of `detail` within the detail column.
    var path = NavigationPath()
    /// The column shown when the split view is collapsed. Only the router changes it; see `preferredCompactColumn`.
    private(set) var compactColumn: NavigationSplitViewColumn = .sidebar
    /// Whether the full-screen camera for scanning a medicine is shown.
    var isScannerPresented = false

    /// Binding for `NavigationSplitView(preferredCompactColumn:)`.
    ///
    /// SwiftUI's writes are ignored because they aren't reliable: when collapsed, it also writes `.sidebar`
    /// when a screen pushed on top of the detail root is popped. A real Back to the list is detected by
    /// `splitListColumn()` instead, which calls `popToRoot()`.
    var preferredCompactColumn: Binding<NavigationSplitViewColumn> {
        Binding(get: { self.compactColumn }, set: { _ in })
    }

    /// Shows `route` as the new root of the detail column, replacing whatever was there.
    func show(_ route: NavigationPathEnum) {
        path = NavigationPath()
        detail = route
        detailID = UUID()
        compactColumn = .detail
    }

    /// Pushes `route` within the detail column, or shows it as the detail root if nothing is shown yet.
    func navigate(to route: NavigationPathEnum) {
        if detail == nil {
            show(route)
        } else {
            path.append(route)
        }
    }

    func pop() {
        if !path.isEmpty {
            path.removeLast()
        } else {
            popToRoot()
        }
    }

    /// Closes the detail if it shows an item whose ID was in `oldIDs` but isn't in `newIDs`, i.e. it was deleted.
    /// Items never in the list, such as an unsaved new medicine, are left open.
    func dismissDetailIfRemoved(oldIDs: [UUID], newIDs: [UUID]) {
        guard let itemID = detail?.itemID,
              oldIDs.contains(itemID),
              !newIDs.contains(itemID) else { return }
        popToRoot()
    }

    /// Clears the detail column and returns to the list.
    func popToRoot() {
        path = NavigationPath()
        detail = nil
        compactColumn = .sidebar
    }
}
