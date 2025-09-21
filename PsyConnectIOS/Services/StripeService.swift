import Foundation
import SafariServices
import SwiftUI

struct OnboardingResponse: Decodable {
    let accountId: String
    let url: String
}

struct PaymentIntentResponse: Decodable {
    let clientSecret: String
    let paymentIntentId: String
}

class StripeService {
    static let shared = StripeService()
    
    // Adjust for your environment. For Simulator, http://localhost:3000 can work.
    // In device, use your LAN IP or hosted URL.
    private let baseURLString: String = "http://localhost:3000"
    
    private func makeURL(path: String) throws -> URL {
        guard let url = URL(string: baseURLString + path) else {
            throw URLError(.badURL)
        }
        return url
    }
    
    func createOnboardingLink(providerId: String, email: String?, existingAccountId: String? = nil) async throws -> OnboardingResponse {
        let url = try makeURL(path: "/api/onboard-provider")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any?] = [
            "providerId": providerId,
            "email": email,
            "accountId": existingAccountId
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body.compactMapValues { $0 }, options: [])
        
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(OnboardingResponse.self, from: data)
    }
    
    func createPaymentIntent(appointmentId: String, providerAccountId: String, amountInCents: Int, platformFeeInCents: Int, currency: String = "eur") async throws -> PaymentIntentResponse {
        let url = try makeURL(path: "/api/create-payment-intent")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "amount": amountInCents,
            "currency": currency,
            "providerAccountId": providerAccountId,
            "platformFeeAmount": platformFeeInCents,
            "appointmentId": appointmentId,
            "paymentMethodTypes": ["card"]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
        
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(PaymentIntentResponse.self, from: data)
    }

    struct CheckoutSessionResponse: Decodable { let url: String }
    
    func createCheckoutSession(amountInCents: Int, currency: String, providerAccountId: String, platformFeeInCents: Int, successUrl: String, cancelUrl: String, appointmentId: String?) async throws -> URL {
        let url = try makeURL(path: "/api/create-checkout-session")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        let body: [String: Any] = [
            "amount": amountInCents,
            "currency": currency,
            "providerAccountId": providerAccountId,
            "platformFeeAmount": platformFeeInCents,
            "successUrl": successUrl,
            "cancelUrl": cancelUrl,
            "appointmentId": appointmentId as Any
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { throw URLError(.badServerResponse) }
        let decoded = try JSONDecoder().decode(CheckoutSessionResponse.self, from: data)
        guard let link = URL(string: decoded.url) else { throw URLError(.badURL) }
        return link
    }
}

// Simple SafariView wrapper for SwiftUI
struct SafariWebView: UIViewControllerRepresentable {
    let url: URL
    
    func makeUIViewController(context: Context) -> SFSafariViewController {
        return SFSafariViewController(url: url)
    }
    
    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

