import Foundation
import SwiftUI
import Firebase
import SafariServices
#if canImport(StripePaymentSheet)
import StripePaymentSheet
#endif

@MainActor
class PaymentManager: ObservableObject {
    static let shared = PaymentManager()
    @Published var isProcessingPayment = false
    @Published var paymentError: String?

    private init() {}

    // MARK: - Main Payment Method
    func processPayment(doctorId: String, doctorName: String, appointmentId: String? = nil, amount: Int = 5000, onSuccess: @escaping (_ paymentIntentId: String) -> Void, onFailure: @escaping (_ error: String) -> Void) async {
        
        isProcessingPayment = true
        paymentError = nil
        
        do {
            // Generate appointment ID if not provided
            let finalAppointmentId = appointmentId ?? UUID().uuidString
            
            // Fetch doctor's Stripe account ID from Firestore
            let doctorStripeAccountId = try await fetchDoctorStripeAccountId(doctorId: doctorId)
            
            // Create secure payment intent through API
            let response = try await StripeService.shared.createPaymentIntent(
                doctorId: doctorId,
                appointmentId: finalAppointmentId,
                amount: amount,
                providerAccountId: doctorStripeAccountId
            )
            
            let clientSecret = response.clientSecret
            let paymentIntentId = response.paymentIntentId

#if canImport(StripePaymentSheet)
            // Use Stripe Payment Sheet for native experience
            await presentPaymentSheet(
                clientSecret: clientSecret,
                paymentIntentId: paymentIntentId,
                doctorName: doctorName,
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
                let errorMessage = "Erro de conexão: \(error.localizedDescription)"
                paymentError = errorMessage
                onFailure(errorMessage)
                isProcessingPayment = false
            }
        }
    }

#if canImport(StripePaymentSheet)
    // MARK: - Native Payment Sheet
    private func presentPaymentSheet(clientSecret: String, paymentIntentId: String, doctorName: String, onSuccess: @escaping (_ paymentIntentId: String) -> Void, onFailure: @escaping (_ error: String) -> Void) async {
        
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
        let db = Firestore.firestore()
        let doctorRef = db.collection("doutores").document(doctorId)
        
        do {
            let document = try await doctorRef.getDocument()
            
            guard document.exists else {
                throw PaymentError.doctorNotFound
            }
            
            guard let data = document.data() else {
                throw PaymentError.doctorNotFound
            }
            
            // Check if doctor has a manually configured Stripe account
            if let stripeAccountId = data["stripeAccountId"] as? String, 
               !stripeAccountId.isEmpty,
               let stripeConfigured = data["stripeConfigured"] as? Bool,
               stripeConfigured {
                return stripeAccountId
            }
            
            // If no Stripe account configured, throw error
            print("Doctor doesn't have Stripe account configured. Manual configuration required.")
            throw PaymentError.stripeAccountNotConfigured
            
        } catch {
            print("Error fetching/creating doctor Stripe account ID: \(error)")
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

