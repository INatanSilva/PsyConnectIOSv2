import Foundation
@preconcurrency import FirebaseAuth
import FirebaseCore
@preconcurrency import FirebaseFirestore
import UIKit

@MainActor
class FirebaseAuthService: ObservableObject {
    @Published var user: FirebaseAuth.User?
    @Published var isAuthenticated = false
    private let db = Firestore.firestore()
    private var authListenerHandle: AuthStateDidChangeListenerHandle?
    
    init() {
        // Listen for auth state changes
        authListenerHandle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            Task { @MainActor in
                self?.user = user
                self?.isAuthenticated = user != nil
            }
        }
        
        // Add observer for app termination
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appWillTerminate),
            name: UIApplication.willTerminateNotification,
            object: nil
        )
    }
    
    deinit {
        if let handle = authListenerHandle {
            Auth.auth().removeStateDidChangeListener(handle)
        }
        NotificationCenter.default.removeObserver(self)
    }
    
    @objc private func appWillTerminate() {
        try? Auth.auth().signOut()
    }
    
    func signUp(email: String, password: String, name: String, userType: UserType) async throws {
        do {
            print("Starting sign up process for email: \(email)")
            print("User type selected: \(userType.rawValue)")
            
            // Create user in Firebase Auth
            let result = try await Auth.auth().createUser(withEmail: email, password: password)
            print("User created in Firebase Auth with ID: \(result.user.uid)")
            
            // Set the user immediately after creation
            self.user = result.user
            self.isAuthenticated = true
            
            let userModel = UserModel(
                id: result.user.uid,
                email: email,
                userType: userType,
                name: name,
                createdAt: Date()
            )
            
            // Save user data to the appropriate collection in Firestore
            let collection = userType == .doctor ? "doutores" : "pacientes"
            print("Saving user data to Firestore collection: \(collection)")
            
            // First, save basic user data to Firestore (this should always succeed)
            let basicUserData: [String: Any] = [
                "id": userModel.id,
                "email": userModel.email,
                "userType": userModel.userType.rawValue,
                "name": userModel.name,
                "createdAt": userModel.createdAt.timeIntervalSince1970,
                "stripeConfigured": false,
                "onboardingCompleted": false
            ]
            
            print("Basic user data to be saved: \(basicUserData)")
            
            do {
                print("Attempting to save basic user data to Firestore...")
                try await db.collection(collection).document(result.user.uid).setData(basicUserData)
                print("✅ Basic user data successfully saved to Firestore collection: \(collection)")
                print("✅ Document ID: \(result.user.uid)")
            } catch let firestoreError {
                print("❌ FIRESTORE SAVE ERROR: \(firestoreError)")
                print("❌ Error details: \(firestoreError.localizedDescription)")
                if let nsError = firestoreError as NSError? {
                    print("❌ Error code: \(nsError.code)")
                    print("❌ Error domain: \(nsError.domain)")
                    print("❌ Error userInfo: \(nsError.userInfo)")
                }
                throw firestoreError
            }
            
            // If it's a doctor, try to create Stripe account (this is optional and can fail)
            if userType == .doctor {
                print("Creating Stripe account for doctor: \(name)")
                do {
                    let stripeAccountId = try await StripeService.shared.createDoctorStripeAccount(
                        doctorId: result.user.uid,
                        email: email,
                        name: name
                    )
                    print("Stripe account created successfully with ID: \(stripeAccountId)")
                    
                    // Update user data with Stripe information
                    let stripeUpdateData: [String: Any] = [
                        "stripeAccountId": stripeAccountId,
                        "stripeConfigured": true,
                        "onboardingCompleted": true
                    ]
                    
                    try await db.collection(collection).document(result.user.uid).updateData(stripeUpdateData)
                    print("✅ Stripe account information updated in Firestore")
                    
                } catch {
                    print("⚠️ Warning: Failed to create Stripe account during registration: \(error.localizedDescription)")
                    print("⚠️ User registration completed successfully, but Stripe account creation failed")
                    print("⚠️ Doctor can configure Stripe account later from profile settings")
                    // Don't fail the registration if Stripe account creation fails
                    // The account can be created later when needed
                }
            }
            
        } catch {
            print("❌ GENERAL SIGNUP ERROR: \(error)")
            print("❌ Error type: \(type(of: error))")
            print("❌ Error details: \(error.localizedDescription)")
            throw error
        }
    }
    
    func signIn(email: String, password: String) async throws {
        do {
            print("Starting sign in process for email: \(email)")
            
            // Sign in with Firebase Auth
            let result = try await Auth.auth().signIn(withEmail: email, password: password)
            print("User signed in with Firebase Auth: \(result.user.uid)")
            
            // Set the user immediately after sign in
            self.user = result.user
            self.isAuthenticated = true
            
            // Get user data from Firestore
            if let userData = try await getUserData() {
                print("User data retrieved from Firestore: \(userData)")
                print("User type: \(userData.userType.rawValue)")
            } else {
                print("No user data found in Firestore")
                
                // Try to create user data automatically based on email pattern
                let userEmail = result.user.email ?? ""
                let isDoctor = userEmail.contains("doutor") || userEmail.contains("doctor") || userEmail.contains("dr.")
                let userType: UserType = isDoctor ? .doctor : .patient
                
                // Extract name from email (before @)
                let emailComponents = userEmail.components(separatedBy: "@")
                let defaultName = emailComponents.first?.replacingOccurrences(of: ".", with: " ").capitalized ?? "User"
                
                print("Attempting to create user data automatically - Type: \(userType.rawValue), Name: \(defaultName)")
                
                do {
                    try await createUserDataForExistingUser(userType: userType, name: defaultName)
                    print("User data created successfully")
                    
                    // Try to get user data again
                    if let userData = try await getUserData() {
                        print("User data retrieved after creation: \(userData)")
                        print("User type: \(userData.userType.rawValue)")
                    } else {
                        throw NSError(domain: "FirebaseAuthService", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to retrieve user data after creation"])
                    }
                } catch {
                    print("Failed to create user data automatically: \(error.localizedDescription)")
                    // If automatic creation fails, sign out the user
                    try Auth.auth().signOut()
                    self.user = nil
                    self.isAuthenticated = false
                    throw NSError(domain: "FirebaseAuthService", code: -1, userInfo: [NSLocalizedDescriptionKey: "No user data found in Firestore. Please contact support or register again."])
                }
            }
            
        } catch {
            print("Error during sign in: \(error.localizedDescription)")
            throw error
        }
    }
    
    func signOut() throws {
        do {
            try Auth.auth().signOut()
            self.user = nil
            self.isAuthenticated = false
        } catch {
            print("Error signing out: \(error.localizedDescription)")
            throw error
        }
    }
    
    func getUserData() async throws -> UserModel? {
        guard let currentUser = Auth.auth().currentUser else {
            print("No current user available")
            return nil
        }
        
        let userId = currentUser.uid
        print("Fetching user data for ID: \(userId)")
        
        // Try to find user in doutores collection first
        let doctorDoc = try await db.collection("doutores").document(userId).getDocument()
        if doctorDoc.exists {
            print("User found in doutores collection")
            guard let data = doctorDoc.data() else {
                print("No data found in doutores document")
                return nil
            }
            return UserModel(
                id: data["id"] as? String ?? "",
                email: data["email"] as? String ?? "",
                userType: .doctor,
                name: data["name"] as? String ?? "",
                createdAt: Date(timeIntervalSince1970: data["createdAt"] as? TimeInterval ?? 0),
                profileImageURL: data["profileImageURL"] as? String
            )
        }
        
        // If not found in doutores, try pacientes collection
        let patientDoc = try await db.collection("pacientes").document(userId).getDocument()
        if patientDoc.exists {
            print("User found in pacientes collection")
            guard let data = patientDoc.data() else {
                print("No data found in pacientes document")
                return nil
            }
            return UserModel(
                id: data["id"] as? String ?? "",
                email: data["email"] as? String ?? "",
                userType: .patient,
                name: data["name"] as? String ?? "",
                createdAt: Date(timeIntervalSince1970: data["createdAt"] as? TimeInterval ?? 0),
                profileImageURL: data["profileImageURL"] as? String
            )
        }
        
        print("User not found in any collection")
        return nil
    }
    
    // Função para criar dados de usuário no Firestore para usuários existentes no Firebase Auth
    func createUserDataForExistingUser(userType: UserType, name: String) async throws {
        guard let currentUser = Auth.auth().currentUser else {
            throw NSError(domain: "FirebaseAuthService", code: -1, userInfo: [NSLocalizedDescriptionKey: "No current user available"])
        }
        
        let userId = currentUser.uid
        let email = currentUser.email ?? ""
        
        print("Creating Firestore data for existing user: \(email)")
        
        let userModel = UserModel(
            id: userId,
            email: email,
            userType: userType,
            name: name,
            createdAt: Date()
        )
        
        // Save user data to the appropriate collection in Firestore
        let collection = userType == .doctor ? "doutores" : "pacientes"
        print("Saving user data to Firestore collection: \(collection)")
        
        var userData: [String: Any] = [
            "id": userModel.id,
            "email": userModel.email,
            "userType": userModel.userType.rawValue,
            "name": userModel.name,
            "createdAt": userModel.createdAt.timeIntervalSince1970
        ]
        
        // If it's a doctor, set default Stripe configuration
        if userType == .doctor {
            userData["stripeConfigured"] = false
            userData["onboardingCompleted"] = false
        }
        
        try await db.collection(collection).document(userId).setData(userData)
        print("User data successfully created in Firestore collection: \(collection)")
    }
}
