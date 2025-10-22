import SwiftUI
import FirebaseFirestore
import PhotosUI
import FirebaseStorage

struct DoctorProfileView: View {
    let user: UserModel
    
    @EnvironmentObject private var authService: FirebaseAuthService
    @State private var showError = false
    @State private var errorMessage = ""
    @State private var isOnline = true
    @State private var selectedItem: PhotosPickerItem?
    @State private var profileImage: UIImage?
    @State private var isLoading = false
    @State private var currentUser: UserModel
    @State private var showOnboarding = false
    @State private var onboardingURL: URL?
    @State private var priceText: String = ""
    @State private var stripeConfigured = false
    @State private var isConfiguringStripe = false
    @State private var showStripeConfig = false
    @State private var stripeAccountId = ""
    @State private var accountBalance: BalanceResponse?
    @State private var isLoadingBalance = false
    @State private var showStripeOnboarding = false
    @State private var hasShownOnboardingThisSession = false
    @State private var showAvailabilityManagement = false
    
    private let storageService = StorageService()
    private let db = Firestore.firestore()
    private let imageCache = ImageCacheManager.shared
    
    init(user: UserModel) {
        self.user = user
        _currentUser = State(initialValue: user)
    }
    
    var body: some View {
        List {
            Section(header: Text("Informações Profissionais")) {
                HStack {
                    PhotosPicker(selection: $selectedItem, matching: .images) {
                        if let profileImage = profileImage {
                            Image(uiImage: profileImage)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 60, height: 60)
                                .clipShape(Circle())
                        } else {
                            Image(systemName: "person.circle.fill")
                                .resizable()
                                .frame(width: 60, height: 60)
                                .foregroundColor(.blue)
                        }
                    }
                    
                    VStack(alignment: .leading) {
                        Text(currentUser.name)
                            .font(.headline)
                        Text(currentUser.email)
                            .font(.subheadline)
                            .foregroundColor(.gray)
                    }
                }
                .padding(.vertical, 8)
                
                Toggle("Disponível para Consultas", isOn: $isOnline)
                    .onChange(of: isOnline) { _, newValue in
                        updateOnlineStatus(newValue)
                    }
            }
            
            Section(header: Text("Configurações")) {
                Button(action: {
                    showStripeConfig = true
                }) {
                    HStack {
                        Label("Configurar Recebimentos", systemImage: "creditcard")
                        Spacer()
                        if isConfiguringStripe {
                            ProgressView()
                                .scaleEffect(0.8)
                        } else if stripeConfigured {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                        }
                    }
                }
                .disabled(isConfiguringStripe)
                Button(action: {
                    // Action for editing profile
                }) {
                    Label("Editar Perfil", systemImage: "pencil")
                }
                
                Button(action: {
                    // Action for notifications
                }) {
                    Label("Notificações", systemImage: "bell")
                }
                
                Button(action: {
                    // Action for privacy
                }) {
                    Label("Privacidade", systemImage: "lock")
                }
                
                Button(action: {
                    showAvailabilityManagement = true
                }) {
                    Label("Horários de Atendimento", systemImage: "clock")
                }
            }
            
            Section(header: Text("Financeiro")) {
                HStack {
                    Text("Preço da consulta (EUR)")
                    Spacer()
                    TextField("0,00", text: $priceText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 100)
                }
                
                Button(action: {
                    Task {
                        await savePrice()
                    }
                }) {
                    Label("Salvar Preço", systemImage: "tray.and.arrow.down")
                }

                if stripeConfigured {
                    HStack {
                        Text("Status dos Pagamentos")
                        Spacer()
                        Text("Configurado")
                            .foregroundColor(.green)
                            .font(.caption)
                    }
                } else {
                    HStack {
                        Text("Status dos Pagamentos")
                        Spacer()
                        Text("Não configurado")
                            .foregroundColor(.orange)
                            .font(.caption)
                    }
                }

                // Promotion purchase/activation (MVP)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Destaque no Dashboard")
                        .font(.headline)
                    Text("Ative uma promoção para aparecer em destaque no dashboard dos pacientes.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    HStack {
                        Button(action: {
                            Task {
                                do {
                                    // MVP: ativa por 7 dias. Integração com Stripe pode ser adicionada depois.
                                    try await PromotionService.shared.activatePromotion(doctorId: currentUser.id, days: 7)
                                } catch {
                                    await MainActor.run {
                                        errorMessage = "Erro ao ativar destaque: \(error.localizedDescription)"
                                        showError = true
                                    }
                                }
                            }
                        }) {
                            Label("Ativar por 7 dias", systemImage: "star.fill")
                        }
                        Spacer()
                        Button(role: .destructive, action: {
                            Task {
                                do {
                                    try await PromotionService.shared.deactivatePromotion(doctorId: currentUser.id)
                                } catch {
                                    await MainActor.run {
                                        errorMessage = "Erro ao desativar destaque: \(error.localizedDescription)"
                                        showError = true
                                    }
                                }
                            }
                        }) {
                            Text("Desativar")
                        }
                    }
                }
            }
            
