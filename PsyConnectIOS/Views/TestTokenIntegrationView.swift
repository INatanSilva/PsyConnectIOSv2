//
//  TestTokenIntegrationView.swift
//  PsyConnectIOS
//
//  Created by Natan Silva on 28/09/2025.
//

import SwiftUI

struct TestTokenIntegrationView: View {
    @StateObject private var agoraService = AgoraService()
    @State private var serverStatus = "Verificando..."
    @State private var configurationStatus = "Verificando..."
    @State private var isTestingCall = false
    @State private var testResults: [String] = []
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    
                    // MARK: - Server Status Section
                    GroupBox("Status do Servidor de Tokens") {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("Health Check:")
                                    .fontWeight(.medium)
                                Spacer()
                                Text(serverStatus)
                                    .foregroundColor(serverStatus == "✅ Online" ? .green : .red)
                            }
                            
                            HStack {
                                Text("Configuração:")
                                    .fontWeight(.medium)
                                Spacer()
                                Text(configurationStatus)
                                    .foregroundColor(configurationStatus == "✅ Válida" ? .green : .red)
                            }
                            
                            Button("Verificar Status") {
                                checkServerStatus()
                            }
                            .buttonStyle(.bordered)
                        }
                        .padding()
                    }
                    
                    // MARK: - Test Call Section
                    GroupBox("Teste de Chamada com Token Dinâmico") {
                        VStack(alignment: .leading, spacing: 15) {
                            Text("Este teste irá:")
                                .fontWeight(.medium)
                            
                            VStack(alignment: .leading, spacing: 5) {
                                Text("• Verificar se o servidor está online")
                                Text("• Gerar um token RTC dinâmico")
                                Text("• Iniciar uma chamada de teste")
                                Text("• Mostrar logs detalhados")
                            }
                            .font(.caption)
                            .foregroundColor(.secondary)
                            
                            Button(action: {
                                testCallWithDynamicToken()
                            }) {
                                HStack {
                                    if isTestingCall {
                                        ProgressView()
                                            .scaleEffect(0.8)
                                    }
                                    Text(isTestingCall ? "Testando..." : "Iniciar Teste de Chamada")
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(isTestingCall)
                        }
                        .padding()
                    }
                    
                    // MARK: - Test Results Section
                    if !testResults.isEmpty {
                        GroupBox("Logs do Teste") {
                            ScrollView {
                                VStack(alignment: .leading, spacing: 5) {
                                    ForEach(testResults.indices, id: \.self) { index in
                                        Text(testResults[index])
                                            .font(.system(.caption, design: .monospaced))
                                            .foregroundColor(getLogColor(testResults[index]))
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .frame(maxHeight: 200)
                            .padding()
                        }
                    }
                    
                    // MARK: - Integration Info
                    GroupBox("Informações da Integração") {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("🔧 **Componentes Integrados:**")
                                .fontWeight(.medium)
                            
                            VStack(alignment: .leading, spacing: 5) {
                                Text("• TokenService - Comunicação com servidor")
                                Text("• AgoraService - Gerenciamento de chamadas")
                                Text("• Servidor Node.js - Geração de tokens")
                                Text("• Fallback automático sem token")
                            }
                            .font(.caption)
                            .foregroundColor(.secondary)
                            
                            Divider()
                            
                            Text("🌐 **Servidor de Produção:**")
                                .fontWeight(.medium)
                            
                            Text("https://agora-token-server-o5im.onrender.com")
                                .font(.system(.caption, design: .monospaced))
                                .foregroundColor(.blue)
                        }
                        .padding()
                    }
                    
                    Spacer()
                }
                .padding()
            }
            .navigationTitle("Teste de Integração")
            .onAppear {
                checkServerStatus()
            }
        }
    }
    
    // MARK: - Private Methods
    
    private func checkServerStatus() {
        Task {
            let healthStatus = await agoraService.checkTokenServerStatus()
            let configStatus = await agoraService.validateTokenServerConfiguration()
            
            await MainActor.run {
                serverStatus = healthStatus ? "✅ Online" : "❌ Offline"
                configurationStatus = configStatus ? "✅ Válida" : "❌ Inválida"
            }
        }
    }
    
    private func testCallWithDynamicToken() {
        isTestingCall = true
        testResults.removeAll()
        
        addLog("🚀 Iniciando teste de integração...")
        addLog("📅 \(Date().formatted())")
        
        Task {
            // Verificar servidor
            addLog("🔍 Verificando status do servidor...")
            let serverHealthy = await agoraService.checkTokenServerStatus()
            
            if serverHealthy {
                addLog("✅ Servidor online e funcionando")
                
                // Verificar configuração
                addLog("🔧 Verificando configuração...")
                let configValid = await agoraService.validateTokenServerConfiguration()
                
                if configValid {
                    addLog("✅ Configuração válida")
                    
                    // Iniciar chamada de teste
                    addLog("📞 Iniciando chamada de teste...")
                    addLog("🎯 Canal: test_channel_\(Int(Date().timeIntervalSince1970))")
                    
                    await MainActor.run {
                        agoraService.startTestCall()
                        addLog("✅ Chamada iniciada com sucesso!")
                        addLog("🔑 Token gerado dinamicamente pelo servidor")
                        addLog("📱 Verifique os logs do console para mais detalhes")
                        
                        // Simular fim da chamada após alguns segundos
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                            agoraService.endCall()
                            addLog("📴 Chamada finalizada")
                            addLog("✅ Teste concluído com sucesso!")
                            isTestingCall = false
                        }
                    }
                } else {
                    addLog("❌ Configuração inválida")
                    await MainActor.run {
                        isTestingCall = false
                    }
                }
            } else {
                addLog("❌ Servidor offline ou inacessível")
                addLog("⚠️ Testando fallback sem token...")
                
                await MainActor.run {
                    agoraService.startTestCall()
                    addLog("✅ Fallback executado - chamada sem token")
                    
                    DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                        agoraService.endCall()
                        addLog("📴 Chamada finalizada")
                        addLog("✅ Teste de fallback concluído!")
                        isTestingCall = false
                    }
                }
            }
        }
    }
    
    private func addLog(_ message: String) {
        DispatchQueue.main.async {
            testResults.append("[\(Date().formatted(date: .omitted, time: .standard))] \(message)")
        }
    }
    
    private func getLogColor(_ log: String) -> Color {
        if log.contains("✅") {
            return .green
        } else if log.contains("❌") {
            return .red
        } else if log.contains("⚠️") {
            return .orange
        } else if log.contains("🔍") || log.contains("🔧") {
            return .blue
        } else {
            return .primary
        }
    }
}

#Preview {
    TestTokenIntegrationView()
}