import Foundation
import SwiftUI
import Firebase
import FirebaseAuth
import SafariServices
#if canImport(StripePaymentSheet)
import StripePaymentSheet
#endif

@MainActor
class PaymentManager: ObservableObject {
    static let shared = PaymentManager()
    @Published var isProcessingPayment = false
    @Published var paymentError: String?

    init() {}

    // MARK: - Main Payment Method
    func processPayment(for doctor: Doctor, scheduledStartTime: Date, scheduledEndTime: Date) async -> Bool {
        return await withCheckedContinuation { continuation in
            Task {
                let appointmentId = UUID().uuidString
                let amount = doctor.priceEurCents ?? 5000
                
                await processPayment(
                    doctorId: doctor.id,
                    doctorName: doctor.name,
                    appointmentId: appointmentId,
                    amount: amount,
                    scheduledStartTime: scheduledStartTime,
                    scheduledEndTime: scheduledEndTime,
                    onSuccess: { _ in
                        continuation.resume(returning: true)
                    },
                    onFailure: { _ in
                        continuation.resume(returning: false)
                    }
                )
            }
        }
    }
    
    func processPayment(doctorId: String, doctorName: String, appointmentId: String? = nil, amount: Int = 5000, scheduledStartTime: Date? = nil, scheduledEndTime: Date? = nil, onSuccess: @escaping (_ paymentIntentId: String) -> Void, onFailure: @escaping (_ error: String) -> Void) async {
        
        print("💳 PaymentManager: Iniciando processamento de pagamento")
        print("💳 PaymentManager: DoctorId: \(doctorId), Amount: \(amount)")
        
        isProcessingPayment = true
        paymentError = nil
        
        do {
            // Generate appointment ID if not provided
            let finalAppointmentId = appointmentId ?? UUID().uuidString
            print("💳 PaymentManager: AppointmentId gerado: \(finalAppointmentId)")
            
            // Fetch doctor's Stripe account ID from Firestore
            print("💳 PaymentManager: Buscando Stripe Account ID do médico...")
            let doctorStripeAccountId = try await fetchDoctorStripeAccountId(doctorId: doctorId)
            print("💳 PaymentManager: Stripe Account ID obtido: \(doctorStripeAccountId)")
            
            // Create secure payment intent through API
            print("💳 PaymentManager: Criando Payment Intent...")
            let response = try await StripeService.shared.createPaymentIntent(
                doctorId: doctorId,
                appointmentId: finalAppointmentId,
                amount: amount,
                providerAccountId: doctorStripeAccountId
            )
            print("💳 PaymentManager: Payment Intent criado com sucesso")
            
            let clientSecret = response.clientSecret
            let paymentIntentId = response.paymentIntentId

#if canImport(StripePaymentSheet)
            // Use Stripe Payment Sheet for native experience
            await presentPaymentSheet(
                clientSecret: clientSecret,
                paymentIntentId: paymentIntentId,
                doctorId: doctorId,
                doctorName: doctorName,
                appointmentId: finalAppointmentId,
                scheduledStartTime: scheduledStartTime,
                scheduledEndTime: scheduledEndTime,
                onSuccess: onSuccess,
                onFailure: onFailure
            )
#else
            // Fallback to web checkout
            await presentWebCheckout(
                doctorId: doctorId,
                appointmentId: finalAppointmentId,
                paymentIntentId: paymentIntentId,
                amount: amount,
                providerAccountId: providerAccountId,
                onSuccess: onSuccess,
                onFailure: onFailure
            )
#endif
        } catch {
            await MainActor.run {
                print("❌ PaymentManager: Erro no processamento do pagamento: \(error)")
                print("❌ PaymentManager: Tipo do erro: \(type(of: error))")
                
                var errorMessage: String
                
                if let paymentError = error as? PaymentError {
                    switch paymentError {
                    case .doctorNotFound:
                        errorMessage = "Médico não encontrado no sistema. Verifique se o médico está cadastrado."
                    case .stripeAccountNotConfigured:
                        errorMessage = "O médico ainda não configurou sua conta para receber pagamentos. Entre em contato com o suporte."
                    case .missingDoctorInfo:
                        errorMessage = "Informações do médico incompletas. Entre em contato com o suporte."
                    case .firestoreError(let message):
                        errorMessage = "Erro no banco de dados: \(message)"
                    }
                } else if let stripeError = error as? StripeError {
                    switch stripeError {
                    case .networkError:
                        errorMessage = "Erro no processamento do pagamento. Verifique sua conexão com a internet e tente novamente."
                    case .paymentFailed:
                        errorMessage = "Falha no pagamento. Verifique os dados do cartão e tente novamente."
                    case .doctorNotConfigured:
                        errorMessage = "O médico ainda não configurou sua conta para receber pagamentos. Entre em contato com o suporte."
                    case .invalidResponse:
                        errorMessage = "Erro interno do servidor. Tente novamente em alguns instantes."
                    case .serverUnavailable:
                        errorMessage = "Servidor temporariamente indisponível. Aguarde alguns segundos e tente novamente."
                    }
                } else if let urlError = error as? URLError {
                    switch urlError.code {
                    case .networkConnectionLost:
                        errorMessage = "Conexão perdida durante o pagamento. Verifique sua internet e tente novamente."
                    case .notConnectedToInternet:
                        errorMessage = "Sem conexão com a internet. Verifique sua conexão e tente novamente."
                    case .timedOut:
                        errorMessage = "Tempo limite excedido. Verifique sua conexão e tente novamente."
                    default:
                        errorMessage = "Erro de conexão: \(urlError.localizedDescription)"
                    }
                } else {
                    errorMessage = "Erro inesperado: \(error.localizedDescription)"
                }
                
                print("❌ PaymentManager: Mensagem de erro para o usuário: \(errorMessage)")
                paymentError = errorMessage
                onFailure(errorMessage)
                isProcessingPayment = false
            }
        }
    }

#if canImport(StripePaymentSheet)
    // MARK: - Native Payment Sheet
    private func presentPaymentSheet(clientSecret: String, paymentIntentId: String, doctorId: String, doctorName: String, appointmentId: String, scheduledStartTime: Date?, scheduledEndTime: Date?, onSuccess: @escaping (_ paymentIntentId: String) -> Void, onFailure: @escaping (_ error: String) -> Void) async {
        
        var configuration = PaymentSheet.Configuration()
        configuration.merchantDisplayName = "PsyConnect - \(doctorName)"
        configuration.allowsDelayedPaymentMethods = false
        configuration.returnURL = "psyconnect://payment-return"
        
        let paymentSheet = PaymentSheet(
            paymentIntentClientSecret: clientSecret,
            configuration: configuration
        )

        guard let topController = UIApplication.shared.topMostController() else {
            await MainActor.run {
                paymentError = "Erro interno da aplicação"
                onFailure("Erro interno da aplicação")
                isProcessingPayment = false
            }
            return
        }

        paymentSheet.present(from: topController) { [weak self] result in
            Task { @MainActor in
                self?.isProcessingPayment = false
                
                switch result {
                case .completed:
                    // Create appointment with scheduled times if provided
                    if let startTime = scheduledStartTime, let endTime = scheduledEndTime {
                        Task {
                            await self?.createScheduledAppointment(
                                doctorId: doctorId,
                                appointmentId: appointmentId,
                                startTime: startTime,
                                endTime: endTime,
                                paymentIntentId: paymentIntentId
                            )
                        }
                    }
                    onSuccess(paymentIntentId)
                case .canceled:
                    self?.paymentError = "Pagamento cancelado"
                    onFailure("Pagamento cancelado")
                case .failed(let error):
                    let errorMessage = "Falha no pagamento: \(error.localizedDescription)"
                    self?.paymentError = errorMessage
                    onFailure(errorMessage)
                }
            }
        }
    }
#endif

