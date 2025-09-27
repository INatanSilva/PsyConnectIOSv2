import SwiftUI

struct StripeOnboardingCardsView: View {
    @Binding var isPresented: Bool
    let onComplete: () -> Void
    
    @State private var currentPage = 0
    @State private var dragOffset: CGFloat = 0
    @State private var cardScale: CGFloat = 1.0
    @State private var backgroundOpacity: Double = 0.0
    @State private var floatingAnimation: Bool = false
    
    private let totalPages = 4
    
    var body: some View {
        ZStack {
            // Fundo minimalista
            Color(.systemBackground)
                .ignoresSafeArea(.all)
            
            VStack(spacing: 20) {
                // Header com botão de fechar
                HStack {
                    Spacer()
                    Button(action: dismissCards) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .foregroundColor(.white)
                            .background(Color.black.opacity(0.3))
                            .clipShape(Circle())
                    }
                    .padding(.trailing, 20)
                    .padding(.top, 10)
                }
                
                // Cards container
                ZStack {
                    ForEach(0..<totalPages, id: \.self) { index in
                        createCard(for: index)
                            .scaleEffect(currentPage == index ? 1.0 : 0.95)
                            .opacity(currentPage == index ? 1.0 : 0.0)
                            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: currentPage)
                    }
                }
                .frame(height: 450)
                .gesture(
                    DragGesture()
                        .onEnded { value in
                            let threshold: CGFloat = 50
                            if value.translation.width > threshold && currentPage > 0 {
                                withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                                    currentPage -= 1
                                }
                            } else if value.translation.width < -threshold && currentPage < totalPages - 1 {
                                withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                                    currentPage += 1
                                }
                            }
                        }
                )
                
                // Indicador de páginas personalizado
                HStack(spacing: 12) {
                    ForEach(0..<totalPages, id: \.self) { index in
                        Circle()
                            .fill(currentPage == index ? Color.primary : Color.primary.opacity(0.3))
                            .frame(width: currentPage == index ? 12 : 8, height: currentPage == index ? 12 : 8)
                            .scaleEffect(currentPage == index ? 1.2 : 1.0)
                            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: currentPage)
                    }
                }
                .padding(.bottom, 20)
                
                // Action button
                Button(action: {
                    if currentPage < totalPages - 1 {
                        withAnimation(.spring(response: 0.6, dampingFraction: 0.8)) {
                            currentPage += 1
                        }
                    } else {
                        onComplete()
                        dismissCards()
                    }
                }) {
                    HStack {
                        Text(currentPage < totalPages - 1 ? "Próximo" : "Configurar Stripe")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        if currentPage < totalPages - 1 {
                            Image(systemName: "arrow.right")
                                .font(.headline)
                        } else {
                            Image(systemName: "arrow.right")
                                .font(.headline)
                        }
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 30)
                    .padding(.vertical, 16)
                    .background(
                            RoundedRectangle(cornerRadius: 25)
                                .fill(.black)
                                .shadow(color: .black.opacity(0.3), radius: 12, x: 0, y: 6)
                        )
                }
                .scaleEffect(floatingAnimation ? 1.05 : 1.0)
                .offset(y: floatingAnimation ? -3 : 3)
                .animation(
                    Animation.easeInOut(duration: 2.0)
                        .repeatForever(autoreverses: true),
                    value: floatingAnimation
                )
                .padding(.horizontal, 30)
                .padding(.bottom, 50)
                .scaleEffect(cardScale)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.5)) {
                backgroundOpacity = 0.7
                cardScale = 1.0
            }
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                floatingAnimation = true
            }
        }
    }
    
    @ViewBuilder
    private func createCard(for index: Int) -> some View {
        let cardData = getCardData(for: index)
        
        VStack(spacing: 25) {
            // Ícone
            Image(systemName: cardData.icon)
                .font(.system(size: 60, weight: .ultraLight))
                .foregroundColor(.primary)
                .opacity(0.8)
            
            VStack(spacing: 15) {
                // Título
                Text(cardData.title)
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.center)
                
                // Descrição
                Text(cardData.description)
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(nil)
                    .padding(.horizontal, 20)
            }
            
            // Steps or additional info
            if !cardData.steps.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(cardData.steps.enumerated()), id: \.offset) { stepIndex, step in
                        HStack(alignment: .top, spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill(.quaternary)
                                    .frame(width: 24, height: 24)
                                
                                Text("\(stepIndex + 1)")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.primary)
                            }
                            
                            Text(step)
                                .font(.system(size: 16, weight: .medium))
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.leading)
                            
                            Spacer()
                        }
                    }
                }
                .padding(.horizontal, 30)
                .padding(.top, 10)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
        .padding(.horizontal, 20)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(.primary.opacity(0.2), lineWidth: 2)
                )
        )
        .shadow(color: .black.opacity(0.08), radius: 15, x: 0, y: 8)
        .padding(.horizontal, 20)
        .scaleEffect(currentPage == index ? 1.0 : 0.95)
        .animation(.spring(response: 0.6, dampingFraction: 0.8), value: currentPage)
    }
    
    private func getCardData(for index: Int) -> CardData {
        switch index {
        case 0:
            return CardData(
                title: "Bem-vindo ao Stripe! 💳",
                description: "Configure sua conta Stripe para receber pagamentos das consultas de forma segura e profissional.",
                icon: "creditcard.circle",
                gradientColors: [Color.gray, Color.gray],
                backgroundColors: [Color.gray, Color.gray],
                steps: []
            )
        case 1:
            return CardData(
                title: "Criar Conta Stripe",
                description: "Primeiro, você precisa criar uma conta no Stripe Connect para médicos.",
                icon: "person.badge.plus",
                gradientColors: [Color.gray, Color.gray],
                backgroundColors: [Color.gray, Color.gray],
                steps: [
                    "Acesse stripe.com/connect",
                    "Clique em 'Criar conta'",
                    "Escolha 'Prestador de serviços'",
                    "Preencha seus dados médicos"
                ]
            )
        case 2:
            return CardData(
                title: "Obter Account ID",
                description: "Após criar a conta, você precisará do seu Account ID único do Stripe.",
                icon: "key.horizontal",
                gradientColors: [Color.gray, Color.gray],
                backgroundColors: [Color.gray, Color.gray],
                steps: [
                    "Faça login no Stripe Dashboard",
                    "Vá em 'Configurações' → 'Conta'",
                    "Copie o 'Account ID'",
                    "Ele começa com 'acct_'"
                ]
            )
        case 3:
            return CardData(
                title: "Configurar na PsyConnect",
                description: "Agora cole seu Account ID aqui na PsyConnect para começar a receber pagamentos!",
                icon: "checkmark.seal",
                gradientColors: [Color.gray, Color.gray],
                backgroundColors: [Color.gray, Color.gray],
                steps: [
                    "Cole seu Account ID",
                    "Clique em 'Salvar'",
                    "Teste com um pagamento",
                    "Comece a receber! 🎉"
                ]
            )
        default:
            return CardData(
                title: "Erro",
                description: "Card não encontrado",
                icon: "exclamationmark.triangle",
                gradientColors: [Color.red],
                backgroundColors: [Color.red],
                steps: []
            )
        }
    }
    
    private func dismissCards() {
        withAnimation(.easeInOut(duration: 0.3)) {
            backgroundOpacity = 0.0
            cardScale = 0.8
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            isPresented = false
        }
    }
}

struct CardData {
    let title: String
    let description: String
    let icon: String
    let gradientColors: [Color]
    let backgroundColors: [Color]
    let steps: [String]
}

#Preview {
    StripeOnboardingCardsView(isPresented: .constant(true)) {
        print("Onboarding completed!")
    }
}