import Foundation
import FirebaseAuth
import FirebaseCore
import FirebaseFirestore

class FirebaseAuthService: ObservableObject {
    @Published var user: FirebaseAuth.User?
    @Published var isAuthenticated = false
    private let db = Firestore.firestore()
    
    init() {
        // Listen for auth state changes
        Auth.auth().addStateDidChangeListener { [weak self] _, user in
            DispatchQueue.main.async {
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
            DispatchQueue.main.async {
                self.user = result.user
                self.isAuthenticated = true
            }
            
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
            
            let userData: [String: Any] = [
                "id": userModel.id,
                "email": userModel.email,
                "userType": userModel.userType.rawValue,
                "name": userModel.name,
                "createdAt": userModel.createdAt.timeIntervalSince1970
            ]
            
            print("User data to be saved: \(userData)")
            
            try await db.collection(collection).document(result.user.uid).setData(userData)
            print("User data successfully saved to Firestore collection: \(collection)")
            
        } catch {
            print("Error during sign up: \(error.localizedDescription)")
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
            DispatchQueue.main.async {
                self.user = result.user
                self.isAuthenticated = true
            }
            
            // Get user data from Firestore
            if let userData = try await getUserData() {
                print("User data retrieved from Firestore: \(userData)")
                print("User type: \(userData.userType.rawValue)")
            } else {
                print("No user data found in Firestore")
                // If no user data is found, sign out the user
                try await Auth.auth().signOut()
                DispatchQueue.main.async {
                    self.user = nil
                    self.isAuthenticated = false
                }
                throw NSError(domain: "FirebaseAuthService", code: -1, userInfo: [NSLocalizedDescriptionKey: "No user data found in Firestore"])
            }
            
        } catch {
            print("Error during sign in: \(error.localizedDescription)")
            throw error
        }
    }
    
    func signOut() throws {
        do {
            try Auth.auth().signOut()
            DispatchQueue.main.async {
                self.user = nil
                self.isAuthenticated = false
            }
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
} 
