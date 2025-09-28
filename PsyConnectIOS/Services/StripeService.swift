import Foundation
import SafariServices
import SwiftUI
import StripeCore

// MARK: - Response Models
struct OnboardingResponse: Decodable {
    let accountId: String
    let url: String
}

struct PaymentIntentResponse: Decodable {
    let clientSecret: String
    let paymentIntentId: String
    let publishableKey: String  // ← NOVO!
}

struct PaymentStatusResponse: Decodable {
    let ok: Bool
}

struct CheckoutSessionResponse: Decodable {
    let url: String
    let id: String
}

struct BalanceResponse: Decodable {
    let available: [BalanceAmount]
    let pending: [BalanceAmount]
}

struct BalanceAmount: Decodable {
    let amount: Int
    let currency: String
}

// MARK: - Request Models
struct OnboardingRequest: Codable {
    let providerId: String
    let email: String?
    let accountId: String?
}

struct PaymentIntentRequest: Codable {
    let amount: Int
    let currency: String
    let providerAccountId: String
    let platformFeeAmount: Int
    let appointmentId: String?
    let paymentMethodTypes: [String]
    let description: String?
}

struct CheckoutSessionRequest: Codable {
    let amount: Int
    let currency: String
    let providerAccountId: String
    let platformFeeAmount: Int
    let successUrl: String
    let cancelUrl: String
    let appointmentId: String?
}

struct PaymentStatusRequest: Codable {
    let paymentIntentId: String
}

struct PlatformConfigResponse: Decodable {
    let platformFeeAmount: Int
    let platformFeePercentage: Double?
    let currency: String
    let feeType: String // "fixed" ou "percentage"
}

struct PlatformConfigRequest: Codable {
    let amount: Int
    let currency: String
}



// MARK: - Secure Stripe Service
class StripeService {
    static let shared = StripeService()
    private let baseURL = "https://stripe-backend-psyconnect.onrender.com"
    
    private init() {}
    
