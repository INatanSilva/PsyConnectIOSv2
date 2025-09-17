//
//  CallView.swift
//  PsyConnectIOS
//
//  Created by Natan Silva on 17/09/2025.
//

import SwiftUI
import FirebaseFirestore
// import WebRTC // Uncomment when WebRTC dependency is added

struct CallView: View {
    let callId: String
    let isInitiator: Bool
    let patientName: String
    
    @StateObject private var webRTCService = WebRTCService()
    @State private var isMuted = false
    @State private var isVideoMuted = false
    @State private var isSpeakerOn = false
    @State private var callDuration = 0
    @State private var timer: Timer?
    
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
                
                // Video views placeholder (will be replaced with actual WebRTC views)
                VStack {
                    // Remote video view
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.gray.opacity(0.3))
                        .frame(height: 300)
                        .overlay(
                            VStack {
                                Image(systemName: "person.circle.fill")
                                    .font(.system(size: 60))
                                    .foregroundColor(.white)
                                Text("Vídeo remoto")
                                    .foregroundColor(.white)
                            }
                        )
                    
                    // Local video view (picture-in-picture)
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 120, height: 160)
                        .overlay(
                            VStack {
                                Image(systemName: "person.circle.fill")
                                    .font(.system(size: 30))
                                    .foregroundColor(.white)
                                Text("Você")
                                    .font(.caption)
                                    .foregroundColor(.white)
                            }
                        )
                        .overlay(
                            // Video mute indicator
                            Group {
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
                        )
                }
                .padding()
                
                Spacer()
                
                // Call controls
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
                    
                    // Video mute button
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
            startCall()
            startTimer()
        }
        .onDisappear {
            endCall()
        }
    }
    
    // MARK: - Private Methods
    
    private func startCall() {
        webRTCService.delegate = CallViewDelegate()
        webRTCService.startCall(callId: callId, isInitiator: isInitiator)
    }
    
    private func endCall() {
        timer?.invalidate()
        webRTCService.endCall()
        dismiss()
    }
    
    private func toggleMute() {
        isMuted.toggle()
        webRTCService.muteAudio(isMuted)
    }
    
    private func toggleVideo() {
        isVideoMuted.toggle()
        webRTCService.muteVideo(isVideoMuted)
    }
    
    private func toggleSpeaker() {
        isSpeakerOn.toggle()
        // Implement speaker toggle when WebRTC is added
    }
    
    private func switchCamera() {
        webRTCService.switchCamera()
    }
    
    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            callDuration += 1
        }
    }
    
    private func formatDuration(_ seconds: Int) -> String {
        let minutes = seconds / 60
        let remainingSeconds = seconds % 60
        return String(format: "%02d:%02d", minutes, remainingSeconds)
    }
}

// MARK: - WebRTC Delegate

class CallViewDelegate: WebRTCServiceDelegate {
    func webRTCService(_ service: WebRTCService, didReceiveRemoteVideoTrack track: Any) {
        // Handle remote video track when WebRTC is added
        print("Received remote video track")
    }
    
    func webRTCService(_ service: WebRTCService, didReceiveRemoteAudioTrack track: Any) {
        // Handle remote audio track when WebRTC is added
        print("Received remote audio track")
    }
    
    func webRTCService(_ service: WebRTCService, didChangeConnectionState state: String) {
        // Handle connection state changes
        print("Connection state changed: \(state)")
    }
    
    func webRTCService(_ service: WebRTCService, didReceiveData data: Data) {
        // Handle data channel messages
        print("Received data: \(data)")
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
