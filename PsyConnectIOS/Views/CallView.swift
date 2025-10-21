//
//  CallView.swift
//  PsyConnectIOS
//
//  Created by Natan Silva on 17/09/2025.
//

import SwiftUI
import FirebaseFirestore
import AgoraRtcKit

struct CallView: View {
    let callId: String
    let isInitiator: Bool
    let patientName: String
    
    @StateObject private var agoraService = AgoraService()
    @State private var isMuted = false
    @State private var isVideoMuted = false
    @State private var isSpeakerOn = false
    @State private var callDuration = 0
    @State private var timer: Timer?
    @State private var remoteUid: UInt = 0
    @State private var isConnected = false
    
    @Environment(\.dismiss) private var dismiss
    
    var body: some View {
        ZStack {
            // Modern gradient background
            LinearGradient(
                gradient: Gradient(colors: [
                    Color.black,
                    Color.black.opacity(0.9),
                    Color.black.opacity(0.8)
                ]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Modern top bar with call info
                VStack(spacing: 16) {
                    HStack {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(patientName)
                                .font(.title)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                            
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(isConnected ? Color.green : Color.orange)
                                    .frame(width: 8, height: 8)
                                    .animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true), value: isConnected)
                                
                                Text(isConnected ? "Conectado" : "Conectando...")
                                    .font(.subheadline)
                                    .foregroundColor(.white.opacity(0.8))
                            }
                            
                            Text(formatDuration(callDuration))
                                .font(.headline)
                                .fontWeight(.semibold)
                                .foregroundColor(ColorTheme.accent)
                        }
                        
                        Spacer()
                        
                        Button(action: {
                            endCall()
                        }) {
                            ZStack {
                                Circle()
                                    .fill(Color.red)
                                    .frame(width: 50, height: 50)
                                    .shadow(color: Color.red.opacity(0.4), radius: 8, x: 0, y: 4)
                                
                                Image(systemName: "xmark")
                                    .font(.title2)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.white)
                            }
                        }
                    }
                    
