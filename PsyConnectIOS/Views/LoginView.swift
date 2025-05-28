import SwiftUI

struct LoginView: View {
    @StateObject private var authService = FirebaseAuthService()
    @State private var email = ""
    @State private var password = ""
    @State private var isShowingSignUp = false
    @State private var errorMessage = ""
    @State private var showError = false
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Text("PsyConnect")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                TextField("Email", text: $email)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                    .autocapitalization(.none)
                    .keyboardType(.emailAddress)
                
                SecureField("Senha", text: $password)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                
                Button(action: {
                    Task {
                        do {
                            try await authService.signIn(email: email, password: password)
                        } catch {
                            errorMessage = error.localizedDescription
                            showError = true
                        }
                    }
                }) {
                    Text("Entrar")
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue)
                        .cornerRadius(10)
                }
                
                Button(action: {
                    isShowingSignUp = true
                }) {
                    Text("Criar nova conta")
                        .foregroundColor(.blue)
                }
            }
            .padding()
            .alert("Erro", isPresented: $showError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(errorMessage)
            }
            .sheet(isPresented: $isShowingSignUp) {
                SignUpView()
            }
        }
    }
}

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
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    Text("Criar Conta")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                    
                    TextField("Nome Completo", text: $name)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .autocapitalization(.words)
                    
                    TextField("Email", text: $email)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .autocapitalization(.none)
                        .keyboardType(.emailAddress)
                    
                    SecureField("Senha", text: $password)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                    
                    SecureField("Confirmar Senha", text: $confirmPassword)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                    
                    Picker("Tipo de Usuário", selection: $userType) {
                        Text("Paciente").tag(UserType.patient)
                        Text("Psicólogo").tag(UserType.doctor)
                    }
                    .pickerStyle(SegmentedPickerStyle())
                    
                    Button(action: {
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
                        }
                    }) {
                        Text("Criar Conta")
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.blue)
                            .cornerRadius(10)
                    }
                }
                .padding()
            }
            .alert("Erro", isPresented: $showError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(errorMessage)
            }
            .navigationBarItems(leading: Button("Cancelar") {
                dismiss()
            })
        }
    }
} 