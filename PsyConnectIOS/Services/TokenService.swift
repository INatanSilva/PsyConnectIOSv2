//
//  TokenService.swift
//  PsyConnectIOS
//
//  Created by Natan Silva on 28/09/2025.
//

import Foundation
import Combine

// MARK: - Token Response Models
struct TokenResponse: Codable {
    let success: Bool
    let token: String
    let appId: String
    let channelName: String?
    let uid: String
    let role: String?
    let expireTime: Int
    let generatedAt: String
    
    // Custom decoder para lidar com UID como número ou string
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        success = try container.decode(Bool.self, forKey: .success)
        token = try container.decode(String.self, forKey: .token)
        appId = try container.decode(String.self, forKey: .appId)
        channelName = try container.decodeIfPresent(String.self, forKey: .channelName)
        role = try container.decodeIfPresent(String.self, forKey: .role)
        expireTime = try container.decode(Int.self, forKey: .expireTime)
        generatedAt = try container.decode(String.self, forKey: .generatedAt)
        
        // Tenta decodificar UID como string primeiro, depois como número
        if let uidString = try? container.decode(String.self, forKey: .uid) {
            uid = uidString
        } else if let uidInt = try? container.decode(Int.self, forKey: .uid) {
            uid = String(uidInt)
        } else if let uidUInt = try? container.decode(UInt.self, forKey: .uid) {
            uid = String(uidUInt)
        } else {
            throw DecodingError.typeMismatch(String.self, DecodingError.Context(
                codingPath: decoder.codingPath + [CodingKeys.uid],
                debugDescription: "UID deve ser string, int ou uint"
            ))
        }
    }
    
    private enum CodingKeys: String, CodingKey {
        case success, token, appId, channelName, uid, role, expireTime, generatedAt
    }
}

struct TokenError: Codable {
    let error: String
    let message: String
}

// MARK: - Token Service
class TokenService: ObservableObject {
    
    // MARK: - Configuration
    private let baseURL: String
    private let session = URLSession.shared
    
    // MARK: - Published Properties
    @Published var isLoading = false
    @Published var lastError: String?
    
    // MARK: - Initialization
    init(baseURL: String = "https://agora-token-server-o5im.onrender.com") {
        self.baseURL = baseURL
    }
    
    // MARK: - Public Methods
    
    /// Gera um token RTC para chamadas de vídeo/áudio
    /// - Parameters:
    ///   - channelName: Nome do canal
    ///   - uid: ID do usuário
    ///   - role: Papel do usuário (publisher/subscriber)
    ///   - expireTime: Tempo de expiração em segundos
    /// - Returns: Token RTC ou nil em caso de erro
    func generateRTCToken(
        channelName: String,
        uid: String,
        role: String = "publisher",
        expireTime: Int = 3600
    ) async -> String? {
        
        await MainActor.run {
            isLoading = true
            lastError = nil
        }
        
        defer {
            Task { @MainActor in
                isLoading = false
            }
        }
        
        guard let url = URL(string: "\(baseURL)/api/tokens/rtc") else {
            await setError("URL inválida")
            return nil
        }
        
        let requestBody: [String: Any] = [
            "channelName": channelName,
            "uid": uid,
            "role": role,
            "expireTime": expireTime
        ]
        
        print("🔑 Iniciando geração de token RTC:")
        print("   📡 URL: \(url)")
        print("   📋 Canal: \(channelName)")
        print("   👤 UID: \(uid)")
        print("   🎭 Role: \(role)")
        print("   ⏰ Expire Time: \(expireTime)")
        
        do {
            let jsonData = try JSONSerialization.data(withJSONObject: requestBody)
            print("   📦 Request Body: \(String(data: jsonData, encoding: .utf8) ?? "N/A")")
            
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = jsonData
            request.timeoutInterval = 30.0
            
            print("   🚀 Enviando requisição...")
            let (data, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                print("   ❌ Resposta HTTP inválida")
                await setError("Resposta inválida do servidor")
                return nil
            }
            
            print("   📊 Status Code: \(httpResponse.statusCode)")
            print("   📄 Response Data: \(String(data: data, encoding: .utf8) ?? "N/A")")
            
            if httpResponse.statusCode == 200 {
                let tokenResponse = try JSONDecoder().decode(TokenResponse.self, from: data)
                print("   ✅ Token decodificado com sucesso!")
                print("   🎫 Token: \(String(tokenResponse.token.prefix(20)))...")
                print("   📱 App ID: \(tokenResponse.appId)")
                print("   👤 UID retornado: \(tokenResponse.uid)")
                print("   🎭 Role retornado: \(tokenResponse.role ?? "N/A")")
                return tokenResponse.token
            } else {
                let errorResponse = try JSONDecoder().decode(TokenError.self, from: data)
                print("   ❌ Erro do servidor: \(errorResponse.message)")
                await setError("Erro do servidor: \(errorResponse.message)")
                return nil
            }
            
        } catch {
            await setError("Erro na requisição: \(error.localizedDescription)")
            print("❌ Erro ao gerar token RTC: \(error)")
            return nil
        }
    }
    