            // Seção de Saldo da Conta
            if stripeConfigured {
                Section(header: Text("Saldo da Conta")) {
                    HStack {
                        Label("Saldo Disponível", systemImage: "banknote")
                        Spacer()
                        if isLoadingBalance {
                            ProgressView()
                                .scaleEffect(0.8)
                        } else if let balance = accountBalance {
                            VStack(alignment: .trailing) {
                                if let availableBalance = balance.available.first {
                                    Text(formatCurrency(amount: availableBalance.amount, currency: availableBalance.currency))
                                        .font(.headline)
                                        .foregroundColor(.green)
                                } else {
                                    Text("€0,00")
                                        .font(.headline)
                                        .foregroundColor(.green)
                                }
                            }
                        } else {
                            Text("--")
                                .foregroundColor(.gray)
                        }
                    }
                    
                    if let balance = accountBalance, !balance.pending.isEmpty {
                        HStack {
                            Label("Saldo Pendente", systemImage: "clock")
                            Spacer()
                            VStack(alignment: .trailing) {
                                if let pendingBalance = balance.pending.first {
                                    Text(formatCurrency(amount: pendingBalance.amount, currency: pendingBalance.currency))
                                        .font(.subheadline)
                                        .foregroundColor(.orange)
                                } else {
                                    Text("€0,00")
                                        .font(.subheadline)
                                        .foregroundColor(.orange)
                                }
                            }
                        }
                    }
                    
                    Button(action: {
                        Task {
                            await loadAccountBalance()
                        }
                    }) {
                        Label("Atualizar Saldo", systemImage: "arrow.clockwise")
                    }
                    .disabled(isLoadingBalance)
                }
            }
            
