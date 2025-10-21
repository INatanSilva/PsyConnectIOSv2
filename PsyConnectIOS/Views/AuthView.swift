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
            ZStack {
                // Modern gradient background
                LinearGradient(
                    gradient: Gradient(colors: [
                        ColorTheme.background,
                        ColorTheme.background.opacity(0.8),
                        ColorTheme.primary.opacity(0.1)
                    ]),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()
                
                VStack {
                    Spacer()
                    
                    // Logo section with animation
                    VStack(spacing: 16) {
                        Image("logo_psyconnect")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 340, height: 130)
                            .shadow(color: ColorTheme.primary.opacity(0.2), radius: 10, x: 0, y: 5)
                        
                        Text("Conectando mentes. Transformando vidas.")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(ColorTheme.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.bottom, 40)
                    
                    // Form section
                    VStack(spacing: 24) {
                        if !isLogin {
                            CustomTextField(placeholder: "Nome", text: $name, icon: "person.fill")
                                .focused($focusedField, equals: .name)
                                .transition(.asymmetric(
                                    insertion: .move(edge: .top).combined(with: .opacity),
                                    removal: .move(edge: .top).combined(with: .opacity)
                                ))
                            
                            // Modern role picker
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Tipo de Usuário")
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                    .foregroundColor(ColorTheme.textPrimary)
                                
                                Picker("Tipo de Usuário", selection: $selectedRole) {
                                    Text("Paciente").tag(User.UserRole.patient)
                                    Text("Psicólogo").tag(User.UserRole.psychologist)
                                }
                                .pickerStyle(SegmentedPickerStyle())
                            }
                            .transition(.asymmetric(
                                insertion: .move(edge: .top).combined(with: .opacity),
                                removal: .move(edge: .top).combined(with: .opacity)
                            ))
                        }
                        
                        CustomTextField(placeholder: "Email", text: $email, icon: "envelope.fill")
                            .focused($focusedField, equals: .email)
                            .textInputAutocapitalization(.never)
                            .keyboardType(.emailAddress)
                        
                        CustomSecureField(placeholder: "Senha", text: $password, icon: "lock.fill")
                            .focused($focusedField, equals: .password)
                    }
                    .padding(.horizontal, 32)
                    .animation(.spring(response: 0.6, dampingFraction: 0.8), value: isLogin)
                    
                    // Modern loading button
                    LoadingButton(
                        title: isLogin ? "Entrar" : "Registrar",
                        isLoading: authViewModel.isLoading
                    ) {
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
                    }
                    .padding(.horizontal, 32)
                    .padding(.top, 32)
                
                    // Secondary actions
                    VStack(spacing: 16) {
                        if isLogin {
                            Button("Esqueci minha senha") {
                                showForgotPassword = true
                            }
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(ColorTheme.primary)
                            .padding(.vertical, 8)
                            .padding(.horizontal, 16)
                            .background(
                                RoundedRectangle(cornerRadius: 20)
                                    .fill(ColorTheme.primary.opacity(0.1))
                            )
                        }
                        
                        Button(action: {
                            withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                                isLogin.toggle()
                            }
                        }) {
                            Text(isLogin ? "Criar uma conta" : "Já tem uma conta? Entre")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(ColorTheme.primary)
                                .padding(.vertical, 12)
                                .padding(.horizontal, 24)
                                .background(
                                    RoundedRectangle(cornerRadius: 25)
                                        .stroke(ColorTheme.primary, lineWidth: 2)
                                        .background(
                                            RoundedRectangle(cornerRadius: 25)
                                                .fill(Color.white.opacity(0.1))
                                        )
                                )
                        }
                    }
                    .padding(.top, 24)
                    
                    Spacer()
                }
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