    // MARK: - Web Checkout Fallback
    private func presentWebCheckout(doctorId: String, appointmentId: String, paymentIntentId: String, amount: Int = 5000, providerAccountId: String = "acct_default", onSuccess: @escaping (_ paymentIntentId: String) -> Void, onFailure: @escaping (_ error: String) -> Void) async {
        
        do {
            let checkoutUrl = try await StripeService.shared.createCheckoutSession(
                doctorId: doctorId,
                appointmentId: appointmentId,
                amount: amount,
                providerAccountId: providerAccountId
            )
            
            await MainActor.run {
                if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                   let window = scene.windows.first,
                   let rootController = window.rootViewController {
                    
                    let safari = SFSafariViewController(url: checkoutUrl)
                    safari.delegate = PaymentSafariDelegate(
                        paymentIntentId: paymentIntentId,
                        onSuccess: onSuccess,
                        onFailure: onFailure,
                        paymentManager: self
                    )
                    rootController.present(safari, animated: true)
                }
            }
        } catch {
            await MainActor.run {
                let errorMessage = "Erro ao abrir checkout: \(error.localizedDescription)"
                paymentError = errorMessage
                onFailure(errorMessage)
                isProcessingPayment = false
            }
        }
    }
    
    // MARK: - Firestore Helper
    private func fetchDoctorStripeAccountId(doctorId: String) async throws -> String {
        print("🔍 PaymentManager: Buscando Stripe Account ID para o médico: \(doctorId)")
        let db = Firestore.firestore()
        let doctorRef = db.collection("doutores").document(doctorId)
        
        do {
            let document = try await doctorRef.getDocument()
            print("🔍 PaymentManager: Documento do médico existe: \(document.exists)")
            
            guard document.exists else {
                print("❌ PaymentManager: Médico não encontrado no Firestore")
                throw PaymentError.doctorNotFound
            }
            
            guard let data = document.data() else {
                print("❌ PaymentManager: Dados do médico não encontrados")
                throw PaymentError.doctorNotFound
            }
            
            print("🔍 PaymentManager: Dados do médico: \(data)")
            
            // Check if doctor has a manually configured Stripe account
            let stripeAccountId = data["stripeAccountId"] as? String
            let stripeConfigured = data["stripeConfigured"] as? Bool
            
            print("🔍 PaymentManager: stripeAccountId: \(stripeAccountId ?? "nil")")
            print("🔍 PaymentManager: stripeConfigured: \(stripeConfigured ?? false)")
            
            if let stripeAccountId = stripeAccountId, 
               !stripeAccountId.isEmpty,
               let stripeConfigured = stripeConfigured,
               stripeConfigured {
                print("✅ PaymentManager: Stripe Account ID encontrado: \(stripeAccountId)")
                return stripeAccountId
            }
            
            // If no Stripe account configured, throw error
            print("❌ PaymentManager: Médico não tem conta Stripe configurada. Configuração manual necessária.")
            throw PaymentError.stripeAccountNotConfigured
            
        } catch {
            print("❌ PaymentManager: Erro ao buscar/criar Stripe Account ID do médico: \(error)")
            if error is PaymentError {
                throw error
            }
            throw PaymentError.firestoreError(error.localizedDescription)
        }
    }
    
