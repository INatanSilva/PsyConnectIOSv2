//
//  AgoraService.swift
//  PsyConnectIOS
//
//  Created by Natan Silva on 17/09/2025.
//

import Foundation
import FirebaseFirestore
import Combine
import AgoraRtcKit
import AVFoundation

protocol AgoraServiceDelegate {
    func didJoinChannel(uid: UInt)
    func didLeaveChannel()
    func didUserJoin(uid: UInt)
    func didUserOffline(uid: UInt)
    func didConnectionStateChange(_ state: AgoraConnectionState)
}

class AgoraService: NSObject, ObservableObject {
    var delegate: AgoraServiceDelegate?
    
    private let db = Firestore.firestore()
    private var callId: String?
    private var isInitiator: Bool = false
    
    // Token Service para geração dinâmica de tokens
    private let tokenService = TokenService()
    
    // Agora objects
    private var agoraKit: AgoraRtcEngineKit?
    private var localUid: UInt = 0
    private var remoteUid: UInt = 0
    
    // Agora credentials
    private let appId = "90d3896855554717b5d27b219eae0b01"
    private let primaryCertificate = "9d288e23a083432aa0de0328a8d2d9f5"
    //private let secondaryCertificate = "6360bef338b4448bb85fe4e18c74a56b"
    
    // Listeners
    private var callListener: ListenerRegistration?
    
    @Published var isAudioMuted = false
    @Published var isVideoMuted = false
    @Published var isConnected = false
    
    override init() {
        super.init()
        setupAgoraEngine()
    }
    
    deinit {
        cleanup()
    }
    
    // MARK: - Public Methods
    
    func startCall(callId: String, isInitiator: Bool) {
        print("🔥 INICIANDO CHAMADA")
        print("📞 ID da Sala: \(callId)")
        print("🎯 É Iniciador: \(isInitiator)")
        print("🌐 Para testar no navegador, use o ID: \(callId)")
        
        self.callId = callId
        self.isInitiator = isInitiator
        
        if isInitiator {
            saveCallToFirestore()
        } else {
            listenForCall()
        }
        
        joinChannel(channelName: callId)
    }
    
    // Método de teste com as configurações fornecidas
    func startTestCall() {
        print("🧪 INICIANDO CHAMADA DE TESTE")
        print("📞 Canal de Teste: teste")
        print("🆔 App ID: \(appId)")
        print("🔑 Token configurado")
        
        self.callId = "teste"
        self.isInitiator = true
        
        joinChannel(channelName: "teste")
    }
    
    func endCall() {
        leaveChannel()
        cleanup()
    }
    
    func muteAudio(_ muted: Bool) {
        agoraKit?.muteLocalAudioStream(muted)
        isAudioMuted = muted
    }
    
    func muteVideo(_ muted: Bool) {
        agoraKit?.muteLocalVideoStream(muted)
        isVideoMuted = muted
    }
    
    func switchCamera() {
        agoraKit?.switchCamera()
    }
    
    func setupLocalVideo(view: UIView) {
        let videoCanvas = AgoraRtcVideoCanvas()
        videoCanvas.uid = 0
        videoCanvas.view = view
        videoCanvas.renderMode = .hidden
        agoraKit?.setupLocalVideo(videoCanvas)
    }
    
    func setupRemoteVideo(view: UIView, uid: UInt) {
        let videoCanvas = AgoraRtcVideoCanvas()
        videoCanvas.uid = uid
        videoCanvas.view = view
        videoCanvas.renderMode = .hidden
        agoraKit?.setupRemoteVideo(videoCanvas)
    }
    
    // MARK: - Token Server Methods
    
    /// Verifica se o servidor de tokens está funcionando
    func checkTokenServerStatus() async -> Bool {
        return await tokenService.checkServerHealth()
    }
    
    /// Valida a configuração do servidor de tokens
    func validateTokenServerConfiguration() async -> Bool {
        return await tokenService.validateServerConfiguration()
    }
    
    // MARK: - Private Methods
    
