//
//  WebRTCService.swift
//  PsyConnectIOS
//
//  Created by Natan Silva on 17/09/2025.
//

import Foundation
import FirebaseFirestore
import Combine
// import WebRTC // Uncomment when WebRTC dependency is added

protocol WebRTCServiceDelegate: AnyObject {
    func webRTCService(_ service: WebRTCService, didReceiveRemoteVideoTrack track: Any) // RTCVideoTrack
    func webRTCService(_ service: WebRTCService, didReceiveRemoteAudioTrack track: Any) // RTCAudioTrack
    func webRTCService(_ service: WebRTCService, didChangeConnectionState state: String) // RTCIceConnectionState
    func webRTCService(_ service: WebRTCService, didReceiveData data: Data)
}

class WebRTCService: NSObject, ObservableObject {
    weak var delegate: WebRTCServiceDelegate?
    
    private let db = Firestore.firestore()
    private var callId: String?
    private var isInitiator: Bool = false
    
    // WebRTC objects (uncomment when WebRTC dependency is added)
    // private var peerConnectionFactory: RTCPeerConnectionFactory?
    // private var peerConnection: RTCPeerConnection?
    // private var localVideoTrack: RTCVideoTrack?
    // private var localAudioTrack: RTCAudioTrack?
    // private var videoCapturer: RTCCameraVideoCapturer?
    
    // Listeners
    private var callListener: ListenerRegistration?
    private var callerCandidatesListener: ListenerRegistration?
    private var calleeCandidatesListener: ListenerRegistration?
    
    override init() {
        super.init()
        // Initialize WebRTC when dependency is added
        // RTCInitializeSSL()
        // peerConnectionFactory = RTCPeerConnectionFactory()
    }
    
    deinit {
        cleanup()
    }
    
    // MARK: - Public Methods
    
    func startCall(callId: String, isInitiator: Bool) {
        self.callId = callId
        self.isInitiator = isInitiator
        
        setupPeerConnection()
        setupLocalMedia()
        
        if isInitiator {
            createOffer()
        } else {
            listenForOffer()
        }
        
        // Start listening for ICE candidates
        listenForCandidates()
    }
    
    func endCall() {
        cleanup()
    }
    
    func muteAudio(_ muted: Bool) {
        // localAudioTrack?.isEnabled = !muted
    }
    
    func muteVideo(_ muted: Bool) {
        // localVideoTrack?.isEnabled = !muted
    }
    
    func switchCamera() {
        // videoCapturer?.switchCamera()
    }
    
    // MARK: - Private Methods
    
    private func setupPeerConnection() {
        // Setup peer connection when WebRTC dependency is added
        /*
        let config = RTCConfiguration()
        config.iceServers = [RTCIceServer(urlStrings: ["stun:stun.l.google.com:19302"])]
        
        let constraints = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
        peerConnection = peerConnectionFactory?.peerConnection(with: config, constraints: constraints, delegate: self)
        */
    }
    
    private func setupLocalMedia() {
        // Setup local media when WebRTC dependency is added
        /*
        let videoSource = peerConnectionFactory?.videoSource()
        videoCapturer = RTCCameraVideoCapturer(delegate: videoSource)
        
        localVideoTrack = peerConnectionFactory?.videoTrack(with: videoSource, trackId: "video0")
        localAudioTrack = peerConnectionFactory?.audioTrack(withTrackId: "audio0")
        
        if let videoTrack = localVideoTrack, let audioTrack = localAudioTrack {
            peerConnection?.add(videoTrack, streamIds: ["stream0"])
            peerConnection?.add(audioTrack, streamIds: ["stream0"])
        }
        */
    }
    
    private func createOffer() {
        // Create offer when WebRTC dependency is added
        /*
        let constraints = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
        peerConnection?.offer(for: constraints) { [weak self] sdp, error in
            guard let self = self, let offer = sdp else { return }
            
            self.peerConnection?.setLocalDescription(offer) { error in
                if let error = error {
                    print("Error setting local description: \(error)")
                    return
                }
                
                // Save offer to Firestore
                self.saveOfferToFirestore(offer.sdp)
            }
        }
        */
    }
    
    private func listenForOffer() {
        guard let callId = callId else { return }
        
        callListener = db.collection("calls").document(callId).addSnapshotListener { [weak self] snapshot, error in
            guard let self = self, let data = snapshot?.data(), let offerSdp = data["offer"] as? String else { return }
            
            // Handle offer when WebRTC dependency is added
            /*
            let offer = RTCSessionDescription(type: .offer, sdp: offerSdp)
            self.peerConnection?.setRemoteDescription(offer) { error in
                if let error = error {
                    print("Error setting remote description: \(error)")
                    return
                }
                
                self.createAnswer()
            }
            */
        }
    }
    
