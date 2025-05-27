//
//  PsyConnectIOSApp.swift
//  PsyConnectIOS
//
//  Created by Natan Silva on 27/05/2025.
//

import SwiftUI

@main
struct PsyConnectIOSApp: App {
    @StateObject private var authViewModel = AuthViewModel()
    
    var body: some Scene {
        WindowGroup {
            if authViewModel.isAuthenticated {
                // TODO: Add main app view here
                Text("Main App View")
                    .onAppear {
                        // TODO: Check token validity
                    }
            } else {
                AuthView()
                    .environmentObject(authViewModel)
            }
        }
    }
}
