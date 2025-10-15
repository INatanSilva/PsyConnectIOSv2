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
    let description: String
    let appointmentId: String
    let paymentMethodTypes: [String]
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
    private let platformConfigURL = "https://stripe-backend-psyconnect.onrender.com/api/platform-config"
    private let createPaymentIntentURL = "https://stripe-backend-psyconnect.onrender.com/api/create-payment-intent"
    
    // Custom URLSession to improve resilience on unstable networks
    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.waitsForConnectivity = true
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        config.allowsExpensiveNetworkAccess = true
        config.allowsConstrainedNetworkAccess = true
        return URLSession(configuration: config)
    }()
    
    private init() {}
    
    // MARK: - Server Health Check
    private func pingServer() async {
        print("🏥 StripeService: Verificando se o servidor está acordado...")
        
        guard let url = URL(string: "\(baseURL)/health") else { return }
        
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 10
        
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            if let httpResponse = response as? HTTPURLResponse {
                print("🏥 StripeService: Servidor respondeu com status: \(httpResponse.statusCode)")
            }
        } catch {
            print("🏥 StripeService: Ping falhou, mas continuando: \(error)")
        }
    }
    
    // MARK: - Platform Configuration (Dynamic Fee)
    func getPlatformConfig(amount: Int, currency: String = "eur") async throws -> PlatformConfigResponse {
        let request = PlatformConfigRequest(
            amount: amount,
            currency: currency
        )
        
        print("🔍 StripeService: URL para platform-config: '\(platformConfigURL)'")
        
        guard let url = URL(string: platformConfigURL) else {
            print("❌ StripeService: Invalid URL for platform config: '\(platformConfigURL)'")
            throw StripeError.invalidResponse
        }
        
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.timeoutInterval = 30 // Timeout de 30 segundos
        
        print("🔍 StripeService: URLRequest.url: '\(urlRequest.url?.absoluteString ?? "nil")'")
        
        let encoder = JSONEncoder()
        urlRequest.httpBody = try encoder.encode(request)
        
        // Implementar retry com backoff exponencial
        let maxRetries = 3
        var lastError: Error?
        
        for attempt in 1...maxRetries {
            do {
                print("🔄 StripeService: Tentativa \(attempt) de \(maxRetries) para obter configuração da plataforma")
                
                let (data, response) = try await URLSession.shared.data(for: urlRequest)
                
                guard let httpResponse = response as? HTTPURLResponse else {
                    print("❌ StripeService: Invalid HTTP response for platform config")
                    throw StripeError.networkError
                }
                
                print("📡 StripeService: Platform config response status: \(httpResponse.statusCode)")
                
                if httpResponse.statusCode == 200 {
                    let decoder = JSONDecoder()
                    let platformConfig = try decoder.decode(PlatformConfigResponse.self, from: data)
                    print("✅ StripeService: Platform config retrieved successfully")
                    return platformConfig
                } else {
                    if let responseString = String(data: data, encoding: .utf8) {
                        print("❌ StripeService: Platform config error response: \(responseString)")
                    }
                    throw StripeError.invalidResponse
                }
            } catch {
                lastError = error
                print("❌ StripeService: Tentativa \(attempt) falhou: \(error)")
                
                // Se não é a última tentativa, aguardar antes de tentar novamente
                if attempt < maxRetries {
                    let delay = Double(attempt) * 2.0 // Backoff exponencial: 2s, 4s, 6s
                    print("⏳ StripeService: Aguardando \(delay) segundos antes da próxima tentativa...")
                    try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                }
            }
        }
        
        // Se todas as tentativas falharam, usar valores padrão
        print("⚠️ StripeService: Todas as tentativas falharam, usando configuração padrão")
        print("❌ StripeService: Último erro: \(lastError?.localizedDescription ?? "Desconhecido")")
        
        // Retornar configuração padrão baseada no valor testado
        let defaultPlatformFeeAmount = Int(Double(amount) * 0.03) // 3% como padrão
        return PlatformConfigResponse(
            platformFeeAmount: defaultPlatformFeeAmount,
            platformFeePercentage: 3.0,
            currency: currency,
            feeType: "percentage"
        )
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
        print("💳 StripeService: Iniciando criação do Payment Intent")
        
        // Primeiro, tentar acordar o servidor (Render free tier)
        await pingServer()
        // Pequeno delay para permitir que o servidor acorde totalmente antes da primeira tentativa
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        
        let request = PaymentIntentRequest(
            amount: amount,
            currency: "eur",
            providerAccountId: providerAccountId,
            description: "Consulta médica - \(appointmentId)",
            appointmentId: appointmentId,
            paymentMethodTypes: ["card"]
        )
        
        print("🔍 StripeService: URL para create-payment-intent: '\(createPaymentIntentURL)'")
        
        guard let url = URL(string: createPaymentIntentURL) else {
            print("❌ StripeService: Failed to create URL from string: '\(createPaymentIntentURL)'")
            throw StripeError.invalidResponse
        }
        
        // Retry logic para lidar com Render free tier
        let maxRetries = 3
        var lastError: Error?
        
        for attempt in 1...maxRetries {
            print("🔄 StripeService: Tentativa \(attempt) de \(maxRetries)")
            
            do {
                var urlRequest = URLRequest(url: url)
                urlRequest.httpMethod = "POST"
                urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
                // Timeout mais longo para dar tempo ao Render acordar
                urlRequest.timeoutInterval = attempt == 1 ? 60 : 30
                
                print("🔍 StripeService: URLRequest.url para Payment Intent: '\(urlRequest.url?.absoluteString ?? "nil")'")
                
                let encoder = JSONEncoder()
                urlRequest.httpBody = try encoder.encode(request)
                
                if let httpBody = urlRequest.httpBody, let bodyString = String(data: httpBody, encoding: .utf8) {
                    print("🔍 StripeService: Request body: \(bodyString)")
                }
                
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
                    print("✅ StripeService: Payment Intent criado com sucesso")
                    
                    return response
                } else {
                    // Try to decode error message
                    if let errorData = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                       let errorMessage = errorData["error"] as? String {
                        print("❌ StripeService: Payment Intent API Error: \(errorMessage)")
                    }
                    throw StripeError.paymentFailed
                }
                
            } catch let error as StripeError {
                // Re-throw StripeError as is (não fazer retry para erros de API)
                print("❌ StripeService: StripeError no Payment Intent: \(error.localizedDescription)")
                throw error
            } catch {
                lastError = error
                print("❌ StripeService: Erro na tentativa \(attempt): \(error)")
                print("❌ StripeService: Tipo do erro: \(type(of: error))")
                
                // Verificar se é um erro de rede que justifica retry
                if let urlError = error as? URLError {
                    switch urlError.code {
                    case .networkConnectionLost:
                        print("❌ StripeService: Conexão de rede perdida - tentando novamente...")
                    case .notConnectedToInternet:
                        print("❌ StripeService: Sem conexão com a internet - tentando novamente...")
                    case .timedOut:
                        print("❌ StripeService: Timeout na requisição - tentando novamente...")
                    default:
                        print("❌ StripeService: Erro de URL: \(urlError.localizedDescription)")
                    }
                    
                    // Se não é a última tentativa, aguardar antes de tentar novamente
                    if attempt < maxRetries {
                        let delay = Double(attempt) * 2.0 // Backoff exponencial
                        print("⏳ StripeService: Aguardando \(delay) segundos antes da próxima tentativa...")
                        try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                        continue
                    }
                } else {
                    // Para outros tipos de erro, não fazer retry
                    break
                }
            }
        }
        
        // Se chegou aqui, todas as tentativas falharam
        print("❌ StripeService: Todas as \(maxRetries) tentativas falharam")
        if let lastError = lastError {
            print("❌ StripeService: Último erro: \(lastError)")
            
            // Se foi um erro de rede específico, usar serverUnavailable
            if let urlError = lastError as? URLError {
                switch urlError.code {
                case .networkConnectionLost, .notConnectedToInternet, .timedOut:
                    throw StripeError.serverUnavailable
                default:
                    break
                }
            }
        }
        throw StripeError.networkError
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
        // Acordar servidor (Render free tier) para evitar quedas de conexão
        await pingServer()

        guard let url = URL(string: "\(baseURL)/api/account-balance") else {
            throw StripeError.invalidResponse
        }

        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.timeoutInterval = 30

        let requestBody = ["providerAccountId": providerAccountId]
        urlRequest.httpBody = try JSONSerialization.data(withJSONObject: requestBody)

        print("🔍 StripeService: Fetching balance for account: \(providerAccountId)")

        // Retry com backoff exponencial para conexões instáveis
        let maxRetries = 3
        var lastError: Error?

        for attempt in 1...maxRetries {
            do {
                print("🔄 StripeService: Tentativa \(attempt) de \(maxRetries) para obter saldo")
                print("🔍 StripeService: Balance request URL: \(urlRequest.url?.absoluteString ?? "nil")")
                let (data, response) = try await session.data(for: urlRequest)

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
                    lastError = StripeError.invalidResponse
                }
            } catch {
                print("❌ StripeService: Network error in balance (tentativa \(attempt)): \(error)")
                lastError = error
            }

            // Backoff simples antes da próxima tentativa
            let delaySeconds = Double(attempt) // 1s, 2s, 3s
            try? await Task.sleep(nanoseconds: UInt64(delaySeconds * 1_000_000_000))
        }

        // Se todas tentativas falharem, retornar erro de rede
        print("⚠️ StripeService: Todas as tentativas falharam ao obter saldo. Último erro: \(lastError?.localizedDescription ?? "Desconhecido")")
        throw StripeError.networkError
    }
}

// MARK: - Error Handling
enum StripeError: LocalizedError {
    case invalidResponse
    case paymentFailed
    case networkError
    case doctorNotConfigured
    case serverUnavailable
    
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
        case .serverUnavailable:
            return "Servidor temporariamente indisponível. Tente novamente em alguns segundos."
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