    // MARK: - Payment Status Check
    func checkPaymentStatus(paymentIntentId: String) async -> Bool {
        do {
            let response = try await StripeService.shared.checkPaymentStatus(paymentIntentId: paymentIntentId)
            return response.ok
        } catch {
            print("Error checking payment status: \(error)")
            return false
        }
    }
    
    // MARK: - Scheduled Appointment Creation
    private func createScheduledAppointment(doctorId: String, appointmentId: String, startTime: Date, endTime: Date, paymentIntentId: String) async {
        do {
            guard let currentUserId = Auth.auth().currentUser?.uid else {
                print("Error: No authenticated user")
                return
            }
            
            // Create appointment in PatientService
            let patientService = PatientService()
            try await patientService.createPaidAppointment(
                doctorId: doctorId,
                appointmentId: appointmentId,
                scheduledStartTime: startTime,
                scheduledEndTime: endTime,
                paymentIntentId: paymentIntentId
            )
            
            // Book the time slot using DoctorAvailabilityService
            let availabilityService = DoctorAvailabilityService()
            try await availabilityService.bookTimeSlot(
                doctorId: doctorId,
                patientId: currentUserId,
                startTime: startTime,
                endTime: endTime,
                appointmentId: appointmentId
            )
            
            print("Scheduled appointment created successfully")
        } catch {
            print("Error creating scheduled appointment: \(error)")
        }
    }
}

// MARK: - Safari Delegate for Web Checkout
class PaymentSafariDelegate: NSObject, SFSafariViewControllerDelegate {
    private let paymentIntentId: String
    private let onSuccess: (_ paymentIntentId: String) -> Void
    private let onFailure: (_ error: String) -> Void
    private weak var paymentManager: PaymentManager?
    
    init(paymentIntentId: String, onSuccess: @escaping (_ paymentIntentId: String) -> Void, onFailure: @escaping (_ error: String) -> Void, paymentManager: PaymentManager) {
        self.paymentIntentId = paymentIntentId
        self.onSuccess = onSuccess
        self.onFailure = onFailure
        self.paymentManager = paymentManager
    }
    
    func safariViewControllerDidFinish(_ controller: SFSafariViewController) {
        Task {
            // Check payment status when Safari closes
            let success = await paymentManager?.checkPaymentStatus(paymentIntentId: paymentIntentId) ?? false
            
            await MainActor.run {
                paymentManager?.isProcessingPayment = false
                
                if success {
                    onSuccess(paymentIntentId)
                } else {
                    onFailure("Pagamento não confirmado")
                }
            }
        }
    }
}

// MARK: - Payment Errors
enum PaymentError: Error, LocalizedError {
    case doctorNotFound
    case stripeAccountNotConfigured
    case missingDoctorInfo
    case firestoreError(String)
    
    var errorDescription: String? {
        switch self {
        case .doctorNotFound:
            return "Médico não encontrado no sistema"
        case .stripeAccountNotConfigured:
            return "Conta Stripe do médico não configurada. O médico precisa completar o processo de onboarding."
        case .missingDoctorInfo:
            return "Informações do médico incompletas (email ou nome não encontrados)"
        case .firestoreError(let message):
            return "Erro no banco de dados: \(message)"
        }
    }
}

extension UIApplication {
    func topMostController(base: UIViewController? = nil) -> UIViewController? {
        let base = base ?? UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first?.windows.first?.rootViewController
        
        if let nav = base as? UINavigationController {
            return topMostController(base: nav.visibleViewController)
        } else if let tab = base as? UITabBarController, let selected = tab.selectedViewController {
            return topMostController(base: selected)
        } else if let presented = base?.presentedViewController {
            return topMostController(base: presented)
        }
        return base
    }
}