    private func setupAgoraEngine() {
        // Configure audio session first
        configureAudioSession()
        
        let config = AgoraRtcEngineConfig()
        config.appId = appId
        
        agoraKit = AgoraRtcEngineKit.sharedEngine(with: config, delegate: self)
        
        // Enable video and audio
        agoraKit?.enableVideo()
        agoraKit?.enableAudio()
        
        // Set audio profile for better quality
        agoraKit?.setAudioProfile(.musicHighQuality, scenario: .chatRoom)
        
        // Set video configuration
        let videoConfig = AgoraVideoEncoderConfiguration(
            size: CGSize(width: 640, height: 480),
            frameRate: .fps15,
            bitrate: AgoraVideoBitrateStandard,
            orientationMode: .adaptative,
            mirrorMode: .auto
        )
        agoraKit?.setVideoEncoderConfiguration(videoConfig)
        
        // Enable local video preview
        agoraKit?.startPreview()
    }
    
    private func configureAudioSession() {
        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.playAndRecord, mode: .videoChat, options: [.allowBluetooth, .defaultToSpeaker])
            try audioSession.setActive(true)
            print("✅ AudioSession configurado com sucesso")
        } catch {
            print("❌ Erro ao configurar AudioSession: \(error)")
        }
    }
    
    private func joinChannel(channelName: String) {
        print("🚀 Tentando entrar no canal: \(channelName)")
        
        let option = AgoraRtcChannelMediaOptions()
        option.publishCameraTrack = true
        option.publishMicrophoneTrack = true
        option.clientRoleType = .broadcaster
        
        // Gerar UID único para o usuário
        let uid = UInt.random(in: 1000...99999)
        
        Task {
            // Primeiro, verificar se o servidor está funcionando
            let serverHealthy = await tokenService.checkServerHealth()
            if !serverHealthy {
                print("⚠️ Servidor de tokens não está disponível, tentando sem token...")
                await joinChannelWithoutToken(channelName: channelName, uid: uid, options: option)
                return
            }
            
            // Gerar token dinâmico
            print("🔑 Gerando token dinâmico para canal: \(channelName), uid: \(uid)")
            let token = await tokenService.generateRTCToken(
                channelName: channelName,
                uid: String(uid),
                role: "publisher",
                expireTime: 3600 // 1 hora
            )
            
            await MainActor.run {
                if let token = token {
                    print("✅ Token gerado com sucesso!")
                    self.joinChannelWithToken(channelName: channelName, uid: uid, token: token, options: option)
                } else {
                    print("❌ Falha ao gerar token, tentando sem token...")
                    self.joinChannelWithoutToken(channelName: channelName, uid: uid, options: option)
                }
            }
        }
    }
    
    private func joinChannelWithToken(channelName: String, uid: UInt, token: String, options: AgoraRtcChannelMediaOptions) {
        let result = agoraKit?.joinChannel(
            byToken: token,
            channelId: channelName,
            uid: uid,
            mediaOptions: options
        )
        
        if result != 0 {
            print("❌ Erro ao entrar no canal com token: \(result ?? -1)")
            if result == -110 {
                print("🔑 Erro 110: Token inválido ou expirado. Tentando sem token...")
                joinChannelWithoutToken(channelName: channelName, uid: uid, options: options)
            }
        } else {
            print("✅ Sucesso ao entrar no canal com token!")
            self.localUid = uid
        }
    }
    
    private func joinChannelWithoutToken(channelName: String, uid: UInt, options: AgoraRtcChannelMediaOptions) {
        let result = agoraKit?.joinChannel(
            byToken: nil,
            channelId: channelName,
            uid: uid,
            mediaOptions: options
        )
        
        if result != 0 {
            print("❌ Erro ao entrar no canal sem token: \(result ?? -1)")
        } else {
            print("✅ Sucesso ao entrar no canal sem token!")
            self.localUid = uid
        }
    }
    
    private func leaveChannel() {
        agoraKit?.leaveChannel()
        isConnected = false
    }
    
    private func saveCallToFirestore() {
        guard let callId = callId else { return }
        
        let callData: [String: Any] = [
            "callId": callId,
            "initiator": true,
            "timestamp": FieldValue.serverTimestamp(),
            "status": "active"
        ]
        
        db.collection("calls").document(callId).setData(callData) { error in
            if let error = error {
                print("Erro ao salvar chamada: \(error)")
            }
        }
    }
    
    private func listenForCall() {
        guard let callId = callId else { return }
        
        callListener = db.collection("calls").document(callId)
            .addSnapshotListener { [weak self] documentSnapshot, error in
                if let error = error {
                    print("Erro ao escutar chamada: \(error)")
                    return
                }
                
                guard let document = documentSnapshot, document.exists else {
                    print("Documento da chamada não existe")
                    return
                }
                
                // Process call data if needed
            }
    }
    
    private func cleanup() {
        callListener?.remove()
        agoraKit?.leaveChannel()
        AgoraRtcEngineKit.destroy()
        agoraKit = nil
    }
}