            Section {
                Button(action: {
                    do {
                        try authService.signOut()
                    } catch {
                        errorMessage = error.localizedDescription
                        showError = true
                    }
                }) {
                    Label("Sair", systemImage: "arrow.right.square")
                        .foregroundColor(.red)
                }
            }
        }
        .navigationTitle("Perfil")
        .alert("Erro", isPresented: $showError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
        .overlay(
            // Stripe Onboarding Cards Overlay
            Group {
                if showStripeOnboarding {
                    StripeOnboardingCardsView(isPresented: $showStripeOnboarding) {
                        // Quando o usuário completar o onboarding, abrir a configuração do Stripe
                        showStripeConfig = true
                    }
                    .zIndex(1000) // Garantir que apareça em cima de tudo
                }
            }
        )
        .sheet(isPresented: $showOnboarding) {
            if let url = onboardingURL {
                SafariWebView(url: url)
            }
        }
        .sheet(isPresented: $showStripeConfig) {
            StripeConfigurationView(
                stripeAccountId: $stripeAccountId,
                isConfiguring: $isConfiguringStripe,
                onSave: { accountId in
                    Task {
                        await saveStripeConfiguration(accountId: accountId)
                    }
                }
            )
        }
        .sheet(isPresented: $showAvailabilityManagement) {
            DoctorAvailabilityManagementView(doctorId: currentUser.id)
        }
        .onChange(of: selectedItem) { _, newItem in
            Task {
                if let data = try? await newItem?.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    // Mostra a imagem local instantaneamente
                    await MainActor.run {
                        profileImage = image
                    }
                    await uploadProfileImage(image)
                }
            }
        }
        .onAppear {
            // Check cache first
            if let urlString = currentUser.profileImageURL,
               let cachedImage = imageCache.getImage(for: urlString) {
                profileImage = cachedImage
            } else {
                // If not in cache, load it
                Task {
            await loadProfileImage()
                }
            }
            Task {
                await loadPrice()
            }
            Task {
                await checkStripeStatus()
                // Carregar saldo após verificar status do Stripe
                if stripeConfigured {
                    await loadAccountBalance()
                }
            }
        }
    }
    
    private func startStripeOnboarding() async {
        await MainActor.run {
            isConfiguringStripe = true
        }
        
        do {
            let response = try await StripeService.shared.createDoctorOnboardingLink(
                doctorId: currentUser.id
            )
            
            await MainActor.run {
                onboardingURL = URL(string: response.url)
                showOnboarding = onboardingURL != nil
                isConfiguringStripe = false
            }
        } catch {
            await MainActor.run {
                errorMessage = "Erro ao iniciar onboarding: \(error.localizedDescription)"
                showError = true
                isConfiguringStripe = false
            }
        }
    }

    private func loadProfileImage() async {
        guard let urlString = currentUser.profileImageURL else {
            print("URL da imagem não encontrada")
            return
        }
        
        // Check cache first
        if let cachedImage = imageCache.getImage(for: urlString) {
            print("Usando imagem em cache")
            await MainActor.run { profileImage = cachedImage }
            return
        }
        
        // Get reference to Firebase Storage
        let storage = Storage.storage()
        let ref = storage.reference().child("profile_images/\(currentUser.id).jpg")
        do {
            print("Iniciando download direto do Firebase Storage")
            let data = try await ref.data(maxSize: 5 * 1024 * 1024)
            if let image = UIImage(data: data) {
                // Cache the successful image
                imageCache.setImage(image, for: urlString)
                
                await MainActor.run {
                    profileImage = image
                    print("Imagem carregada com sucesso do Firebase Storage!")
                }
            }
        } catch {
            print("Erro ao carregar do Firebase Storage: \(error)")
            print("Tentando gerar avatar padrão...")
            
            // Generate default avatar
            if let defaultImageUrl = URL(string: "https://ui-avatars.com/api/?name=\(currentUser.name.replacingOccurrences(of: " ", with: "+"))&size=200&background=random") {
                do {
                    let (data, _) = try await URLSession.shared.data(from: defaultImageUrl)
                    if let defaultImage = UIImage(data: data) {
                        // Cache the default avatar too
                        imageCache.setImage(defaultImage, for: urlString)
                        
                        await MainActor.run {
                            profileImage = defaultImage
                            print("Avatar padrão gerado com sucesso!")
                        }
                    }
                } catch {
                    print("Erro ao gerar avatar padrão: \(error)")
                }
            }
        }
    }
    
    private func checkStripeStatus() async {
        do {
            let document = try await db.collection("doutores").document(currentUser.id).getDocument()
            if let data = document.data() {
                await MainActor.run {
                    stripeConfigured = data["stripeConfigured"] as? Bool ?? false
                    stripeAccountId = data["stripeAccountId"] as? String ?? ""
                    
                    // Mostrar onboarding se Stripe não estiver configurado e ainda não foi mostrado nesta sessão
                    if !stripeConfigured && !hasShownOnboardingThisSession {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                            showStripeOnboarding = true
                            hasShownOnboardingThisSession = true
                        }
                    }
                }
            }
        } catch {
            print("Erro ao verificar status do Stripe: \(error)")
        }
    }
    
    private func saveStripeConfiguration(accountId: String) async {
        await MainActor.run {
            isConfiguringStripe = true
        }
        
        do {
            try await db.collection("doutores").document(currentUser.id).updateData([
                "stripeAccountId": accountId,
                "stripeConfigured": true,
                "onboardingCompleted": true
            ])
            
            await MainActor.run {
                stripeAccountId = accountId
                stripeConfigured = true
                isConfiguringStripe = false
                showStripeConfig = false
            }
            
            // Carregar saldo após configurar o Stripe
            await loadAccountBalance()
        } catch {
            await MainActor.run {
                errorMessage = "Erro ao salvar configuração: \(error.localizedDescription)"
                showError = true
                isConfiguringStripe = false
            }
        }
    }

    private func updateOnlineStatus(_ isOnline: Bool) {
        Task {
            do {
                try await db.collection("doutores")
                    .document(currentUser.id)
                    .updateData(["isOnline": isOnline])
            } catch {
                errorMessage = "Erro ao atualizar status: \(error.localizedDescription)"
                showError = true
            }
        }
    }
    
    private func loadPrice() async {
        do {
            let doc = try await db.collection("doutores").document(currentUser.id).getDocument()
            if let data = doc.data() {
                if let cents = data["priceEurCents"] as? Int {
                    await MainActor.run {
                        priceText = formatEurosFromCents(cents)
                    }
                } else if let centsDouble = data["priceEurCents"] as? Double {
                    await MainActor.run {
                        priceText = formatEurosFromCents(Int(centsDouble))
                    }
                }
            }
        } catch {
            print("Erro ao carregar preço: \(error)")
        }
    }

    private func savePrice() async {
        do {
            let cents = try parseCents(from: priceText)
            try await db.collection("doutores")
                .document(currentUser.id)
                .setData(["priceEurCents": cents], merge: true)
        } catch {
            await MainActor.run {
                errorMessage = "Erro ao salvar preço: \(error.localizedDescription)"
                showError = true
            }
        }
    }

    private func parseCents(from text: String) throws -> Int {
        // Accept comma or dot as decimal separator
        let sanitized = text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = Double(sanitized) else {
            throw NSError(domain: "", code: -1, userInfo: [NSLocalizedDescriptionKey: "Valor inválido"])
        }
        return Int((value * 100.0).rounded())
    }

    private func formatEurosFromCents(_ cents: Int) -> String {
        let euros = Double(cents) / 100.0
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "EUR"
        formatter.locale = Locale(identifier: "pt_PT")
        return formatter.string(from: NSNumber(value: euros)) ?? String(format: "€%.2f", euros)
    }
    private func uploadProfileImage(_ image: UIImage) async {
        isLoading = true
        do {
            let imageURL = try await storageService.uploadProfileImage(image, userId: currentUser.id)
            
            // Cache the new image immediately
            imageCache.setImage(image, for: imageURL)
            
            try await db.collection("doutores")
                .document(currentUser.id)
                .updateData(["profileImageURL": imageURL])
            
            // Buscar o usuário atualizado do Firestore
            let doc = try await db.collection("doutores").document(currentUser.id).getDocument()
            if let data = doc.data() {
                await MainActor.run {
                    currentUser = UserModel(
                        id: data["id"] as? String ?? "",
                        email: data["email"] as? String ?? "",
                        userType: .doctor,
                        name: data["name"] as? String ?? "",
                        createdAt: Date(timeIntervalSince1970: data["createdAt"] as? TimeInterval ?? 0),
                        profileImageURL: data["profileImageURL"] as? String
                    )
                }
            }
        } catch {
            errorMessage = "Erro ao fazer upload da imagem: \(error.localizedDescription)"
            showError = true
        }
        isLoading = false
    }
    
    private func loadAccountBalance() async {
        guard stripeConfigured, !stripeAccountId.isEmpty else { return }
        
        await MainActor.run {
            isLoadingBalance = true
        }
        
        do {
            let balance = try await StripeService.shared.getAccountBalance(providerAccountId: stripeAccountId)
            await MainActor.run {
                accountBalance = balance
                isLoadingBalance = false
            }
        } catch {
            await MainActor.run {
                errorMessage = "Erro ao carregar saldo: \(error.localizedDescription)"
                showError = true
                isLoadingBalance = false
            }
        }
    }
    
    private func formatCurrency(amount: Int, currency: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = currency.uppercased()
        
        // Converter de centavos para valor decimal
        let decimalAmount = Double(amount) / 100.0
        
        return formatter.string(from: NSNumber(value: decimalAmount)) ?? "€0,00"
    }
}

#Preview {
    DoctorProfileView(user: UserModel(id: "123", email: "preview@example.com", userType: .doctor, name: "Dr. Preview", createdAt: Date()))
}