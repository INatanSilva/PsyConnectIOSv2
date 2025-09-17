import SwiftUI

struct MainView: View {
    @StateObject private var authService = FirebaseAuthService()
    @StateObject private var callService = CallService()
    @State private var userData: UserModel?
    @State private var isLoading = true
    @State private var errorMessage = ""
    @State private var showError = false
    @State private var showIncomingCall = false
    @State private var showCallView = false
    @State private var currentCall: Call?
    
    var body: some View {
        mainContentView
            .task {
                await loadUserData()
            }
            .alert("Erro", isPresented: $showError) {
                Button("OK", role: .cancel) { }
            } message: {
                Text(errorMessage)
            }
            .environmentObject(authService)
            .environmentObject(callService)
            .onChange(of: callService.incomingCalls) { _, incomingCalls in
                handleIncomingCalls(incomingCalls)
            }
            .fullScreenCover(isPresented: $showIncomingCall) {
                incomingCallView
            }
            .fullScreenCover(isPresented: $showCallView) {
                callView
            }
    }
    
    // MARK: - View Components
    
    @ViewBuilder
    private var mainContentView: some View {
        if isLoading {
            ProgressView("Carregando...")
        } else if let userData = userData {
            if userData.userType == .patient {
                PatientDashboardView()
            } else {
                ContentView(user: userData)
            }
        } else {
            Text("Erro ao carregar dados do usuário.")
        }
    }
    
    @ViewBuilder
    private var incomingCallView: some View {
        if let call = currentCall {
            IncomingCallView(
                call: call,
                onAnswer: {
                    Task {
                        await handleAnswerCall(call)
                    }
                },
                onReject: {
                    Task {
                        await handleRejectCall(call)
                    }
                }
            )
        }
    }
    
    @ViewBuilder
    private var callView: some View {
        if let call = currentCall {
            CallView(
                callId: call.id,
                isInitiator: call.callerId == authService.user?.uid,
                patientName: call.patientName
            )
        }
    }
    
    // MARK: - Private Methods
    
    private func loadUserData() async {
        do {
            userData = try await authService.getUserData()
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
        isLoading = false
    }
    
    private func handleIncomingCalls(_ incomingCalls: [Call]) {
        if let incomingCall = incomingCalls.first {
            currentCall = incomingCall
            showIncomingCall = true
        }
    }
    
    private func handleAnswerCall(_ call: Call) async {
        do {
            try await callService.answerCall(call.id)
            showIncomingCall = false
            showCallView = true
        } catch {
            print("Error answering call: \(error)")
        }
    }
    
    private func handleRejectCall(_ call: Call) async {
        do {
            try await callService.rejectCall(call.id)
            showIncomingCall = false
        } catch {
            print("Error rejecting call: \(error)")
        }
    }
} 