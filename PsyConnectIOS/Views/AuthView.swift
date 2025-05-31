import SwiftUI

struct AuthView: View {
    @EnvironmentObject private var authViewModel: AuthViewModel
    @State private var email = ""
    @State private var password = ""
    @State private var name = ""
    @State private var isLogin = true
    @State private var selectedRole: User.UserRole = .patient
    @State private var showForgotPassword = false
    @FocusState private var focusedField: Field?
    
    enum Field {
        case name, email, password
    }
    
    var body: some View {
        NavigationView {
            VStack {
                Spacer()
                VStack(spacing: 8) {
                    Image("logo_psyconnect")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 340, height: 130)
                        .padding(.bottom, 8)
                }
                VStack(spacing: 20) {
                    if !isLogin {
                        CustomTextField(text: $name, placeholder: "Nome", icon: "person.fill")
                            .focused($focusedField, equals: .name)
                        Picker("Tipo de Usuário", selection: $selectedRole) {
                            Text("Paciente").tag(User.UserRole.patient)
                            Text("Psicólogo").tag(User.UserRole.psychologist)
                        }
                        .pickerStyle(SegmentedPickerStyle())
                        .padding(.horizontal)
                    }
                    CustomTextField(text: $email, placeholder: "Email", icon: "envelope.fill")
                        .focused($focusedField, equals: .email)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                    
                    CustomSecureField(text: $password, placeholder: "Senha", icon: "lock.fill")
                        .focused($focusedField, equals: .password)
                }
                .padding(.horizontal, 32)
                .padding(.top, 8)
                
                Button(action: {
                    Task {
                        if isLogin {
                            await authViewModel.login(email: email, password: password)
                        } else {
                            await authViewModel.register(
                                email: email,
                                password: password,
                                name: name,
                                role: selectedRole
                            )
                        }
                    }
                }) {
                    if authViewModel.isLoading {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(ColorTheme.primary)
                            .cornerRadius(8)
                    } else {
                        Text(isLogin ? "Entrar" : "Registrar")
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(ColorTheme.primary)
                            .cornerRadius(8)
                    }
                }
                .disabled(authViewModel.isLoading)
                .padding(.horizontal, 32)
                .padding(.top, 16)
                
                if isLogin {
                    Button("Esqueci minha senha") {
                        showForgotPassword = true
                    }
                    .font(.footnote)
                    .foregroundColor(ColorTheme.primary)
                    .padding(.top, 8)
                }
                
                Button(action: {
                    isLogin.toggle()
                }) {
                    Text(isLogin ? "Criar uma conta" : "Já tem uma conta? Entre")
                        .font(.footnote)
                        .foregroundColor(ColorTheme.primary)
                        .padding(.top, 4)
                }
                
                Spacer()
                Text("Conectando mentes. Transformando vidas.")
                    .font(.footnote)
                    .foregroundColor(ColorTheme.textSecondary)
                    .padding(.bottom, 16)
            }
            .background(ColorTheme.background)
            .alert("Atenção", isPresented: .constant(authViewModel.errorMessage != nil)) {
                Button("OK") {
                    authViewModel.errorMessage = nil
                }
            } message: {
                if let errorMessage = authViewModel.errorMessage {
                    Text(errorMessage)
                }
            }
            .sheet(isPresented: $showForgotPassword) {
                VStack {
                    Text("Recuperação de senha não implementada ainda.")
                        .padding()
                    Button("Fechar") {
                        showForgotPassword = false
                    }
                }
            }
        }
    }
}

struct CustomTextField: View {
    @Binding var text: String
    let placeholder: String
    let icon: String
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(ColorTheme.textSecondary)
                .frame(width: 20)
            
            TextField(placeholder, text: $text)
                .textFieldStyle(PlainTextFieldStyle())
                .foregroundColor(ColorTheme.textPrimary)
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(ColorTheme.secondary)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(ColorTheme.textSecondary.opacity(0.2), lineWidth: 1)
        )
    }
}

struct CustomSecureField: View {
    @Binding var text: String
    let placeholder: String
    let icon: String
    
    var body: some View {
        HStack {
            Image(systemName: icon)
                .foregroundColor(ColorTheme.textSecondary)
                .frame(width: 20)
            
            SecureField(placeholder, text: $text)
                .textFieldStyle(PlainTextFieldStyle())
                .foregroundColor(ColorTheme.textPrimary)
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(ColorTheme.secondary)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(ColorTheme.textSecondary.opacity(0.2), lineWidth: 1)
        )
    }
}