                    // Modern ID display
                    HStack {
                        HStack(spacing: 8) {
                            Image(systemName: "number")
                                .font(.caption)
                                .foregroundColor(ColorTheme.accent)
                            
                            Text("ID: \(callId)")
                                .font(.caption)
                                .fontWeight(.medium)
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.1))
                                .overlay(
                                    Capsule()
                                        .stroke(ColorTheme.accent.opacity(0.3), lineWidth: 1)
                                )
                        )
                        
                        Button(action: {
                            UIPasteboard.general.string = callId
                        }) {
                            Image(systemName: "doc.on.clipboard")
                                .font(.caption)
                                .foregroundColor(ColorTheme.accent)
                                .padding(8)
                                .background(
                                    Circle()
                                        .fill(Color.white.opacity(0.1))
                                )
                        }
                        
                        Spacer()
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 10)
                
                Spacer()
                
                // Modern Video views
                ZStack {
                    // Remote video view (main)
                    if remoteUid != 0 && isConnected {
                        AgoraVideoView(uid: remoteUid, isLocal: false, agoraService: agoraService)
                            .clipShape(RoundedRectangle(cornerRadius: 20))
                            .overlay(
                                RoundedRectangle(cornerRadius: 20)
                                    .stroke(ColorTheme.accent.opacity(0.3), lineWidth: 2)
                            )
                            .shadow(color: .black.opacity(0.3), radius: 15, x: 0, y: 8)
                    } else {
                        RoundedRectangle(cornerRadius: 20)
                            .fill(
                                LinearGradient(
                                    gradient: Gradient(colors: [
                                        Color.gray.opacity(0.2),
                                        Color.gray.opacity(0.1)
                                    ]),
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .overlay(
                                VStack(spacing: 16) {
                                    ZStack {
                                        Circle()
                                            .fill(ColorTheme.primary.opacity(0.2))
                                            .frame(width: 100, height: 100)
                                        
                                        Image(systemName: "person.circle.fill")
                                            .font(.system(size: 60))
                                            .foregroundColor(ColorTheme.primary)
                                    }
                                    
                                    VStack(spacing: 8) {
                                        Text(isConnected ? "Aguardando participante..." : "Conectando...")
                                            .font(.headline)
                                            .fontWeight(.semibold)
                                            .foregroundColor(.white)
                                        
                                        if !isConnected {
                                            ProgressView()
                                                .progressViewStyle(CircularProgressViewStyle(tint: ColorTheme.accent))
                                                .scaleEffect(1.2)
                                        }
                                    }
                                }
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 20)
                                    .stroke(ColorTheme.accent.opacity(0.3), lineWidth: 2)
                            )
                    }
                    
                    // Local video view (picture-in-picture) - positioned in top right
                    VStack {
                        HStack {
                            Spacer()
                            
                            ZStack {
                                if !isVideoMuted {
                                    AgoraVideoView(uid: 0, isLocal: true, agoraService: agoraService)
                                        .frame(width: 120, height: 160)
                                        .clipShape(RoundedRectangle(cornerRadius: 16))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 16)
                                                .stroke(Color.white.opacity(0.3), lineWidth: 2)
                                        )
                                        .shadow(color: .black.opacity(0.4), radius: 10, x: 0, y: 4)
                                } else {
                                    RoundedRectangle(cornerRadius: 16)
                                        .fill(Color.black.opacity(0.6))
                                        .frame(width: 120, height: 160)
                                        .overlay(
                                            VStack(spacing: 8) {
                                                Image(systemName: "video.slash.fill")
                                                    .font(.system(size: 24))
                                                    .foregroundColor(.white)
                                                
                                                Text("Vídeo off")
                                                    .font(.caption)
                                                    .fontWeight(.medium)
                                                    .foregroundColor(.white)
                                            }
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 16)
                                                .stroke(Color.white.opacity(0.3), lineWidth: 2)
                                        )
                                        .shadow(color: .black.opacity(0.4), radius: 10, x: 0, y: 4)
                                }
                                
                                // Mute indicator
                                if isMuted {
                                    VStack {
                                        HStack {
                                            Spacer()
                                            
                                            Circle()
                                                .fill(Color.red)
                                                .frame(width: 24, height: 24)
                                                .overlay(
                                                    Image(systemName: "mic.slash.fill")
                                                        .font(.caption)
                                                        .foregroundColor(.white)
                                                )
                                                .offset(x: 8, y: -8)
                                        }
                                        Spacer()
                                    }
                                }
                            }
                        }
                        Spacer()
                    }
                    .padding(20)
                }
                .padding(.horizontal, 20)
                
                Spacer()
                
                // Modern Call controls
                VStack(spacing: 20) {
                    // Primary controls row
                    HStack(spacing: 25) {
                        // Mute button
                        ModernControlButton(
                            icon: isMuted ? "mic.slash.fill" : "mic.fill",
                            isActive: isMuted,
                            activeColor: .red,
                            action: {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                    toggleMute()
                                }
                            }
                        )
                        
                        // Video toggle button
                        ModernControlButton(
                            icon: isVideoMuted ? "video.slash.fill" : "video.fill",
                            isActive: isVideoMuted,
                            activeColor: .red,
                            action: {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                    toggleVideo()
                                }
                            }
                        )
                        
                        // Speaker button
                        ModernControlButton(
                            icon: isSpeakerOn ? "speaker.wave.3.fill" : "speaker.fill",
                            isActive: isSpeakerOn,
                            activeColor: ColorTheme.accent,
                            action: {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                    toggleSpeaker()
                                }
                            }
                        )
                        
                        // Camera switch button
                        ModernControlButton(
                            icon: "camera.rotate.fill",
                            isActive: false,
                            activeColor: ColorTheme.primary,
                            action: {
                                switchCamera()
                            }
                        )
                    }
                    
                    // End call button (prominent)
                    Button(action: {
                        endCall()
                    }) {
                        HStack(spacing: 12) {
                            Image(systemName: "phone.down.fill")
                                .font(.title2)
                                .fontWeight(.semibold)
                            
                            Text("Encerrar Chamada")
                                .font(.headline)
                                .fontWeight(.semibold)
                        }
                        .foregroundColor(.white)
                        .frame(height: 56)
                        .frame(maxWidth: .infinity)
                        .background(
                            LinearGradient(
                                gradient: Gradient(colors: [Color.red, Color.red.opacity(0.8)]),
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 28))
                        .shadow(color: Color.red.opacity(0.4), radius: 15, x: 0, y: 8)
                    }
                    .scaleEffect(1.0)
                    .animation(.spring(response: 0.3, dampingFraction: 0.6), value: true)
                }
                .padding(.horizontal, 30)
                .padding(.bottom, 50)
            }
        }
        .onAppear {
            setupAgoraDelegate()
            startCall()
            startTimer()
        }
        .onDisappear {
            endCall()
        }
    }
    
    // MARK: - Private Methods
    
    private func setupAgoraDelegate() {
        agoraService.delegate = self
    }
    
    private func startCall() {
        agoraService.startCall(callId: callId, isInitiator: isInitiator)
    }
    
    private func endCall() {
        timer?.invalidate()
        agoraService.endCall()
        dismiss()
    }
    
    private func toggleMute() {
        isMuted.toggle()
        agoraService.muteAudio(isMuted)
    }
    
    private func toggleVideo() {
        isVideoMuted.toggle()
        agoraService.muteVideo(isVideoMuted)
    }
    
    private func toggleSpeaker() {
        isSpeakerOn.toggle()
        // Implement speaker toggle logic if needed
    }
    
    private func switchCamera() {
        agoraService.switchCamera()
    }
    
    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            callDuration += 1
        }
    }
    
    private func formatDuration(_ seconds: Int) -> String {
        let minutes = seconds / 60
        let seconds = seconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

// MARK: - Modern Control Button Component
struct ModernControlButton: View {
    let icon: String
    let isActive: Bool
    let activeColor: Color
    let action: () -> Void
    
    @State private var isPressed = false
    
    var body: some View {
        Button(action: {
            withAnimation(.spring(response: 0.2, dampingFraction: 0.8)) {
                isPressed = true
            }
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                withAnimation(.spring(response: 0.2, dampingFraction: 0.8)) {
                    isPressed = false
                }
            }
            
            action()
        }) {
            ZStack {
                // Background circle with gradient
                Circle()
                    .fill(
                        isActive ? 
                        LinearGradient(
                            gradient: Gradient(colors: [activeColor, activeColor.opacity(0.8)]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ) :
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color.white.opacity(0.15),
                                Color.white.opacity(0.05)
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 64, height: 64)
                    .overlay(
                        Circle()
                            .stroke(
                                isActive ? activeColor.opacity(0.3) : Color.white.opacity(0.2),
                                lineWidth: 1
                            )
                    )
                    .shadow(
                        color: isActive ? activeColor.opacity(0.3) : Color.black.opacity(0.2),
                        radius: isActive ? 12 : 8,
                        x: 0,
                        y: isActive ? 6 : 4
                    )
                
                // Icon
                Image(systemName: icon)
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
                    .scaleEffect(isPressed ? 0.9 : 1.0)
            }
        }
        .scaleEffect(isPressed ? 0.95 : 1.0)
        .animation(.spring(response: 0.2, dampingFraction: 0.8), value: isPressed)
        .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isActive)
    }
}

