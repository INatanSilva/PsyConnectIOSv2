//
//  PsyConnectIOSApp.swift
//  PsyConnectIOS
//
//  Created by Natan Silva on 27/05/2025.
//

import SwiftUI
import FirebaseCore
import FirebaseFirestore
import FirebaseMessaging

@main
struct PsyConnectIOSApp: App {
    @StateObject private var authService = FirebaseAuthService()
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    
    init() {
        do {
            FirebaseApp.configure()
        } catch {
            print("Error configuring Firebase: \(error.localizedDescription)")
        }
    }
    
    var body: some Scene {
        WindowGroup {
            if authService.isAuthenticated {
                MainView()
                    .onAppear {
                        // Solicitar permissão para notificações ao fazer login
                        UIApplication.shared.registerForRemoteNotifications()
                    }
            } else {
                LoginView()
            }
        }
    }
}
