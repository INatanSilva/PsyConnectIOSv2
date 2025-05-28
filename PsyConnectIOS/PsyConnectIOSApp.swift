//
//  PsyConnectIOSApp.swift
//  PsyConnectIOS
//
//  Created by Natan Silva on 27/05/2025.
//

import SwiftUI
import FirebaseCore
import FirebaseDatabase

@main
struct PsyConnectIOSApp: App {
    @StateObject private var authService = FirebaseAuthService()
    
    init() {
        FirebaseApp.configure()
    }
    
    var body: some Scene {
        WindowGroup {
            if authService.isAuthenticated {
                MainView()
            } else {
                LoginView()
            }
        }
    }
}
