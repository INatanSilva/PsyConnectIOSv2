import SwiftUI
import FirebaseAuth

struct ChatView: View {
	@StateObject private var viewModel: ChatViewModel
	let otherDisplayName: String

	init(doctorId: String, patientId: String, appointmentId: String? = nil, doctorName: String? = nil, patientName: String? = nil, otherDisplayName: String) {
		_viewModel = StateObject(wrappedValue: ChatViewModel(doctorId: doctorId, patientId: patientId, appointmentId: appointmentId, doctorName: doctorName, patientName: patientName))
		self.otherDisplayName = otherDisplayName
	}

	var body: some View {
		VStack(spacing: 0) {
			// Messages list
			ScrollViewReader { proxy in
				ScrollView {
					LazyVStack(alignment: .leading, spacing: 10) {
						ForEach(viewModel.messages) { message in
							MessageBubble(message: message, isMine: viewModel.isMine(message))
								.id(message.id)
						}
					}
					.padding(.horizontal)
				}
				.onChange(of: viewModel.messages.count) { _, _ in
					if let last = viewModel.messages.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
				}
			}

			// Input bar
			HStack(spacing: 8) {
				TextField("Mensagem", text: $viewModel.inputText)
					.textFieldStyle(RoundedBorderTextFieldStyle())
				Button(action: { viewModel.send() }) {
					if viewModel.isSending { ProgressView() } else { Image(systemName: "paperplane.fill") }
				}
				.disabled(viewModel.inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || viewModel.isSending)
			}
			.padding()
		}
		.navigationTitle(otherDisplayName)
		.navigationBarTitleDisplayMode(.inline)
	}
}

private struct MessageBubble: View {
	let message: ChatMessage
	let isMine: Bool

	var body: some View {
		HStack {
			if isMine { Spacer() }
			VStack(alignment: .leading, spacing: 4) {
				Text(message.text)
					.padding(10)
					.background(isMine ? Color.blue : Color.gray.opacity(0.2))
					.foregroundColor(isMine ? .white : .primary)
					.cornerRadius(12)
				Text(message.createdAt, style: .time)
					.font(.caption2)
					.foregroundColor(.secondary)
			}
			if !isMine { Spacer() }
		}
	}
}

