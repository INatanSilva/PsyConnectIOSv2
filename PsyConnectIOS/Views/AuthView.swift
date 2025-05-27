import SwiftUI

struct AuthView: View {
    @EnvironmentObject private var authViewModel: AuthViewModel
    @State private var email = ""
    @State private var password = ""
    @State private var name = ""
    @State private var isLogin = true
    @State private var selectedRole: User.UserRole = .patient
    @State private var showForgotPassword = false
    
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
                VStack(spacing: 16) {
                    if !isLogin {
                        TextField("Nome", text: $name)
                            .textFieldStyle(RoundedBorderTextFieldStyle())
                        Picker("Tipo de Usuário", selection: $selectedRole) {
                            Text("Paciente").tag(User.UserRole.patient)
                            Text("Psicólogo").tag(User.UserRole.psychologist)
                        }
                        .pickerStyle(SegmentedPickerStyle())
                    }
                    TextField("Email", text: $email)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .autocapitalization(.none)
                        .keyboardType(.emailAddress)
                    SecureField("Senha", text: $password)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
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
                            .background(Color.black)
                            .cornerRadius(8)
                    } else {
                        Text(isLogin ? "Entrar" : "Registrar")
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.black)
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
                    .foregroundColor(.blue)
                    .padding(.top, 8)
                }
                
                Button(action: {
                    isLogin.toggle()
                }) {
                    Text(isLogin ? "Criar uma conta PsyConnect" : "Já tem uma conta? Entre")
                        .font(.footnote)
                        .foregroundColor(.blue)
                        .padding(.top, 4)
                }
                
                Spacer()
                Text("Conectando mentes. Transformando vidas.")
                    .font(.footnote)
                    .foregroundColor(.gray)
                    .padding(.bottom, 16)
            }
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
