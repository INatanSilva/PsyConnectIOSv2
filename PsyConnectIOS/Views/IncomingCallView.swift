//
//  IncomingCallView.swift
//  PsyConnectIOS
//
//  Created by Natan Silva on 17/09/2025.
//

import SwiftUI

struct IncomingCallView: View {
    let call: Call
    let onAnswer: () -> Void
    let onReject: () -> Void
    
    @State private var isAnimating = false
    
    var body: some View {
        ZStack {
            // Background
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 30) {
                Spacer()
                
                // Patient info
                VStack(spacing: 16) {
                    // Avatar
                    Circle()
                        .fill(Color.blue.opacity(0.3))
                        .frame(width: 120, height: 120)
                        .overlay(
                            Image(systemName: "person.circle.fill")
                                .font(.system(size: 60))
                                .foregroundColor(.white)
                        )
                        .scaleEffect(isAnimating ? 1.1 : 1.0)
                        .animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true), value: isAnimating)
                    
                    VStack(spacing: 8) {
                        Text(call.patientName)
                            .font(.title)
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                        
                        Text("Chamada de vídeo")
                            .font(.subheadline)
                            .foregroundColor(.gray)
                    }
                }
                
                Spacer()
                
                // Call controls
                HStack(spacing: 60) {
                    // Reject button
                    Button(action: {
                        onReject()
                    }) {
                        Image(systemName: "phone.down.fill")
                            .font(.title)
                            .foregroundColor(.white)
                            .frame(width: 70, height: 70)
                            .background(Color.red)
                            .clipShape(Circle())
                    }
                    
                    // Answer button
                    Button(action: {
                        onAnswer()
                    }) {
                        Image(systemName: "phone.fill")
                            .font(.title)
                            .foregroundColor(.white)
                            .frame(width: 70, height: 70)
                            .background(Color.green)
                            .clipShape(Circle())
                    }
                }
                .padding(.bottom, 50)
            }
        }
        .onAppear {
            isAnimating = true
        }
    }
}

struct IncomingCallView_Previews: PreviewProvider {
    static var previews: some View {
        IncomingCallView(
            call: Call(
                id: "test-call",
                callerId: "caller-123",
                calleeId: "callee-456",
                patientName: "João Silva",
                status: .initiated,
                timestamp: Date()
            ),
            onAnswer: {},
            onReject: {}
        )
    }
}