    /// Gera um token RTM para mensagens em tempo real
    /// - Parameters:
    ///   - uid: ID do usuário
    ///   - expireTime: Tempo de expiração em segundos
    /// - Returns: Token RTM ou nil em caso de erro
    func generateRTMToken(
        uid: String,
        expireTime: Int = 3600
    ) async -> String? {
        
        await MainActor.run {
            isLoading = true
            lastError = nil
        }
        
        defer {
            Task { @MainActor in
                isLoading = false
            }
        }
        
        guard let url = URL(string: "\(baseURL)/api/tokens/rtm") else {
            await setError("URL inválida")
            return nil
        }
        
        let requestBody: [String: Any] = [
            "uid": uid,
            "expireTime": expireTime
        ]
        
        do {
            let jsonData = try JSONSerialization.data(withJSONObject: requestBody)
            
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = jsonData
            request.timeoutInterval = 10.0
            
            let (data, response) = try await session.data(for: request)
            
            guard let httpResponse = response as? HTTPURLResponse else {
                await setError("Resposta inválida do servidor")
                return nil
            }
            
            if httpResponse.statusCode == 200 {
                let tokenResponse = try JSONDecoder().decode(TokenResponse.self, from: data)
                print("✅ Token RTM gerado com sucesso para uid: \(uid)")
                return tokenResponse.token
            } else {
                let errorResponse = try JSONDecoder().decode(TokenError.self, from: data)
                await setError("Erro do servidor: \(errorResponse.message)")
                return nil
            }
            
        } catch {
            await setError("Erro na requisição: \(error.localizedDescription)")
            print("❌ Erro ao gerar token RTM: \(error)")
            return nil
        }
    }
    
    /// Verifica se o servidor de tokens está funcionando
    /// - Returns: true se o servidor estiver funcionando
    func checkServerHealth() async -> Bool {
        guard let url = URL(string: "\(baseURL)/health") else {
            return false
        }
        
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 30.0
            
            let (_, response) = try await session.data(for: request)
            
            if let httpResponse = response as? HTTPURLResponse {
                return httpResponse.statusCode == 200
            }
            
            return false
        } catch {
            print("❌ Erro ao verificar saúde do servidor: \(error)")
            return false
        }
    }
    
    /// Valida se a configuração do servidor está correta
    /// - Returns: true se a configuração estiver válida
    func validateServerConfiguration() async -> Bool {
        guard let url = URL(string: "\(baseURL)/api/tokens/validate") else {
            return false
        }
        
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 5.0
            
            let (data, response) = try await session.data(for: request)
            
            if let httpResponse = response as? HTTPURLResponse,
               httpResponse.statusCode == 200 {
                
                if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let success = json["success"] as? Bool {
                    return success
                }
            }
            
            return false
        } catch {
            print("❌ Erro ao validar configuração do servidor: \(error)")
            return false
        }
    }
    
    // MARK: - Private Methods
    
    @MainActor
    private func setError(_ message: String) {
        lastError = message
        print("❌ TokenService Error: \(message)")
    }
}

// MARK: - Convenience Extensions
extension TokenService {
    
    /// Gera token RTC com UID numérico
    func generateRTCToken(
        channelName: String,
        uid: UInt,
        role: String = "publisher",
        expireTime: Int = 3600
    ) async -> String? {
        return await generateRTCToken(
            channelName: channelName,
            uid: String(uid),
            role: role,
            expireTime: expireTime
        )
    }
    
    /// Gera token RTC para teste rápido
    func generateTestRTCToken() async -> String? {
        let channelName = "test_channel_\(Int(Date().timeIntervalSince1970))"
        let uid = "test_user_\(Int.random(in: 1000...9999))"
        
        return await generateRTCToken(
            channelName: channelName,
            uid: uid
        )
    }
}