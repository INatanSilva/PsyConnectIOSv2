import SwiftUI

// MARK: - Custom Text Field
struct CustomTextField: View {
    let placeholder: String
    @Binding var text: String
    let keyboardType: UIKeyboardType
    let isSecure: Bool
    let icon: String?
    
    @FocusState private var isFocused: Bool
    
    init(placeholder: String, text: Binding<String>, keyboardType: UIKeyboardType = .default, isSecure: Bool = false, icon: String? = nil) {
        self.placeholder = placeholder
        self._text = text
        self.keyboardType = keyboardType
        self.isSecure = isSecure
        self.icon = icon
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                if let icon = icon {
                    Image(systemName: icon)
                        .foregroundColor(ColorTheme.textSecondary)
                        .frame(width: 20)
                }
                
                if isSecure {
                    SecureField(placeholder, text: $text)
                        .focused($isFocused)
                        .font(.system(size: 16))
                        .textFieldStyle(PlainTextFieldStyle())
                        .foregroundColor(ColorTheme.textPrimary)
                } else {
                    TextField(placeholder, text: $text)
                        .focused($isFocused)
                        .font(.system(size: 16))
                        .keyboardType(keyboardType)
                        .autocapitalization(.none)
                        .textFieldStyle(PlainTextFieldStyle())
                        .foregroundColor(ColorTheme.textPrimary)
                }
            }
            .padding(.horizontal, icon != nil ? 12 : 16)
            .padding(.vertical, 16)
            .background(icon != nil ? ColorTheme.secondary : Color.white)
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(
                        isFocused ? ColorTheme.primary : ColorTheme.textSecondary.opacity(0.3),
                        lineWidth: isFocused ? 2 : 1
                    )
            )
            .shadow(color: isFocused ? ColorTheme.primary.opacity(0.1) : Color.clear, radius: 8, x: 0, y: 2)
            .animation(.easeInOut(duration: 0.2), value: isFocused)
        }
    }
}

// MARK: - Custom Secure Field (Legacy support)
struct CustomSecureField: View {
    let placeholder: String
    @Binding var text: String
    let icon: String
    
    init(placeholder: String, text: Binding<String>, icon: String) {
        self.placeholder = placeholder
        self._text = text
        self.icon = icon
    }
    
    var body: some View {
        CustomTextField(
            placeholder: placeholder,
            text: $text,
            keyboardType: .default,
            isSecure: true,
            icon: icon
        )
    }
}