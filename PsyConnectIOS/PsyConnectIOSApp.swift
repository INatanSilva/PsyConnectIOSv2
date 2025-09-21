//
//  PsyConnectIOSApp.swift
//  PsyConnectIOS
//
//  Created by Natan Silva on 27/05/2025.
//

import SwiftUI
import FirebaseCore
import FirebaseFirestore
import StripeCore

@main
struct PsyConnectIOSApp: App {
    @StateObject private var authService = FirebaseAuthService()
    
    init() {
        do {
            FirebaseApp.configure()
        } catch {
            print("Error configuring Firebase: \(error.localizedDescription)")
        }
        // Configure Stripe publishable key (TEST key)
        StripeAPI.defaultPublishableKey = "pk_test_51S9cJz58ZI03H7vZwXqgoccxTBq2GE8Ee4TFfBLKpHmvvs5iI5THgquOPrI7erDbZAi94m7mLhnxe2jlMEuEqihZ00iwK2mwxq"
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
