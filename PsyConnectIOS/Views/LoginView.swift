import SwiftUI

struct LoginView: View {
    @StateObject private var authService = FirebaseAuthService()
    @State private var email = ""
    @State private var password = ""
    @State private var isShowingSignUp = false
    @State private var errorMessage = ""
    @State private var showError = false
    @State private var isLoading = false
    
    var body: some View {
        NavigationView {
            GeometryReader { geometry in
                ZStack {
                    // Background gradient
                    LinearGradient(
                        gradient: Gradient(colors: [
                            ColorTheme.primary.opacity(0.1),
                            ColorTheme.secondary,
                            Color.white
                        ]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .ignoresSafeArea()
                    
                    ScrollView {
                        VStack(spacing: 0) {
                            // Header section with logo
                            VStack(spacing: 16) {
                                Spacer()
                                    .frame(height: geometry.size.height * 0.1)
                                
                                // Logo placeholder (you can replace with actual logo)
                                Circle()
                                    .fill(
                                        LinearGradient(
                                            gradient: Gradient(colors: [ColorTheme.primary, ColorTheme.accent]),
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                    .frame(width: 80, height: 80)
                                    .overlay(
                                        Text("P")
                                            .font(.system(size: 36, weight: .bold, design: .rounded))
                                            .foregroundColor(.white)
                                    )
                                    .shadow(color: ColorTheme.primary.opacity(0.3), radius: 10, x: 0, y: 5)
                                
                                Text("PsyConnect")
                                    .font(.system(size: 32, weight: .bold, design: .rounded))
                                    .foregroundColor(ColorTheme.textPrimary)
                                
                                Text("Conectando mentes, transformando vidas")
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundColor(ColorTheme.textSecondary)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal)
                            }
                            .padding(.bottom, 40)
                            
                            // Login form
                            VStack(spacing: 20) {
                                // Email field
                                CustomTextField(
                                    placeholder: "Email",
                                    text: $email,
                                    keyboardType: .emailAddress,
                                    isSecure: false
                                )
                                
                                // Password field
                                CustomTextField(
                                    placeholder: "Senha",
                                    text: $password,
                                    keyboardType: .default,
                                    isSecure: true
                                )
                                
                                // Login button
                                Button(action: {
                                    loginAction()
                                }) {
                                    HStack {
                                        if isLoading {
                                            ProgressView()
                                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                                .scaleEffect(0.8)
                                        } else {
                                            Text("Entrar")
                                                .font(.system(size: 18, weight: .semibold))
                                        }
                                    }
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 56)
                                    .background(
                                        LinearGradient(
                                            gradient: Gradient(colors: [ColorTheme.primary, ColorTheme.accent]),
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .cornerRadius(16)
                                    .shadow(color: ColorTheme.primary.opacity(0.3), radius: 8, x: 0, y: 4)
                                }
                                .disabled(isLoading || email.isEmpty || password.isEmpty)
                                .opacity(email.isEmpty || password.isEmpty ? 0.6 : 1.0)
                                .animation(.easeInOut(duration: 0.2), value: email.isEmpty || password.isEmpty)
                                
                                // Divider
                                HStack {
                                    Rectangle()
                                        .fill(ColorTheme.textSecondary.opacity(0.3))
                                        .frame(height: 1)
                                    
                                    Text("ou")
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundColor(ColorTheme.textSecondary)
                                        .padding(.horizontal, 16)
                                    
                                    Rectangle()
                                        .fill(ColorTheme.textSecondary.opacity(0.3))
                                        .frame(height: 1)
                                }
                                .padding(.vertical, 8)
                                
                                // Sign up button
                                Button(action: {
                                    isShowingSignUp = true
                                }) {
                                    Text("Criar nova conta")
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundColor(ColorTheme.primary)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 56)
                                        .background(Color.white)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 16)
                                                .stroke(ColorTheme.primary, lineWidth: 2)
                                        )
                                        .cornerRadius(16)
                                }
                            }
                            .padding(.horizontal, 32)
                            .padding(.bottom, 40)
                        }
                    }
                }
            }
            .alert("Erro", isPresented: $showError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(errorMessage)
            }
            .sheet(isPresented: $isShowingSignUp) {
                SignUpView()
            }
        }
        .navigationBarHidden(true)
    }
    
    private func loginAction() {
        isLoading = true
        Task {
            do {
                try await authService.signIn(email: email, password: password)
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
            isLoading = false
        }
    }
}

// Custom TextField Component


struct SignUpView: View {
    @Environment(\.dismiss) var dismiss
    @StateObject private var authService = FirebaseAuthService()
    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var name = ""
    @State private var userType: UserType = .patient
    @State private var errorMessage = ""
    @State private var showError = false
    @State private var isLoading = false
    
    var body: some View {
        NavigationView {
            ZStack {
                // Background gradient
                LinearGradient(
                    gradient: Gradient(colors: [
                        ColorTheme.primary.opacity(0.1),
                        ColorTheme.secondary,
                        Color.white
                    ]),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 0) {
                        // Header
                        VStack(spacing: 16) {
                            Spacer()
                                .frame(height: 20)
                            
                            Text("Criar Conta")
                                .font(.system(size: 28, weight: .bold, design: .rounded))
                                .foregroundColor(ColorTheme.textPrimary)
                            
                            Text("Junte-se à nossa comunidade")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundColor(ColorTheme.textSecondary)
                        }
                        .padding(.bottom, 32)
                        
                        // Form
                        VStack(spacing: 20) {
                            CustomTextField(
                                placeholder: "Nome Completo",
                                text: $name,
                                keyboardType: .default,
                                isSecure: false
                            )
                            
                            CustomTextField(
                                placeholder: "Email",
                                text: $email,
                                keyboardType: .emailAddress,
                                isSecure: false
                            )
                            
                            CustomTextField(
                                placeholder: "Senha",
                                text: $password,
                                keyboardType: .default,
                                isSecure: true
                            )
                            
                            CustomTextField(
                                placeholder: "Confirmar Senha",
                                text: $confirmPassword,
                                keyboardType: .default,
                                isSecure: true
                            )
                            
                            // User type picker
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Tipo de Usuário")
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundColor(ColorTheme.textPrimary)
                                
                                Picker("Tipo de Usuário", selection: $userType) {
                                    Text("Paciente").tag(UserType.patient)
                                    Text("Psicólogo").tag(UserType.doctor)
                                }
                                .pickerStyle(SegmentedPickerStyle())
                                .background(Color.white)
                                .cornerRadius(12)
                                .shadow(color: ColorTheme.primary.opacity(0.1), radius: 4, x: 0, y: 2)
                            }
                            
                            // Create account button
                            Button(action: {
                                signUpAction()
                            }) {
                                HStack {
                                    if isLoading {
                                        ProgressView()
                                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                            .scaleEffect(0.8)
                                    } else {
                                        Text("Criar Conta")
                                            .font(.system(size: 18, weight: .semibold))
                                    }
                                }
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                                .background(
                                    LinearGradient(
                                        gradient: Gradient(colors: [ColorTheme.primary, ColorTheme.accent]),
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .cornerRadius(16)
                                .shadow(color: ColorTheme.primary.opacity(0.3), radius: 8, x: 0, y: 4)
                            }
                            .disabled(isLoading || !isFormValid)
                            .opacity(isFormValid ? 1.0 : 0.6)
                            .animation(.easeInOut(duration: 0.2), value: isFormValid)
                        }
                        .padding(.horizontal, 32)
                        .padding(.bottom, 40)
                    }
                }
            }
            .alert("Erro", isPresented: $showError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(errorMessage)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancelar") {
                        dismiss()
                    }
                    .foregroundColor(ColorTheme.primary)
                    .font(.system(size: 16, weight: .medium))
                }
            }
        }
    }
    
    private var isFormValid: Bool {
        !name.isEmpty && !email.isEmpty && !password.isEmpty && !confirmPassword.isEmpty
    }
    
    private func signUpAction() {
        if password != confirmPassword {
            errorMessage = "As senhas não coincidem"
            showError = true
            return
        }
        
        if name.isEmpty {
            errorMessage = "Por favor, insira seu nome"
            showError = true
            return
        }
        
        isLoading = true
        Task {
            do {
                try await authService.signUp(
                    email: email,
                    password: password,
                    name: name,
                    userType: userType
                )
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
                showError = true
            }
            isLoading = false
        }
    }
}