import SwiftUI

struct CompleteProfileView: View {
    @StateObject private var authService = FirebaseAuthService()
    @State private var name = ""
    @State private var selectedUserType: UserType = .patient
    @State private var isLoading = false
    @State private var errorMessage = ""
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Text("Complete Your Profile")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                    .padding(.top)
                
                Text("We need some additional information to complete your account setup.")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                
                VStack(alignment: .leading, spacing: 15) {
                    // Name field
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Full Name")
                            .font(.headline)
                        TextField("Enter your full name", text: $name)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                            .autocapitalization(.words)
                    }
                    
                    // User type selection
                    VStack(alignment: .leading, spacing: 10) {
                        Text("I am a:")
                            .font(.headline)
                        
                        HStack(spacing: 20) {
                            Button(action: {
                                selectedUserType = .patient
                            }) {
                                HStack {
                                    Image(systemName: selectedUserType == .patient ? "checkmark.circle.fill" : "circle")
                                        .foregroundColor(selectedUserType == .patient ? .blue : .gray)
                                    Text("Patient")
                                        .foregroundColor(.primary)
                                }
                            }
                            
                            Button(action: {
                                selectedUserType = .doctor
                            }) {
                                HStack {
                                    Image(systemName: selectedUserType == .doctor ? "checkmark.circle.fill" : "circle")
                                        .foregroundColor(selectedUserType == .doctor ? .blue : .gray)
                                    Text("Doctor")
                                        .foregroundColor(.primary)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal)
                
                if !errorMessage.isEmpty {
                    Text(errorMessage)
                        .foregroundColor(.red)
                        .font(.caption)
                        .padding(.horizontal)
                }
                
                Button(action: completeProfile) {
                    if isLoading {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                    } else {
                        Text("Complete Profile")
                            .fontWeight(.semibold)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(name.isEmpty ? Color.gray : Color.blue)
                .foregroundColor(.white)
                .cornerRadius(10)
                .disabled(name.isEmpty || isLoading)
                .padding(.horizontal)
                
                Spacer()
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
    
    private func completeProfile() {
        guard !name.isEmpty else {
            errorMessage = "Please enter your full name"
            return
        }
        
        isLoading = true
        errorMessage = ""
        
        Task {
            do {
                try await authService.createUserDataForExistingUser(userType: selectedUserType, name: name)
                
                await MainActor.run {
                    isLoading = false
                    dismiss()
                }
            } catch {
                await MainActor.run {
                    isLoading = false
                    errorMessage = "Failed to complete profile: \(error.localizedDescription)"
                }
            }
        }
    }
}

#Preview {
    CompleteProfileView()
}