// MARK: - AgoraRtcEngineDelegate

extension AgoraService: AgoraRtcEngineDelegate {
    func rtcEngine(_ engine: AgoraRtcEngineKit, didJoinChannel channel: String, withUid uid: UInt, elapsed: Int) {
        print("✅ Usuário entrou no canal: \(channel) com UID: \(uid)")
        print("📞 ID da Sala para teste no navegador: \(channel)")
        localUid = uid
        isConnected = true
        delegate?.didJoinChannel(uid: uid)
    }
    
    func rtcEngine(_ engine: AgoraRtcEngineKit, didLeaveChannelWith stats: AgoraChannelStats) {
        print("👋 Usuário saiu do canal")
        isConnected = false
        delegate?.didLeaveChannel()
    }
    
    func rtcEngine(_ engine: AgoraRtcEngineKit, didJoinedOfUser uid: UInt, elapsed: Int) {
        print("👥 Usuário remoto entrou: \(uid)")
        remoteUid = uid
        delegate?.didUserJoin(uid: uid)
    }
    
    func rtcEngine(_ engine: AgoraRtcEngineKit, didOfflineOfUser uid: UInt, reason: AgoraUserOfflineReason) {
        print("👤 Usuário remoto saiu: \(uid), motivo: \(reason.rawValue)")
        delegate?.didUserOffline(uid: uid)
    }
    
    func rtcEngine(_ engine: AgoraRtcEngineKit, connectionChangedTo state: AgoraConnectionState, reason: AgoraConnectionChangedReason) {
        let stateDescription = getConnectionStateDescription(state)
        let reasonDescription = getConnectionReasonDescription(reason)
        print("🔄 Estado da conexão mudou: \(stateDescription) (\(state.rawValue))")
        print("📋 Motivo: \(reasonDescription) (\(reason.rawValue))")
        delegate?.didConnectionStateChange(state)
    }
    
    func rtcEngine(_ engine: AgoraRtcEngineKit, didOccurError errorCode: AgoraErrorCode) {
        let errorDescription = getErrorDescription(errorCode)
        print("❌ Erro do Agora: \(errorDescription) (\(errorCode.rawValue))")
    }
    
    // Helper methods for better error descriptions
    private func getConnectionStateDescription(_ state: AgoraConnectionState) -> String {
        switch state {
        case .disconnected: return "Desconectado"
        case .connecting: return "Conectando"
        case .connected: return "Conectado"
        case .reconnecting: return "Reconectando"
        case .failed: return "Falhou"
        @unknown default: return "Estado desconhecido"
        }
    }
    
    private func getConnectionReasonDescription(_ reason: AgoraConnectionChangedReason) -> String {
        switch reason {
        case .reasonConnecting: return "Conectando"
        case .reasonJoinSuccess: return "Sucesso ao entrar"
        case .reasonInterrupted: return "Interrompido"
        case .reasonBannedByServer: return "Banido pelo servidor"
        case .reasonJoinFailed: return "Falha ao entrar"
        case .reasonLeaveChannel: return "Saiu do canal"
        case .reasonInvalidAppId: return "App ID inválido"
        case .reasonInvalidChannelName: return "Nome do canal inválido"
        case .reasonInvalidToken: return "Token inválido"
        case .reasonTokenExpired: return "Token expirado"
        case .reasonRejectedByServer: return "Rejeitado pelo servidor"
        case .reasonSettingProxyServer: return "Configurando servidor proxy"
        case .reasonRenewToken: return "Renovando token"
        case .reasonClientIpAddressChanged: return "IP do cliente mudou"
        case .reasonKeepAliveTimeout: return "Timeout do keep alive"
        @unknown default: return "Motivo desconhecido"
        }
    }
    
    private func getErrorDescription(_ errorCode: AgoraErrorCode) -> String {
        switch errorCode.rawValue {
        case 110: return "Token inválido ou expirado"
        case 101: return "App ID inválido"
        case 102: return "Nome do canal inválido"
        case 109: return "Token expirado"
        case 17: return "Falha ao entrar no canal"
        case 18: return "Falha ao sair do canal"
        case 2: return "Parâmetro inválido"
        case 3: return "SDK não inicializado"
        case 5: return "Operação rejeitada"
        case 7: return "SDK não inicializado"
        default: return "Erro desconhecido"
        }
    }
}