    // MARK: - Platform Configuration (Dynamic Fee)
    func getPlatformConfig(amount: Int, currency: String = "eur") async throws -> PlatformConfigResponse {
        let request = PlatformConfigRequest(
            amount: amount,
            currency: currency
        )
        
        guard let url = URL(string: "\(baseURL)/api/platform-config") else {
            throw StripeError.invalidResponse
        }
        
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let encoder = JSONEncoder()
        urlRequest.httpBody = try encoder.encode(request)
        
        print("🔍 StripeService: Requesting platform config for amount: \(amount) \(currency)")
        
        do {
            let (data, response) = try await URLSession.shared.data(for: urlRequest)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                print("❌ StripeService: Invalid HTTP response for platform config")
                throw StripeError.networkError
            }
            
            print("📡 StripeService: Platform config response status: \(httpResponse.statusCode)")
            
            if let responseString = String(data: data, encoding: .utf8) {
                print("📡 StripeService: Platform config response: \(responseString)")
            }
            
            if httpResponse.statusCode == 200 {
                let decoder = JSONDecoder()
                let configResponse = try decoder.decode(PlatformConfigResponse.self, from: data)
                print("✅ StripeService: Platform fee configured - Amount: \(configResponse.platformFeeAmount), Type: \(configResponse.feeType)")
                return configResponse
            } else {
                // Try to decode error message
                if let errorData = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let errorMessage = errorData["error"] as? String {
                    print("❌ StripeService: Platform Config API Error: \(errorMessage)")
                }
                throw StripeError.invalidResponse
            }
        } catch {
            print("❌ StripeService: Network error in platform config: \(error)")
            throw StripeError.networkError
        }
    }
    
    // MARK: - Doctor Onboarding (Secure)
    func createDoctorOnboardingLink(doctorId: String) async throws -> OnboardingResponse {
        let request = OnboardingRequest(providerId: doctorId, email: nil, accountId: nil)
        
        guard let url = URL(string: "\(baseURL)/api/onboard-provider") else {
            throw StripeError.invalidResponse
        }
        
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let encoder = JSONEncoder()
        encoder.outputFormatting = .prettyPrinted
        let jsonData = try encoder.encode(request)
        urlRequest.httpBody = jsonData
        
        if let jsonString = String(data: jsonData, encoding: .utf8) {
            print("🔍 StripeService: Request JSON: \(jsonString)")
        }
        
        do {
            let (data, response) = try await URLSession.shared.data(for: urlRequest)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                print("❌ StripeService: Invalid HTTP response")
                throw StripeError.networkError
            }
            
            print("📡 StripeService: Onboarding response status: \(httpResponse.statusCode)")
            
            if let responseString = String(data: data, encoding: .utf8) {
                print("📡 StripeService: Onboarding response: \(responseString)")
            }
            
            if httpResponse.statusCode == 200 {
                let decoder = JSONDecoder()
                return try decoder.decode(OnboardingResponse.self, from: data)
            } else {
                // Try to decode error message
                if let errorData = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let errorMessage = errorData["error"] as? String {
                    print("❌ StripeService: API Error: \(errorMessage)")
                }
                throw StripeError.invalidResponse
            }
        } catch {
            print("❌ StripeService: Network error in onboarding: \(error)")
            throw StripeError.networkError
        }
    }
    
    // MARK: - Automatic Doctor Account Creation
    func createDoctorStripeAccount(doctorId: String, email: String, name: String) async throws -> String {
        let request = OnboardingRequest(
            providerId: doctorId,
            email: email,
            accountId: nil
        )
        
        guard let url = URL(string: "\(baseURL)/api/onboard-provider") else {
            throw StripeError.invalidResponse
        }
        
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let encoder = JSONEncoder()
        let jsonData = try encoder.encode(request)
        urlRequest.httpBody = jsonData
        
        print("🔵 StripeService: Creating Stripe account for doctor")
        print("🔵 Doctor ID: \(doctorId)")
        print("🔵 Doctor Email: \(email)")
        print("🔵 Doctor Name: \(name)")
        print("🔵 Request URL: \(url.absoluteString)")
        
        do {
            let (data, response) = try await URLSession.shared.data(for: urlRequest)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                print("❌ StripeService: Invalid HTTP response")
                throw StripeError.networkError
            }
            
            print("🔵 StripeService: HTTP Status: \(httpResponse.statusCode)")
            
            if httpResponse.statusCode == 200 {
                let onboardingResponse = try JSONDecoder().decode(OnboardingResponse.self, from: data)
                print("✅ StripeService: Stripe account created successfully")
                print("✅ Account ID: \(onboardingResponse.accountId)")
                return onboardingResponse.accountId
            } else {
                if let errorString = String(data: data, encoding: .utf8) {
                    print("❌ StripeService: Error response: \(errorString)")
                }
                print("❌ StripeService: HTTP \(httpResponse.statusCode) - Invalid response")
                throw StripeError.invalidResponse
            }
        } catch {
            print("❌ StripeService: Network error: \(error)")
            print("❌ StripeService: Error type: \(type(of: error))")
            throw StripeError.networkError
        }
    }
    
    // MARK: - Payment Intent Creation (Secure)
    func createPaymentIntent(doctorId: String, appointmentId: String, amount: Int = 5000, providerAccountId: String) async throws -> PaymentIntentResponse {
        // Obter configuração da taxa da plataforma dinamicamente da API
        let platformConfig = try await getPlatformConfig(amount: amount, currency: "eur")
        
        let request = PaymentIntentRequest(
            amount: amount,
            currency: "eur",
            providerAccountId: providerAccountId,
            platformFeeAmount: platformConfig.platformFeeAmount,
            appointmentId: appointmentId,
            paymentMethodTypes: ["card"],
            description: "Consulta médica - \(appointmentId)"
        )
        
        let urlString = "\(baseURL)/api/create-payment-intent"
        print("🔍 StripeService: Constructing URL: '\(urlString)'")
        print("🔍 StripeService: baseURL characters: \(Array(baseURL))")
        print("🔍 StripeService: urlString characters: \(Array(urlString))")
        
        guard let url = URL(string: urlString) else {
            print("❌ StripeService: Failed to create URL from string: '\(urlString)'")
            throw StripeError.invalidResponse
        }
        
        print("🔍 StripeService: Final URL: '\(url.absoluteString)'")
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        print("🔍 StripeService: URLRequest URL before encoding: '\(urlRequest.url?.absoluteString ?? "nil")'")
        
        let encoder = JSONEncoder()
        urlRequest.httpBody = try encoder.encode(request)
        
        print("🔍 StripeService: URLRequest URL after encoding: '\(urlRequest.url?.absoluteString ?? "nil")'")
        
        if let httpBody = urlRequest.httpBody, let bodyString = String(data: httpBody, encoding: .utf8) {
            print("🔍 StripeService: Request body: \(bodyString)")
        }
        
        do {
            let (data, response) = try await URLSession.shared.data(for: urlRequest)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                print("❌ StripeService: Invalid HTTP response for payment intent")
                throw StripeError.networkError
            }
            
            print("📡 StripeService: Payment intent response status: \(httpResponse.statusCode)")
            
            if let responseString = String(data: data, encoding: .utf8) {
                print("📡 StripeService: Payment intent response: \(responseString)")
            }
            
            if httpResponse.statusCode == 200 {
                let decoder = JSONDecoder()
                let response = try decoder.decode(PaymentIntentResponse.self, from: data)
                
                // Inicializar o Stripe com a chave publishable recebida
                StripeAPI.defaultPublishableKey = response.publishableKey
                print("🔑 StripeService: Stripe inicializado com publishableKey: \(response.publishableKey)")
                
                return response
            } else {
                // Try to decode error message
                if let errorData = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let errorMessage = errorData["error"] as? String {
                    print("❌ StripeService: Payment Intent API Error: \(errorMessage)")
                }
                throw StripeError.paymentFailed
            }
        } catch {
            print("❌ StripeService: Network error in payment intent: \(error)")
            throw StripeError.networkError
        }
    }
    
    // MARK: - Payment Status Check (Secure)
    func checkPaymentStatus(paymentIntentId: String) async throws -> PaymentStatusResponse {
        let request = PaymentStatusRequest(paymentIntentId: paymentIntentId)
        
        guard let url = URL(string: "\(baseURL)/api/mark-session-complete") else {
            throw StripeError.invalidResponse
        }
        
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let encoder = JSONEncoder()
        urlRequest.httpBody = try encoder.encode(request)
        
        do {
            let (data, response) = try await URLSession.shared.data(for: urlRequest)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw StripeError.networkError
            }
            
            if httpResponse.statusCode == 200 {
                let decoder = JSONDecoder()
                return try decoder.decode(PaymentStatusResponse.self, from: data)
            } else {
                throw StripeError.invalidResponse
            }
        } catch {
            throw StripeError.networkError
        }
    }
    
    // MARK: - Checkout Session (Fallback for web)
    func createCheckoutSession(doctorId: String, appointmentId: String, amount: Int = 5000, providerAccountId: String) async throws -> URL {
        // Obter configuração da taxa da plataforma dinamicamente da API
        let platformConfig = try await getPlatformConfig(amount: amount, currency: "eur")
        
        let request = CheckoutSessionRequest(
            amount: amount,
            currency: "eur",
            providerAccountId: providerAccountId,
            platformFeeAmount: platformConfig.platformFeeAmount,
            successUrl: "psyconnect://payment-success",
            cancelUrl: "psyconnect://payment-cancel",
            appointmentId: appointmentId
        )
        
        guard let url = URL(string: "\(baseURL)/api/create-checkout-session") else {
            throw StripeError.invalidResponse
        }
        
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let encoder = JSONEncoder()
        urlRequest.httpBody = try encoder.encode(request)
        
        do {
            let (data, response) = try await URLSession.shared.data(for: urlRequest)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw StripeError.networkError
            }
            
            if httpResponse.statusCode == 200 {
                let decoder = JSONDecoder()
                let checkoutResponse = try decoder.decode(CheckoutSessionResponse.self, from: data)
                
                guard let checkoutUrl = URL(string: checkoutResponse.url) else {
                    throw StripeError.invalidResponse
                }
                
                return checkoutUrl
            } else {
                throw StripeError.invalidResponse
            }
        } catch {
            throw StripeError.networkError
        }
    }
    
    // MARK: - Account Balance
    func getAccountBalance(providerAccountId: String) async throws -> BalanceResponse {
        guard let url = URL(string: "\(baseURL)/api/account-balance") else {
            throw StripeError.invalidResponse
        }
        
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let requestBody = ["providerAccountId": providerAccountId]
        let jsonData = try JSONSerialization.data(withJSONObject: requestBody)
        urlRequest.httpBody = jsonData
        
        print("🔍 StripeService: Fetching balance for account: \(providerAccountId)")
        
        do {
            let (data, response) = try await URLSession.shared.data(for: urlRequest)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                throw StripeError.networkError
            }
            
            print("📡 StripeService: Balance response status: \(httpResponse.statusCode)")
            
            if httpResponse.statusCode == 200 {
                let decoder = JSONDecoder()
                let balanceResponse = try decoder.decode(BalanceResponse.self, from: data)
                print("💰 StripeService: Balance fetched successfully")
                return balanceResponse
            } else {
                if let errorString = String(data: data, encoding: .utf8) {
                    print("❌ StripeService: Balance error: \(errorString)")
                }
                throw StripeError.invalidResponse
            }
        } catch {
            print("❌ StripeService: Network error in balance: \(error)")
            throw StripeError.networkError
        }
    }
}

// MARK: - Error Handling
enum StripeError: LocalizedError {
    case invalidResponse
    case paymentFailed
    case networkError
    case doctorNotConfigured
    
    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "Resposta inválida do servidor"
        case .paymentFailed:
            return "Falha no pagamento"
        case .networkError:
            return "Erro de conexão"
        case .doctorNotConfigured:
            return "Médico não configurado para receber pagamentos"
        }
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

