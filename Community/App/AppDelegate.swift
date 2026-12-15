//
//  AppDelegate.swift
//  Helpdecks
//

import UIKit
import FirebaseCore
import GoogleSignIn
import HelpDeskFonts

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        FirebaseApp.configure()
        HelpDeskFonts.registerFonts()
        configureTabBarAppearance()
        configureNavigationBarAppearance()
        configureScrollTouchDelivery()
        return true
    }

    func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
        GIDSignIn.sharedInstance.handle(url)
    }

    /// Transparent bar + **New York** serif titles (matches `brandedNavigationTitle`).
    private func configureNavigationBarAppearance() {
        let inline = HelpDeskFonts.uiSerif(size: 19, weight: .semibold)
        let large = HelpDeskFonts.uiSerif(size: 34, weight: .bold)

        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.backgroundColor = .clear
        appearance.backgroundEffect = nil
        appearance.shadowColor = .clear
        appearance.shadowImage = UIImage()
        appearance.titleTextAttributes = [.font: inline, .foregroundColor: UIColor.label]
        appearance.largeTitleTextAttributes = [.font: large, .foregroundColor: UIColor.label]

        let nav = UINavigationBar.appearance()
        nav.standardAppearance = appearance
        nav.compactAppearance = appearance
        nav.scrollEdgeAppearance = appearance
        nav.compactScrollEdgeAppearance = appearance
        nav.isTranslucent = true
    }

    /// iPad pointer / mouse clicks inside scroll views otherwise delay and miss SwiftUI buttons.
    private func configureScrollTouchDelivery() {
        UIScrollView.appearance().delaysContentTouches = false
        UITableView.appearance().delaysContentTouches = false
        UICollectionView.appearance().delaysContentTouches = false
    }

    private func configureTabBarAppearance() {
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = .white
        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }
}
