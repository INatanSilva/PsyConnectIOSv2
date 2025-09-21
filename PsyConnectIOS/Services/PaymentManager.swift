import Foundation
import SwiftUI
#if canImport(StripePaymentSheet)
import StripePaymentSheet
import Firebase
#endif

@MainActor
class PaymentManager: ObservableObject {
    static let shared = PaymentManager()

    private init() {}

    func presentPaymentSheet(doctorId: String, doctorName: String, onPaid: @escaping (_ paymentIntentId: String, _ amountCents: Int) -> Void) async {
        do {
            let db = Firestore.firestore()
            let doctorDoc = try await db.collection("doutores").document(doctorId).getDocument()
            guard let data = doctorDoc.data(),
                  let providerAccountId = data["stripeAccountId"] as? String,
                  let priceCents = (data["priceEurCents"] as? Int) ?? (data["priceEurCents"] as? Double).map({ Int($0) })
            else { return }

            // Platform fee (12%)
            let platformFee = Int(Double(priceCents) * 0.12)

#if canImport(StripePaymentSheet)
            // Create PaymentIntent
            let response = try await StripeService.shared.createPaymentIntent(
                appointmentId: UUID().uuidString,
                providerAccountId: providerAccountId,
                amountInCents: priceCents,
                platformFeeInCents: platformFee,
                currency: "eur"
            )

            // Configure PaymentSheet
            var configuration = PaymentSheet.Configuration()
            configuration.merchantDisplayName = "PsyConnect"

            // Publishable key should be set in App start (via StripeAPI.defaultPublishableKey)

            let paymentSheet = PaymentSheet(paymentIntentClientSecret: response.clientSecret, configuration: configuration)

            // Present
            paymentSheet.present(from: UIApplication.shared.topMostController()!) { result in
                switch result {
                case .completed:
                    onPaid(response.paymentIntentId, priceCents)
                case .canceled, .failed(_):
                    break
                }
            }
#else
            // Fallback: create Checkout Session URL and open Safari
            let successUrl = "https://example.com/success"
            let cancelUrl = "https://example.com/cancel"
            let url = try await StripeService.shared.createCheckoutSession(
                amountInCents: priceCents,
                currency: "eur",
                providerAccountId: providerAccountId,
                platformFeeInCents: platformFee,
                successUrl: successUrl,
                cancelUrl: cancelUrl,
                appointmentId: nil
            )
            await MainActor.run {
                if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                   let window = scene.windows.first,
                   let root = window.rootViewController {
                    let safari = SFSafariViewController(url: url)
                    root.present(safari, animated: true)
                }
            }
#endif
        } catch {
            print("Payment error: \(error)")
        }
    }
}

extension UIApplication {
    func topMostController(base: UIViewController? = nil) -> UIViewController? {
        let base = base ?? (connectedScenes.first as? UIWindowScene)?.windows.first?.rootViewController
        if let nav = base as? UINavigationController { return topMostController(base: nav.visibleViewController) }
        if let tab = base as? UITabBarController { return topMostController(base: tab.selectedViewController) }
        if let presented = base?.presentedViewController { return topMostController(base: presented) }
        return base
    }
}