// MARK: - AgoraServiceDelegate

extension CallView: AgoraServiceDelegate {
    func didJoinChannel(uid: UInt) {
        DispatchQueue.main.async {
            self.isConnected = true
        }
    }
    
    func didLeaveChannel() {
        DispatchQueue.main.async {
            self.isConnected = false
        }
    }
    
    func didUserJoin(uid: UInt) {
        DispatchQueue.main.async {
            self.remoteUid = uid
        }
    }
    
    func didUserOffline(uid: UInt) {
        DispatchQueue.main.async {
            if self.remoteUid == uid {
                self.remoteUid = 0
            }
        }
    }
    
    func didConnectionStateChange(_ state: AgoraConnectionState) {
        DispatchQueue.main.async {
            self.isConnected = (state == .connected)
        }
    }
}

// MARK: - AgoraVideoView

struct AgoraVideoView: UIViewRepresentable {
    let uid: UInt
    let isLocal: Bool
    let agoraService: AgoraService
    
    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = UIColor.clear
        
        if isLocal {
            agoraService.setupLocalVideo(view: view)
        } else {
            agoraService.setupRemoteVideo(view: view, uid: uid)
        }
        
        return view
    }
    
    func updateUIView(_ uiView: UIView, context: Context) {
        // Update if needed
    }
}

// MARK: - Preview

struct CallView_Previews: PreviewProvider {
    static var previews: some View {
        CallView(
            callId: "test-call-123",
            isInitiator: true,
            patientName: "João Silva"
        )
    }
}
