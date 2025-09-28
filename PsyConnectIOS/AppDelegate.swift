//
//  AppDelegate.swift
//  PsyConnectIOS
//
//  Created by Natan Silva on 27/05/2025.
//

import UIKit
import FirebaseCore
import FirebaseMessaging
import UserNotifications

class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate, MessagingDelegate {
    
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
        
        // Configurar notificações
        UNUserNotificationCenter.current().delegate = self
        
        let authOptions: UNAuthorizationOptions = [.alert, .badge, .sound]
        UNUserNotificationCenter.current().requestAuthorization(
            options: authOptions,
            completionHandler: { _, _ in }
        )
        
        application.registerForRemoteNotifications()
        
        // Configurar Firebase Messaging
        Messaging.messaging().delegate = self
        
        return true
    }
    
    // Receber token do FCM
    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        if let token = fcmToken {
            print("FCM token: \(token)")
            NotificationService.shared.saveDeviceToken(token: token)
        }
    }
    
    // Receber notificações quando o app está em primeiro plano
    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification, withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .badge])
    }
    
    // Lidar com notificações quando o usuário toca nelas
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse, withCompletionHandler completionHandler: @escaping () -> Void) {
        let userInfo = response.notification.request.content.userInfo
        
        // Processar dados da notificação
        if let type = userInfo["type"] as? String {
            switch type {
            case "appointment":
                if let appointmentId = userInfo["appointmentId"] as? String {
                    NotificationCenter.default.post(name: NSNotification.Name("OpenAppointment"), object: nil, userInfo: ["appointmentId": appointmentId])
                }
            case "note":
                if let noteId = userInfo["noteId"] as? String {
                    NotificationCenter.default.post(name: NSNotification.Name("OpenNote"), object: nil, userInfo: ["noteId": noteId])
                }
            case "message":
                if let chatId = userInfo["chatId"] as? String {
                    NotificationCenter.default.post(name: NSNotification.Name("OpenChat"), object: nil, userInfo: ["chatId": chatId])
                }
            default:
                break
            }
        }
        
        completionHandler()
    }
}