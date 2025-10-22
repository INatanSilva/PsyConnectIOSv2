import SwiftUI
import FirebaseAuth

struct ChatView: View {
	@StateObject private var viewModel: ChatViewModel
	@StateObject private var callService = CallService()
	let otherDisplayName: String
	@State private var showCallView = false
	@State private var currentCallId: String?

	init(doctorId: String, patientId: String, appointmentId: String? = nil, doctorName: String? = nil, patientName: String? = nil, otherDisplayName: String) {
		_viewModel = StateObject(wrappedValue: ChatViewModel(doctorId: doctorId, patientId: patientId, appointmentId: appointmentId, doctorName: doctorName, patientName: patientName))
		self.otherDisplayName = otherDisplayName
	}

	var body: some View {
		ZStack {
			// Background gradient
			LinearGradient(
				gradient: Gradient(colors: [
					ColorTheme.primary.opacity(0.02),
					ColorTheme.secondary.opacity(0.01),
					Color.white
				]),
				startPoint: .topLeading,
				endPoint: .bottomTrailing
			)
			.ignoresSafeArea()
			
			VStack(spacing: 0) {
				// Messages list
				ScrollViewReader { proxy in
					ScrollView {
						LazyVStack(alignment: .leading, spacing: 16) {
							ForEach(viewModel.messages) { message in
								ModernMessageBubble(message: message, isMine: viewModel.isMine(message), otherInitial: String(otherDisplayName.first ?? "?").uppercased())
									.id(message.id)
									.transition(.asymmetric(
										insertion: .move(edge: .bottom).combined(with: .opacity),
										removal: .opacity
									))
							}
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 8)
					}
					.onChange(of: viewModel.messages.count) { _, _ in
						if let last = viewModel.messages.last {
							withAnimation(.easeInOut(duration: 0.3)) {
								proxy.scrollTo(last.id, anchor: .bottom)
							}
						}
					}
				}

				// Modern Input bar
				VStack(spacing: 0) {
					Divider()
						.background(ColorTheme.primary.opacity(0.1))
					
					HStack(spacing: 12) {
						// Text input with modern styling
						HStack(spacing: 8) {
							TextField("Digite sua mensagem...", text: $viewModel.inputText, axis: .vertical)
								.lineLimit(1...4)
								.font(.body)
								.padding(.horizontal, 16)
								.padding(.vertical, 12)
								.background(
									RoundedRectangle(cornerRadius: 20)
										.fill(Color.gray.opacity(0.1))
								)
								.overlay(
									RoundedRectangle(cornerRadius: 20)
										.stroke(ColorTheme.primary.opacity(0.2), lineWidth: 1)
								)
						}
						
						// Send button with modern design
						Button(action: {
							withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
								viewModel.send()
							}
						}) {
							ZStack {
								Circle()
									.fill(
										LinearGradient(
											gradient: Gradient(colors: [ColorTheme.primary, ColorTheme.accent]),
											startPoint: .topLeading,
											endPoint: .bottomTrailing
										)
									)
									.frame(width: 44, height: 44)
								
								if viewModel.isSending {
									ProgressView()
										.progressViewStyle(CircularProgressViewStyle(tint: .white))
										.scaleEffect(0.8)
								} else {
									Image(systemName: "paperplane.fill")
										.font(.system(size: 18, weight: .semibold))
										.foregroundColor(.white)
								}
							}
							.shadow(color: ColorTheme.primary.opacity(0.3), radius: 8, x: 0, y: 4)
							.scaleEffect(viewModel.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.8 : 1.0)
						}
						.disabled(viewModel.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || viewModel.isSending)
						.animation(.spring(response: 0.3, dampingFraction: 0.7), value: viewModel.inputText.isEmpty)
					}
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
					.background(Color.white)
				}
			}
		}
		.navigationTitle(otherDisplayName)
		.navigationBarTitleDisplayMode(.inline)
		.fullScreenCover(isPresented: $showCallView) {
			if let callId = currentCallId {
				CallView(
					callId: callId,
					isInitiator: true,
					patientName: otherDisplayName
				)
			}
		}
		.toolbar {
			ToolbarItem(placement: .navigationBarTrailing) {
				Button(action: {
					initiateVideoCall()
				}) {
					Image(systemName: "video.fill")
						.foregroundColor(ColorTheme.primary)
				}
			}
		}
	}
	
	private func initiateVideoCall() {
		Task {
			do {
				// Determinar o ID do paciente baseado no contexto
				let patientId = viewModel.patientId
				let callId = try await callService.initiateCall(
					to: patientId,
					patientName: otherDisplayName
				)
				
				await MainActor.run {
					currentCallId = callId
					showCallView = true
				}
			} catch {
				print("Error initiating call: \(error)")
			}
		}
	}
}

private struct ModernMessageBubble: View {
	let message: ChatMessage
	let isMine: Bool
	let otherInitial: String

	var body: some View {
		HStack(alignment: .bottom, spacing: 8) {
			if isMine {
				Spacer(minLength: 60)
			} else {
				// Avatar for other person
				Circle()
					.fill(ColorTheme.primary.opacity(0.1))
					.frame(width: 32, height: 32)
					.overlay(
						Text(otherInitial)
							.font(.caption)
							.fontWeight(.semibold)
							.foregroundColor(ColorTheme.primary)
					)
			}
			
			VStack(alignment: isMine ? .trailing : .leading, spacing: 4) {
				// Message bubble
				HStack {
					if isMine { Spacer(minLength: 0) }
					
					Text(message.text)
						.font(.body)
						.padding(.horizontal, 16)
						.padding(.vertical, 12)
						.background(
							Group {
								if isMine {
									LinearGradient(
										gradient: Gradient(colors: [ColorTheme.primary, ColorTheme.accent]),
										startPoint: .topLeading,
										endPoint: .bottomTrailing
									)
								} else {
									LinearGradient(
										gradient: Gradient(colors: [Color.white, Color.gray.opacity(0.05)]),
										startPoint: .topLeading,
										endPoint: .bottomTrailing
									)
								}
							}
						)
						.foregroundColor(isMine ? .white : ColorTheme.textPrimary)
						.clipShape(
							RoundedRectangle(cornerRadius: 18)
						)
						.overlay(
							RoundedRectangle(cornerRadius: 18)
								.stroke(isMine ? Color.clear : Color.gray.opacity(0.2), lineWidth: 1)
						)
						.shadow(
							color: isMine ? ColorTheme.primary.opacity(0.3) : Color.gray.opacity(0.1),
							radius: isMine ? 8 : 4,
							x: 0,
							y: 2
						)
					
					if !isMine { Spacer(minLength: 0) }
				}
				
				// Timestamp
				HStack {
					if isMine { Spacer() }
					
					Text(message.createdAt, style: .time)
						.font(.caption2)
						.foregroundColor(ColorTheme.textSecondary)
					
					if isMine {
						// Read status indicator
						Image(systemName: "checkmark.circle.fill")
							.font(.caption2)
							.foregroundColor(ColorTheme.primary.opacity(0.6))
					}
					
					if !isMine { Spacer() }
				}
			}
			
			if !isMine {
				Spacer(minLength: 60)
			}
		}
		.padding(.horizontal, 4)
	}
}