    private func createAnswer() {
        // Create answer when WebRTC dependency is added
        /*
        let constraints = RTCMediaConstraints(mandatoryConstraints: nil, optionalConstraints: nil)
        peerConnection?.answer(for: constraints) { [weak self] sdp, error in
            guard let self = self, let answer = sdp else { return }
            
            self.peerConnection?.setLocalDescription(answer) { error in
                if let error = error {
                    print("Error setting local description: \(error)")
                    return
                }
                
                // Save answer to Firestore
                self.saveAnswerToFirestore(answer.sdp)
            }
        }
        */
    }
    
    private func saveOfferToFirestore(_ offerSdp: String) {
        guard let callId = callId else { return }
        
        db.collection("calls").document(callId).setData([
            "offer": offerSdp,
            "timestamp": FieldValue.serverTimestamp()
        ]) { error in
            if let error = error {
                print("Error saving offer: \(error)")
            }
        }
    }
    
    private func saveAnswerToFirestore(_ answerSdp: String) {
        guard let callId = callId else { return }
        
        db.collection("calls").document(callId).updateData([
            "answer": answerSdp,
            "timestamp": FieldValue.serverTimestamp()
        ]) { error in
            if let error = error {
                print("Error saving answer: \(error)")
            }
        }
    }
    
    private func listenForCandidates() {
        guard let callId = callId else { return }
        
        let candidatesCollection = isInitiator ? "calleeCandidates" : "callerCandidates"
        
        let listener = db.collection("calls").document(callId).collection(candidatesCollection).addSnapshotListener { [weak self] snapshot, error in
            guard let self = self else { return }
            
            snapshot?.documentChanges.forEach { change in
                if change.type == .added {
                    let data = change.document.data()
                    // Handle ICE candidate when WebRTC dependency is added
                    /*
                    if let candidateSdp = data["candidate"] as? String,
                       let sdpMLineIndex = data["sdpMLineIndex"] as? Int32,
                       let sdpMid = data["sdpMid"] as? String {
                        
                        let candidate = RTCIceCandidate(sdp: candidateSdp, sdpMLineIndex: sdpMLineIndex, sdpMid: sdpMid)
                        self.peerConnection?.add(candidate)
                    }
                    */
                }
            }
        }
        
        // Assign to the correct listener variable
        if isInitiator {
            callerCandidatesListener = listener
        } else {
            calleeCandidatesListener = listener
        }
    }
    
    private func saveCandidateToFirestore(_ candidate: Any) { // RTCIceCandidate
        guard let callId = callId else { return }
        
        // Save ICE candidate when WebRTC dependency is added
        /*
        let candidatesCollection = isInitiator ? "callerCandidates" : "calleeCandidates"
        
        db.collection("calls").document(callId).collection(candidatesCollection).addDocument(data: [
            "candidate": candidate.sdp,
            "sdpMLineIndex": candidate.sdpMLineIndex,
            "sdpMid": candidate.sdpMid ?? "",
            "timestamp": FieldValue.serverTimestamp()
        ]) { error in
            if let error = error {
                print("Error saving candidate: \(error)")
            }
        }
        */
    }
    
    private func cleanup() {
        callListener?.remove()
        callerCandidatesListener?.remove()
        calleeCandidatesListener?.remove()
        
        // peerConnection?.close()
        // peerConnection = nil
        // videoCapturer = nil
        // localVideoTrack = nil
        // localAudioTrack = nil
    }
}

// MARK: - RTCPeerConnectionDelegate (uncomment when WebRTC dependency is added)
/*
extension WebRTCService: RTCPeerConnectionDelegate {
    func peerConnection(_ peerConnection: RTCPeerConnection, didChange stateChanged: RTCSignalingState) {
        print("Signaling state changed: \(stateChanged)")
    }
    
    func peerConnection(_ peerConnection: RTCPeerConnection, didAdd stream: RTCMediaStream) {
        print("Remote stream added")
        
        if let videoTrack = stream.videoTracks.first {
            delegate?.webRTCService(self, didReceiveRemoteVideoTrack: videoTrack)
        }
        
        if let audioTrack = stream.audioTracks.first {
            delegate?.webRTCService(self, didReceiveRemoteAudioTrack: audioTrack)
        }
    }
    
    func peerConnection(_ peerConnection: RTCPeerConnection, didRemove stream: RTCMediaStream) {
        print("Remote stream removed")
    }
    
    func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCIceConnectionState) {
        print("ICE connection state changed: \(newState)")
        delegate?.webRTCService(self, didChangeConnectionState: newState.rawValue)
    }
    
    func peerConnection(_ peerConnection: RTCPeerConnection, didChange newState: RTCIceGatheringState) {
        print("ICE gathering state changed: \(newState)")
    }
    
    func peerConnection(_ peerConnection: RTCPeerConnection, didGenerate candidate: RTCIceCandidate) {
        print("Generated ICE candidate")
        saveCandidateToFirestore(candidate)
    }
    
    func peerConnection(_ peerConnection: RTCPeerConnection, didRemove candidates: [RTCIceCandidate]) {
        print("Removed ICE candidates")
    }
    
    func peerConnection(_ peerConnection: RTCPeerConnection, didOpen dataChannel: RTCDataChannel) {
        print("Data channel opened")
    }
}
*/
