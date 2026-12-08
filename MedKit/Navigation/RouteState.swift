//
//  RouteState.swift
//  MedKit
//
//  Created by Rishik Dev on 08/12/26.
//

import SwiftUI

extension EnvironmentValues {
    /// The navigation route of the screen a view belongs to. `nil` outside a tab's navigation.
    @Entry var screenRoute: NavigationPathEnum? = nil
}

/// Like `@State`, but kept by the tab's `NavigationRouter` for as long as the screen stays open.
///
/// Switching between one and two columns (e.g. folding or unfolding an iPhone Duo) rebuilds the screens,
/// which resets `@State`. Use this for unsaved input, such as a draft that's only saved when tapping Done.
/// `key` must be unique among the `RouteState` properties of the views on one screen.
@propertyWrapper
struct RouteState<Value>: DynamicProperty {
    @Environment(NavigationRouter.self) private var router: NavigationRouter?
    @Environment(\.screenRoute) private var route
    /// Holds the value too, so changing it updates the view (and when there's no router, e.g. in previews).
    @State private var localValue: Value
    private let key: String

    init(wrappedValue: Value, _ key: String) {
        _localValue = State(initialValue: wrappedValue)
        self.key = key
    }

    var wrappedValue: Value {
        get {
            if let route, let saved: Value = router?.screenState(for: route, key: key) {
                return saved
            }
            return localValue
        }
        nonmutating set {
            localValue = newValue
            if let route {
                router?.saveScreenState(newValue, for: route, key: key)
            }
        }
    }

    var projectedValue: Binding<Value> {
        Binding(
            get: { wrappedValue },
            set: { wrappedValue = $0 }
        )
    }
}
