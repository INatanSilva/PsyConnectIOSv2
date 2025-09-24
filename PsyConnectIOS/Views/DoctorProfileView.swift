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
    @State private var stripeAccountId: String = ""
    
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
                    .onChange(of: isOnline) { newValue in
                        updateOnlineStatus(newValue)
                    }
            }
            
            Section(header: Text("Configurações")) {
                Button(action: {
                    Task { await startStripeOnboarding() }
                }) {
                    Label("Configurar Recebimentos", systemImage: "creditcard")
                }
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
                    // Action for availability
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

                HStack {
                    Text("Stripe Account ID")
                    Spacer()
                    TextField("acct_...", text: $stripeAccountId)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 220)
                }
                Button(action: {
                    Task { await saveStripeAccountId() }
                }) {
                    Label("Salvar Conta Stripe", systemImage: "tray.and.arrow.down.fill")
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
        .sheet(isPresented: $showOnboarding) {
            if let url = onboardingURL {
                SafariWebView(url: url)
            }
        }
        .onChange(of: selectedItem) { newItem in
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
                await loadStripeAccountId()
            }
        }
    }
    
    private func startStripeOnboarding() async {
        do {
            let existingId = stripeAccountId.trimmingCharacters(in: .whitespacesAndNewlines)
            let response = try await StripeService.shared.createOnboardingLink(
                providerId: currentUser.id,
                email: currentUser.email,
                existingAccountId: existingId.isEmpty ? nil : existingId
            )
            // Salva o accountId imediatamente
            try await db.collection("doutores")
                .document(currentUser.id)
                .setData(["stripeAccountId": response.accountId], merge: true)
            await MainActor.run {
                stripeAccountId = response.accountId
            }
            await MainActor.run {
                onboardingURL = URL(string: response.url)
                showOnboarding = onboardingURL != nil
            }
        } catch {
            await MainActor.run {
                errorMessage = "Erro ao iniciar onboarding: \(error.localizedDescription)"
                showError = true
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
    
    private func loadStripeAccountId() async {
        do {
            let doc = try await db.collection("doutores").document(currentUser.id).getDocument()
            if let data = doc.data(), let acct = data["stripeAccountId"] as? String {
                await MainActor.run { stripeAccountId = acct }
            }
        } catch {
            print("Erro ao carregar Stripe Account ID: \(error)")
        }
    }

    private func saveStripeAccountId() async {
        let acct = stripeAccountId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard acct.hasPrefix("acct_") else {
            await MainActor.run {
                errorMessage = "Account ID inválido. Deve começar com 'acct_'"
                showError = true
            }
            return
        }
        do {
            try await db.collection("doutores").document(currentUser.id).setData(["stripeAccountId": acct], merge: true)
        } catch {
            await MainActor.run {
                errorMessage = "Erro ao salvar Account ID: \(error.localizedDescription)"
                showError = true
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
}

#Preview {
    DoctorProfileView(user: UserModel(id: "123", email: "preview@example.com", userType: .doctor, name: "Dr. Preview", createdAt: Date()))
} 