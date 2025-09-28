import SwiftUI

struct StripeConfigurationView: View {
    @Binding var stripeAccountId: String
    @Binding var isConfiguring: Bool
    @State private var accountIdInput: String = ""
    @State private var showInstructions = false
    @Environment(\.dismiss) private var dismiss
    
    let onSave: (String) -> Void
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                // Header
                VStack(spacing: 10) {
                    Image(systemName: "creditcard.circle.fill")
                        .font(.system(size: 60))
                        .foregroundColor(.blue)
                    
                    Text("Configurar Conta Stripe")
                        .font(.title2)
                        .fontWeight(.bold)
                    
                    Text("Configure sua conta Stripe para receber pagamentos")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top)
                
                // Instructions Button
                Button(action: {
                    showInstructions = true
                }) {
                    HStack {
                        Image(systemName: "info.circle")
                        Text("Como obter meu Account ID?")
                    }
                    .foregroundColor(.blue)
                }
                
                // Account ID Input
                VStack(alignment: .leading, spacing: 8) {
                    Text("Stripe Account ID")
                        .font(.headline)
                    
                    TextField("acct_xxxxxxxxxxxxxxxxxx", text: $accountIdInput)
                        .textFieldStyle(RoundedBorderTextFieldStyle())
                        .autocapitalization(.none)
                        .autocorrectionDisabled()
                    
                    Text("Insira o Account ID da sua conta Stripe Connect")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal)
                
                Spacer()
                
                // Save Button
                Button(action: {
                    if !accountIdInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        onSave(accountIdInput.trimmingCharacters(in: .whitespacesAndNewlines))
                    }
                }) {
                    HStack {
                        if isConfiguring {
                            ProgressView()
                                .scaleEffect(0.8)
                                .foregroundColor(.white)
                        }
                        Text(isConfiguring ? "Salvando..." : "Salvar Configuração")
                    }
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(accountIdInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Color.gray : Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(10)
                }
                .disabled(accountIdInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isConfiguring)
                .padding(.horizontal)
                .padding(.bottom)
            }
            .navigationTitle("Stripe")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancelar") {
                        dismiss()
                    }
                }
            }
        }
        .onAppear {
            accountIdInput = stripeAccountId
        }
        .sheet(isPresented: $showInstructions) {
            StripeInstructionsView()
        }
    }
}

struct StripeInstructionsView: View {
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text("Como obter seu Stripe Account ID")
                        .font(.title2)
                        .fontWeight(.bold)
                        .padding(.bottom)
                    
                    VStack(alignment: .leading, spacing: 15) {
                        InstructionStep(
                            number: "1",
                            title: "Acesse o Stripe Dashboard",
                            description: "Faça login em sua conta Stripe em stripe.com/dashboard"
                        )
                        
                        InstructionStep(
                            number: "2",
                            title: "Vá para Configurações",
                            description: "No menu lateral, clique em 'Settings' (Configurações)"
                        )
                        
                        InstructionStep(
                            number: "3",
                            title: "Encontre o Account ID",
                            description: "Na seção 'Account details', você encontrará seu Account ID começando com 'acct_'"
                        )
                        
                        InstructionStep(
                            number: "4",
                            title: "Copie o ID",
                            description: "Copie o Account ID completo e cole no campo acima"
                        )
                    }
                    
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Importante:")
                            .font(.headline)
                            .foregroundColor(.orange)
                        
                        Text("• O Account ID sempre começa com 'acct_'")
                        Text("• Certifique-se de que sua conta Stripe está ativa")
                        Text("• Você precisa ter uma conta Stripe Connect configurada")
                    }
                    .padding()
                    .background(Color.orange.opacity(0.1))
                    .cornerRadius(10)
                }
                .padding()
            }
            .navigationTitle("Instruções")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Fechar") {
                        dismiss()
                    }
                }
            }
        }
    }
}

struct InstructionStep: View {
    let number: String
    let title: String
    let description: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 15) {
            Text(number)
                .font(.headline)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .frame(width: 30, height: 30)
                .background(Color.blue)
                .clipShape(Circle())
            
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.headline)
                
                Text(description)
                    .font(.body)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
    }
}

#Preview {
    StripeConfigurationView(
        stripeAccountId: .constant(""),
        isConfiguring: .constant(false),
        onSave: { _ in }
    )
}