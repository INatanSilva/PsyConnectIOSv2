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
        ZStack {
            // Background gradient
            LinearGradient(
                gradient: Gradient(colors: [
                    ColorTheme.primary.opacity(0.1),
                    ColorTheme.secondary.opacity(0.05),
                    Color.white
                ]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            
            if isLoading {
                loadingView
            } else if let userData = userData {
                Group {
                    if userData.userType == .patient {
                        PatientDashboardView()
                    } else {
                        ContentView(user: userData)
                    }
                }
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
                .animation(.easeInOut(duration: 0.5), value: userData)
            } else {
                errorView
            }
        }
    }
    
    private var loadingView: some View {
        VStack(spacing: 24) {
            // Animated logo or loading indicator
            ZStack {
                Circle()
                    .stroke(ColorTheme.primary.opacity(0.2), lineWidth: 4)
                    .frame(width: 80, height: 80)
                
                Circle()
                    .trim(from: 0, to: 0.7)
                    .stroke(
                        LinearGradient(
                            gradient: Gradient(colors: [ColorTheme.primary, ColorTheme.accent]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        style: StrokeStyle(lineWidth: 4, lineCap: .round)
                    )
                    .frame(width: 80, height: 80)
                    .rotationEffect(.degrees(isLoading ? 360 : 0))
                    .animation(.linear(duration: 1.5).repeatForever(autoreverses: false), value: isLoading)
                
                Image(systemName: "brain.head.profile")
                    .font(.system(size: 24, weight: .medium))
                    .foregroundColor(ColorTheme.primary)
            }
            
            VStack(spacing: 8) {
                Text("PsyConnect")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundColor(ColorTheme.textPrimary)
                
                Text("Carregando sua experiência...")
                    .font(.subheadline)
                    .foregroundColor(ColorTheme.textSecondary)
                    .opacity(isLoading ? 1 : 0.5)
                    .animation(.easeInOut(duration: 1).repeatForever(autoreverses: true), value: isLoading)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.clear)
    }
    
    private var errorView: some View {
        VStack(spacing: 24) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 48))
                .foregroundColor(ColorTheme.accent)
                .scaleEffect(1.0)
                .animation(.spring(response: 0.6, dampingFraction: 0.8), value: userData)
            
            VStack(spacing: 12) {
                Text("Ops! Algo deu errado")
                    .font(.title2)
                    .fontWeight(.semibold)
                    .foregroundColor(ColorTheme.textPrimary)
                
                Text("Não foi possível carregar seus dados.\nTente novamente em alguns instantes.")
                    .font(.body)
                    .foregroundColor(ColorTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(nil)
            }
            
            Button(action: {
                Task {
                    await loadUserData()
                }
            }) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 16, weight: .medium))
                    Text("Tentar Novamente")
                        .font(.system(size: 16, weight: .medium))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .background(
                    LinearGradient(
                        gradient: Gradient(colors: [ColorTheme.primary, ColorTheme.primary.opacity(0.8)]),
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .cornerRadius(25)
                .shadow(color: ColorTheme.primary.opacity(0.3), radius: 8, x: 0, y: 4)
            }
            .scaleEffect(1.0)
            .animation(.spring(response: 0.4, dampingFraction: 0.6), value: userData)
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.clear)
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