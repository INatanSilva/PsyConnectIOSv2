//
//  CallService.swift
//  PsyConnectIOS
//
//  Created by Natan Silva on 17/09/2025.
//

import Foundation
@preconcurrency import FirebaseFirestore
@preconcurrency import FirebaseAuth

@MainActor
class CallService: ObservableObject {
    private let db = Firestore.firestore()
    @Published var activeCalls: [Call] = []
    @Published var incomingCalls: [Call] = []
    
    private var callsListener: ListenerRegistration?
    private var incomingCallsListener: ListenerRegistration?
    
    init() {
        setupListeners()
    }
    
    deinit {
        callsListener?.remove()
        incomingCallsListener?.remove()
    }
    
    // MARK: - Public Methods
    
    func initiateCall(to patientId: String, patientName: String) async throws -> String {
        guard let currentUserId = Auth.auth().currentUser?.uid else {
            throw CallError.userNotAuthenticated
        }
        
        let callId = UUID().uuidString
        let call = Call(
            id: callId,
            callerId: currentUserId,
            calleeId: patientId,
            patientName: patientName,
            status: .initiated,
            timestamp: Date()
        )
        
        try await db.collection("calls").document(callId).setData(call.toDictionary())
        
        // Add to active calls (MainActor)
        self.activeCalls.append(call)
        
        return callId
    }
    
    func answerCall(_ callId: String) async throws {
        try await db.collection("calls").document(callId).updateData([
            "status": CallStatus.answered.rawValue,
            "answeredAt": FieldValue.serverTimestamp()
        ])
        
        // Move from incoming to active calls
        if let index = self.incomingCalls.firstIndex(where: { $0.id == callId }) {
            var call = self.incomingCalls.remove(at: index)
            call.status = .answered
            self.activeCalls.append(call)
        }
    }
    
    func endCall(_ callId: String) async throws {
        try await db.collection("calls").document(callId).updateData([
            "status": CallStatus.ended.rawValue,
            "endedAt": FieldValue.serverTimestamp()
        ])
        
        // Remove from active calls
        self.activeCalls.removeAll { $0.id == callId }
    }
    
    func rejectCall(_ callId: String) async throws {
        try await db.collection("calls").document(callId).updateData([
            "status": CallStatus.rejected.rawValue,
            "rejectedAt": FieldValue.serverTimestamp()
        ])
        
        // Remove from incoming calls
        self.incomingCalls.removeAll { $0.id == callId }
    }
    
    // MARK: - Private Methods
    
    private func setupListeners() {
        guard let currentUserId = Auth.auth().currentUser?.uid else { return }
        
        // Listen for active calls where user is caller or callee
        callsListener = db.collection("calls")
            .whereField("status", in: [CallStatus.initiated.rawValue, CallStatus.answered.rawValue])
            .addSnapshotListener { [weak self] snapshot, error in
                guard let self = self else { return }
                
                if let error = error {
                    print("Error listening to calls: \(error)")
                    return
                }
                
                let calls = snapshot?.documents.compactMap { document in
                    try? Call(from: document.data(), id: document.documentID)
                } ?? []
                
                // Filter calls where current user is participant
                let userCalls = calls.filter { call in
                    call.callerId == currentUserId || call.calleeId == currentUserId
                }
                
                Task { @MainActor in
                    self.activeCalls = userCalls.filter { $0.status == .answered }
                }
            }
        
        // Listen for incoming calls
        incomingCallsListener = db.collection("calls")
            .whereField("calleeId", isEqualTo: currentUserId)
            .whereField("status", isEqualTo: CallStatus.initiated.rawValue)
            .addSnapshotListener { [weak self] snapshot, error in
                guard let self = self else { return }
                
                if let error = error {
                    print("Error listening to incoming calls: \(error)")
                    return
                }
                
                let calls = snapshot?.documents.compactMap { document in
                    try? Call(from: document.data(), id: document.documentID)
                } ?? []
                
                Task { @MainActor in
                    self.incomingCalls = calls
                }
            }
    }
}

// MARK: - Call Model

struct Call: Identifiable, Codable, Equatable {
    let id: String
    let callerId: String
    let calleeId: String
    let patientName: String
    var status: CallStatus
    let timestamp: Date
    var answeredAt: Date?
    var endedAt: Date?
    var rejectedAt: Date?
    
    init(id: String, callerId: String, calleeId: String, patientName: String, status: CallStatus, timestamp: Date) {
        self.id = id
        self.callerId = callerId
        self.calleeId = calleeId
        self.patientName = patientName
        self.status = status
        self.timestamp = timestamp
    }
    
    init(from data: [String: Any], id: String) throws {
        guard let callerId = data["callerId"] as? String,
              let calleeId = data["calleeId"] as? String,
              let patientName = data["patientName"] as? String,
              let statusString = data["status"] as? String,
              let status = CallStatus(rawValue: statusString),
              let timestamp = (data["timestamp"] as? Timestamp)?.dateValue() else {
            throw CallError.invalidCallData
        }
        
        self.id = id
        self.callerId = callerId
        self.calleeId = calleeId
        self.patientName = patientName
        self.status = status
        self.timestamp = timestamp
        self.answeredAt = (data["answeredAt"] as? Timestamp)?.dateValue()
        self.endedAt = (data["endedAt"] as? Timestamp)?.dateValue()
        self.rejectedAt = (data["rejectedAt"] as? Timestamp)?.dateValue()
    }
    
    func toDictionary() -> [String: Any] {
        var dict: [String: Any] = [
            "callerId": callerId,
            "calleeId": calleeId,
            "patientName": patientName,
            "status": status.rawValue,
            "timestamp": Timestamp(date: timestamp),
            "participants": [callerId, calleeId]
        ]
        
        if let answeredAt = answeredAt {
            dict["answeredAt"] = Timestamp(date: answeredAt)
        }
        if let endedAt = endedAt {
            dict["endedAt"] = Timestamp(date: endedAt)
        }
        if let rejectedAt = rejectedAt {
            dict["rejectedAt"] = Timestamp(date: rejectedAt)
        }
        
        return dict
    }
}

// MARK: - Call Status

enum CallStatus: String, CaseIterable, Codable {
    case initiated = "initiated"
    case answered = "answered"
    case ended = "ended"
    case rejected = "rejected"
    case missed = "missed"
}

// MARK: - Call Errors

enum CallError: Error, LocalizedError {
    case userNotAuthenticated
    case invalidCallData
    case callNotFound
    case networkError
    
    var errorDescription: String? {
        switch self {
        case .userNotAuthenticated:
            return "Usuário não autenticado"
        case .invalidCallData:
            return "Dados da chamada inválidos"
        case .callNotFound:
            return "Chamada não encontrada"
        case .networkError:
            return "Erro de rede"
        }
    }
}
