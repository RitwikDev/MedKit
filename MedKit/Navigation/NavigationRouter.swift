//
//  NavigationRouter.swift
//  MedKit
//
//  Created by Ritwik Dev on 30/05/26.
//


import SwiftUI

/// Navigation state for one tab's list + detail layout (see `AdaptiveSplitView`).
///
/// `detail` is the screen at the root of the detail column, and `path` holds the screens pushed on top of it.
/// When there's only room for one column (e.g. a folded iPhone Duo), the same screens form a single stack
/// pushed on top of the list (`stack`), so switching layouts keeps what's open.
@Observable
class NavigationRouter {
    /// The screen at the root of the detail column. `nil` shows the placeholder.
    private(set) var detail: NavigationPathEnum?
    /// Changes every time a new detail is shown, so the detail screen is recreated
    /// with fresh state even when the same item is shown again.
    private(set) var detailID = UUID()
    /// Screens pushed on top of `detail` within the detail column.
    var path: [NavigationPathEnum] = [] {
        didSet {
            if layoutSwitchSnapshot == nil {
                discardClosedScreenStates()
            }
        }
    }
    /// Whether the full-screen camera for scanning a medicine is shown.
    var isScannerPresented = false
    /// The sheet for adding or editing a vital entry, presented by the Charts tab outside its list + detail
    /// layout so it stays open when switching layouts.
    var vitalEntrySheet: VitalEntrySheet?

    /// Unsaved state of the screens that are open (see `RouteState`), which would otherwise be lost
    /// when switching between one and two columns rebuilds them. Observed, so that a change always updates
    /// the screen, even when a rebuilt view's own copy of the value happens to be unchanged.
    private var screenStates: [ScreenStateKey: Any] = [:]

    /// The medicine form's editor, kept here because switching between one and two columns rebuilds the form;
    /// without it, unsaved edits would be lost on folding or unfolding.
    @ObservationIgnored private var medicineEditor: MedicineEditorViewModel?

    /// What was open when the layout started switching between one and two columns (see `beginLayoutSwitch()`).
    @ObservationIgnored private var layoutSwitchSnapshot: (detail: NavigationPathEnum?, detailID: UUID, path: [NavigationPathEnum])?

    /// The single-column stack: the detail root followed by the screens pushed on top of it.
    var stack: [NavigationPathEnum] {
        get {
            (detail.map { [$0] } ?? []) + path
        }
        set {
            if layoutSwitchSnapshot != nil {
                // Not the user navigating, so nothing is closed for good (see `beginLayoutSwitch()`).
                detail = newValue.first
                path = Array(newValue.dropFirst())
                return
            }
            guard let root = newValue.first else {
                popToRoot()
                return
            }
            if root != detail {
                show(root)
            }
            path = Array(newValue.dropFirst())
        }
    }

    /// Shows `route` as the new root of the detail column, replacing whatever was there.
    func show(_ route: NavigationPathEnum) {
        path = []
        detail = route
        detailID = UUID()
        medicineEditor = nil
        vitalEntrySheet = nil
        screenStates = [:]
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

    /// Call when the layout starts switching between one and two columns, e.g. on folding or unfolding an iPhone Duo.
    ///
    /// The navigation stack created for the new layout reports an empty path as it appears, which would otherwise
    /// close every open screen and discard its unsaved state. Until `endLayoutSwitch()`, such changes are applied
    /// to what's shown but don't close anything for good.
    func beginLayoutSwitch() {
        guard layoutSwitchSnapshot == nil else { return }
        layoutSwitchSnapshot = (detail, detailID, path)
    }

    /// Call once the new layout is in place, to show again the screens that were open before the switch.
    func endLayoutSwitch() {
        guard let snapshot = layoutSwitchSnapshot else { return }
        layoutSwitchSnapshot = nil

        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            detail = snapshot.detail
            detailID = snapshot.detailID
            path = snapshot.path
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
        path = []
        detail = nil
        medicineEditor = nil
        vitalEntrySheet = nil
        screenStates = [:]
    }

    /// The editor for the medicine form that's open, reused while the same medicine stays open.
    @MainActor
    func medicineEditor(for medicine: Medicine) -> MedicineEditorViewModel {
        if let medicineEditor, medicineEditor.medicine.id == medicine.id {
            return medicineEditor
        }
        let editor = MedicineEditorViewModel(medicine: medicine)
        medicineEditor = editor
        return editor
    }

    // MARK: - Screen state

    func screenState<Value>(for route: NavigationPathEnum, key: String) -> Value? {
        screenStates[ScreenStateKey(route: route, key: key)] as? Value
    }

    /// Ignored once the screen has closed, so a screen that's animating away can't leave stale state behind.
    func saveScreenState<Value>(_ value: Value, for route: NavigationPathEnum, key: String) {
        guard stack.contains(route) else { return }
        screenStates[ScreenStateKey(route: route, key: key)] = value
    }

    func discardScreenStates(for route: NavigationPathEnum, keys: [String]) {
        for key in keys {
            screenStates[ScreenStateKey(route: route, key: key)] = nil
        }
    }

    private func discardClosedScreenStates() {
        let openRoutes = stack
        screenStates = screenStates.filter { openRoutes.contains($0.key.route) }
    }
}

private struct ScreenStateKey: Hashable {
    let route: NavigationPathEnum
    let key: String
}
