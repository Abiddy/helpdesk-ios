//
//  HideMainTabBarEnvironment.swift
//  Helpdecks
//
//  Lets pushed screens (e.g. Comments) hide the custom pill tab bar.
//

import SwiftUI

private struct HideMainTabBarKey: EnvironmentKey {
    static let defaultValue: Binding<Bool> = .constant(false)
}

extension EnvironmentValues {
    var hideMainTabBar: Binding<Bool> {
        get { self[HideMainTabBarKey.self] }
        set { self[HideMainTabBarKey.self] = newValue }
    }
}
