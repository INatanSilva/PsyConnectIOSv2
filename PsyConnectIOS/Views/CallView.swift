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
            // Background
            Color.black.ignoresSafeArea()
            
            VStack {
                // Top bar with call info
                HStack {
                    VStack(alignment: .leading) {
                        Text(patientName)
                            .font(.title2)
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                        
                        Text("Chamada de vídeo")
                            .font(.subheadline)
                            .foregroundColor(.gray)
                        
                        Text(formatDuration(callDuration))
                            .font(.caption)
                            .foregroundColor(.gray)
                        
                        // ID da Sala para cópia
                        HStack {
                            Text("ID: \(callId)")
                                .font(.caption2)
                                .foregroundColor(.yellow)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.black.opacity(0.6))
                                .cornerRadius(8)
                            
                            Button(action: {
                                UIPasteboard.general.string = callId
                            }) {
                                Image(systemName: "doc.on.clipboard")
                                    .font(.caption)
                                    .foregroundColor(.yellow)
                                    .padding(4)
                                    .background(Color.black.opacity(0.6))
                                    .cornerRadius(4)
                            }
                        }
                    }
                    
                    Spacer()
                    
                    Button(action: {
                        endCall()
                    }) {
                        Image(systemName: "xmark")
                            .font(.title2)
                            .foregroundColor(.white)
                            .frame(width: 44, height: 44)
                            .background(Color.red)
                            .clipShape(Circle())
                    }
                }
                .padding()
                
                Spacer()
                
                // Video views
                VStack {
                    // Remote video view
                    ZStack {
                        if remoteUid != 0 && isConnected {
                            AgoraVideoView(uid: remoteUid, isLocal: false, agoraService: agoraService)
                                .frame(height: 300)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        } else {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.gray.opacity(0.3))
                                .frame(height: 300)
                                .overlay(
                                    VStack {
                                        Image(systemName: "person.circle.fill")
                                            .font(.system(size: 60))
                                            .foregroundColor(.white)
                                        Text(isConnected ? "Aguardando participante..." : "Conectando...")
                                            .foregroundColor(.white)
                                    }
                                )
                        }
                    }
                    
                    // Local video view (picture-in-picture)
                    ZStack {
                        if !isVideoMuted {
                            AgoraVideoView(uid: 0, isLocal: true, agoraService: agoraService)
                                .frame(width: 120, height: 160)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        } else {
                            RoundedRectangle(cornerRadius: 8)
                                .fill(Color.gray.opacity(0.3))
                                .frame(width: 120, height: 160)
                                .overlay(
                                    VStack {
                                        Image(systemName: "video.slash.fill")
                                            .font(.system(size: 30))
                                            .foregroundColor(.white)
                                        Text("Vídeo off")
                                            .font(.caption)
                                            .foregroundColor(.white)
                                    }
                                )
                        }
                        
                        // Video muted indicator
                        if isVideoMuted {
                            VStack {
                                Spacer()
                                HStack {
                                    Spacer()
                                    Image(systemName: "video.slash.fill")
                                        .font(.caption)
                                        .foregroundColor(.white)
                                        .padding(4)
                                        .background(Color.black.opacity(0.6))
                                        .clipShape(Circle())
                                }
                            }
                        }
                    }
                }
                .padding()
                
                Spacer()
                
                // Control buttons
                HStack(spacing: 40) {
                    // Mute button
                    Button(action: {
                        toggleMute()
                    }) {
                        Image(systemName: isMuted ? "mic.slash.fill" : "mic.fill")
                            .font(.title2)
                            .foregroundColor(.white)
                            .frame(width: 60, height: 60)
                            .background(isMuted ? Color.red : Color.gray.opacity(0.8))
                            .clipShape(Circle())
                    }
                    
                    // Video button
                    Button(action: {
                        toggleVideo()
                    }) {
                        Image(systemName: isVideoMuted ? "video.slash.fill" : "video.fill")
                            .font(.title2)
                            .foregroundColor(.white)
                            .frame(width: 60, height: 60)
                            .background(isVideoMuted ? Color.red : Color.gray.opacity(0.8))
                            .clipShape(Circle())
                    }
                    
                    // Speaker button
                    Button(action: {
                        toggleSpeaker()
                    }) {
                        Image(systemName: isSpeakerOn ? "speaker.wave.3.fill" : "speaker.fill")
                            .font(.title2)
                            .foregroundColor(.white)
                            .frame(width: 60, height: 60)
                            .background(isSpeakerOn ? Color.blue : Color.gray.opacity(0.8))
                            .clipShape(Circle())
                    }
                    
                    // Switch camera button
                    Button(action: {
                        switchCamera()
                    }) {
                        Image(systemName: "camera.rotate.fill")
                            .font(.title2)
                            .foregroundColor(.white)
                            .frame(width: 60, height: 60)
                            .background(Color.gray.opacity(0.8))
                            .clipShape(Circle())
                    }
                }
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
