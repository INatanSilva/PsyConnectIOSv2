//
//  NotificationService.swift
//  PsyConnectIOS
//
//  Created by Natan Silva on 27/05/2025.
//

import Foundation
import FirebaseFirestore
import FirebaseAuth
import FirebaseMessaging

class NotificationService {
    static let shared = NotificationService()
    private let db = Firestore.firestore()
    
    private init() {}
    
    // Salvar token do dispositivo no Firestore
    func saveDeviceToken(token: String) {
        guard let userId = Auth.auth().currentUser?.uid else { return }
        
        let tokenData: [String: Any] = [
            "token": token,
            "updatedAt": Timestamp(date: Date()),
            "platform": "iOS"
        ]
        
        db.collection("users").document(userId).collection("devices").document(token).setData(tokenData) { error in
            if let error = error {
                print("Erro ao salvar token: \(error.localizedDescription)")
            } else {
                print("Token salvo com sucesso")
            }
        }
    }
    
    // Enviar notificação de consulta
    func sendAppointmentNotification(patientId: String, doctorName: String, appointmentId: String, date: Date) {
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .medium
        dateFormatter.timeStyle = .short
        dateFormatter.locale = Locale(identifier: "pt_BR")
        let formattedDate = dateFormatter.string(from: date)
        
        getDeviceTokens(userId: patientId) { tokens in
            let notificationData: [String: Any] = [
                "tokens": tokens,
                "notification": [
                    "title": "Nova Consulta Agendada",
                    "body": "Sua consulta com Dr(a). \(doctorName) foi agendada para \(formattedDate)"
                ],
                "data": [
                    "type": "appointment",
                    "appointmentId": appointmentId
                ]
            ]
            self.sendNotificationToFunction(data: notificationData)
        }
    }
    
    // Enviar notificação de anotação
    func sendNoteNotification(patientId: String, doctorName: String, noteId: String) {
        getDeviceTokens(userId: patientId) { tokens in
            let notificationData: [String: Any] = [
                "tokens": tokens,
                "notification": [
                    "title": "Nova Anotação Compartilhada",
                    "body": "Dr(a). \(doctorName) compartilhou uma nova anotação com você"
                ],
                "data": [
                    "type": "note",
                    "noteId": noteId
                ]
            ]
            self.sendNotificationToFunction(data: notificationData)
        }
    }
    
    // Enviar notificação de mensagem
    func sendMessageNotification(recipientId: String, senderName: String, chatId: String, messagePreview: String) {
        getDeviceTokens(userId: recipientId) { tokens in
            let notificationData: [String: Any] = [
                "tokens": tokens,
                "notification": [
                    "title": "Nova Mensagem de \(senderName)",
                    "body": messagePreview
                ],
                "data": [
                    "type": "message",
                    "chatId": chatId
                ]
            ]
            self.sendNotificationToFunction(data: notificationData)
        }
    }
    
    // Enviar notificação de cancelamento de consulta
    func sendAppointmentCancellationNotification(patientId: String, doctorName: String, appointmentId: String) {
        getDeviceTokens(userId: patientId) { tokens in
            let notificationData: [String: Any] = [
                "tokens": tokens,
                "notification": [
                    "title": "Consulta Cancelada",
                    "body": "Sua consulta com Dr(a). \(doctorName) foi cancelada. Entre em contato para reagendar."
                ],
                "data": [
                    "type": "appointment_cancelled",
                    "appointmentId": appointmentId
                ]
            ]
            self.sendNotificationToFunction(data: notificationData)
        }
    }
    
    // Enviar notificação de lembrete de consulta
    func sendAppointmentReminderNotification(patientId: String, doctorName: String, appointmentId: String, date: Date) {
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .medium
        dateFormatter.timeStyle = .short
        dateFormatter.locale = Locale(identifier: "pt_PT")
        let formattedDate = dateFormatter.string(from: date)
        
        getDeviceTokens(userId: patientId) { tokens in
            let notificationData: [String: Any] = [
                "tokens": tokens,
                "notification": [
                    "title": "Lembrete de Consulta",
                    "body": "Sua consulta com Dr(a). \(doctorName) está agendada para \(formattedDate)"
                ],
                "data": [
                    "type": "appointment_reminder",
                    "appointmentId": appointmentId
                ]
            ]
            self.sendNotificationToFunction(data: notificationData)
        }
    }
    
    // Enviar notificação de chamada de vídeo
    func sendVideoCallNotification(recipientId: String, callerName: String, callId: String) {
        getDeviceTokens(userId: recipientId) { tokens in
            let notificationData: [String: Any] = [
                "tokens": tokens,
                "notification": [
                    "title": "Chamada de Vídeo",
                    "body": "\(callerName) está te chamando para uma videochamada"
                ],
                "data": [
                    "type": "video_call",
                    "callId": callId,
                    "callerName": callerName
                ]
            ]
            self.sendNotificationToFunction(data: notificationData)
        }
    }
    
    // 🚀 Enviar notificação de pagamento
    func sendPaymentNotification(doctorId: String, patientId: String, patientName: String, appointmentId: String, amount: Double) {
        // Formatar o valor do pagamento
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: "pt_PT") // ou "pt_BR" se for Brasil
        let formattedAmount = formatter.string(from: NSNumber(value: amount)) ?? "valor não informado"
        
        // 🔔 Notificação para o médico
        getDeviceTokens(userId: doctorId) { tokens in
            let notificationData: [String: Any] = [
                "tokens": tokens,
                "notification": [
                    "title": "Pagamento Recebido",
                    "body": "\(patientName) realizou o pagamento de \(formattedAmount) da consulta."
                ],
                "data": [
                    "type": "payment",
                    "appointmentId": appointmentId,
                    "amount": amount
                ]
            ]
            self.sendNotificationToFunction(data: notificationData)
        }
        
        // 🔔 Notificação para o paciente (confirmação)
        getDeviceTokens(userId: patientId) { tokens in
            let notificationData: [String: Any] = [
                "tokens": tokens,
                "notification": [
                    "title": "Pagamento Confirmado",
                    "body": "Seu pagamento foi confirmado com sucesso."
                ],
                "data": [
                    "type": "payment_confirmation",
                    "appointmentId": appointmentId,
                    "amount": amount
                ]
            ]
            self.sendNotificationToFunction(data: notificationData)
        }
    }
    
    // Obter tokens de dispositivo
    private func getDeviceTokens(userId: String, completion: @escaping ([String]) -> Void) {
        db.collection("users").document(userId).collection("devices")
            .getDocuments { snapshot, error in
                if let error = error {
                    print("Erro ao buscar tokens: \(error.localizedDescription)")
                    completion([])
                    return
                }
                
                let tokens = snapshot?.documents.compactMap { $0.data()["token"] as? String } ?? []
                completion(tokens)
            }
    }
    
    // Enviar para Cloud Function (ou coleção no Firestore)
    private func sendNotificationToFunction(data: [String: Any]) {
        db.collection("notifications").addDocument(data: data) { error in
            if let error = error {
                print("Erro ao enviar notificação: \(error.localizedDescription)")
            } else {
                print("Notificação enviada com sucesso")
            }
        }
    }
}