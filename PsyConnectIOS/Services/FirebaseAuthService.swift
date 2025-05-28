import Foundation
import FirebaseAuth
import FirebaseCore
import FirebaseDatabase

class FirebaseAuthService: ObservableObject {
    @Published var user: FirebaseAuth.User?
    @Published var isAuthenticated = false
    private let database = Database.database().reference()
    
    init() {
        // Force logout on init
        do {
            try Auth.auth().signOut()
            self.user = nil
            self.isAuthenticated = false
        } catch {
            print("Error signing out: \(error.localizedDescription)")
        }
        
        // Listen for auth state changes
        Auth.auth().addStateDidChangeListener { [weak self] _, user in
            DispatchQueue.main.async {
                self?.user = user
                self?.isAuthenticated = user != nil
            }
        }
    }
    
    func signUp(email: String, password: String, name: String, userType: UserType) async throws {
        do {
            let result = try await Auth.auth().createUser(withEmail: email, password: password)
            
            let userModel = UserModel(
                id: result.user.uid,
                email: email,
                userType: userType,
                name: name,
                createdAt: Date()
            )
            
            // Save user data to Realtime Database
            try await database.child("users").child(result.user.uid).setValue(userModel.dictionary)
            
            DispatchQueue.main.async {
                self.user = result.user
                self.isAuthenticated = true
            }
        } catch {
            throw error
        }
    }
    
    func signIn(email: String, password: String) async throws {
        do {
            let result = try await Auth.auth().signIn(withEmail: email, password: password)
            DispatchQueue.main.async {
                self.user = result.user
                self.isAuthenticated = true
            }
        } catch {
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
            throw error
        }
    }
    
    func getUserData() async throws -> UserModel? {
        guard let userId = user?.uid else { return nil }
        
        let snapshot = try await database.child("users").child(userId).getData()
        guard let value = snapshot.value as? [String: Any] else { return nil }
        
        return UserModel(
            id: value["id"] as? String ?? "",
            email: value["email"] as? String ?? "",
            userType: UserType(rawValue: value["userType"] as? String ?? "") ?? .patient,
            name: value["name"] as? String ?? "",
            createdAt: Date(timeIntervalSince1970: value["createdAt"] as? TimeInterval ?? 0)
        )
    }
} 
