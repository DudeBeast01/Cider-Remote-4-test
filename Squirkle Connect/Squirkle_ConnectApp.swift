//
//  Squirkle_ConnectApp.swift
//  Squirkle Connect
//
//  Created by Elijah Klaumann on 8/26/24.
//

import SwiftUI

@main
struct Squirkle_ConnectApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate: AppDelegate

    static var delegate: AppDelegate = .shared

    var body: some Scene {
        WindowGroup {
			ZStack {
				if UserDefaults.standard.value(forKey: "onboarded") != nil ? UserDefaults.standard.bool(forKey: "onboarded") : false {
					ContentView()
				} else {
					OnboardingView() 
				}
			}
			.onAppear {
				Self.delegate = self.delegate
				RemoteShortcuts.updateAppShortcutParameters()
			}
        }
    }
}
