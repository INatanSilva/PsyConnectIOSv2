import SwiftUI

// MARK: - Modern Loading View
struct ModernLoadingView: View {
    @State private var isAnimating = false
    @State private var rotationAngle: Double = 0
    
    let message: String
    let showBackground: Bool
    
    init(message: String = "Carregando...", showBackground: Bool = true) {
        self.message = message
        self.showBackground = showBackground
    }
    
    var body: some View {
        ZStack {
            if showBackground {
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                    .onTapGesture { } // Prevent tap through
            }
            
            VStack(spacing: 20) {
                // Animated loading indicator
                ZStack {
                    // Outer ring
                    Circle()
                        .stroke(ColorTheme.primary.opacity(0.2), lineWidth: 4)
                        .frame(width: 60, height: 60)
                    
                    // Animated ring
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
                        .frame(width: 60, height: 60)
                        .rotationEffect(.degrees(rotationAngle))
                        .animation(
                            Animation.linear(duration: 1.0).repeatForever(autoreverses: false),
                            value: rotationAngle
                        )
                    
                    // Center dot
                    Circle()
                        .fill(ColorTheme.accent)
                        .frame(width: 8, height: 8)
                        .scaleEffect(isAnimating ? 1.2 : 0.8)
                        .animation(
                            Animation.easeInOut(duration: 0.8).repeatForever(autoreverses: true),
                            value: isAnimating
                        )
                }
                
                // Loading text
                Text(message)
                    .font(.headline)
                    .fontWeight(.medium)
                    .foregroundColor(.white)
                    .opacity(isAnimating ? 1.0 : 0.7)
                    .animation(
                        Animation.easeInOut(duration: 1.0).repeatForever(autoreverses: true),
                        value: isAnimating
                    )
            }
            .padding(40)
            .background(
                RoundedRectangle(cornerRadius: 20)
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color.black.opacity(0.8),
                                Color.black.opacity(0.6)
                            ]),
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 20)
                            .stroke(Color.white.opacity(0.1), lineWidth: 1)
                    )
            )
            .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
        }
        .onAppear {
            isAnimating = true
            rotationAngle = 360
        }
    }
}

// MARK: - Inline Loading View
struct InlineLoadingView: View {
    @State private var isAnimating = false
    
    let size: CGFloat
    let color: Color
    
    init(size: CGFloat = 20, color: Color = ColorTheme.primary) {
        self.size = size
        self.color = color
    }
    
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<3) { index in
                Circle()
                    .fill(color)
                    .frame(width: size * 0.3, height: size * 0.3)
                    .scaleEffect(isAnimating ? 1.0 : 0.5)
                    .animation(
                        Animation.easeInOut(duration: 0.6)
                            .repeatForever()
                            .delay(Double(index) * 0.2),
                        value: isAnimating
                    )
            }
        }
        .onAppear {
            isAnimating = true
        }
    }
}

// MARK: - Shimmer Loading View
struct ShimmerLoadingView: View {
    @State private var isAnimating = false
    
    let width: CGFloat
    let height: CGFloat
    let cornerRadius: CGFloat
    
    init(width: CGFloat = 200, height: CGFloat = 20, cornerRadius: CGFloat = 10) {
        self.width = width
        self.height = height
        self.cornerRadius = cornerRadius
    }
    
    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius)
            .fill(Color.gray.opacity(0.3))
            .frame(width: width, height: height)
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [
                                Color.clear,
                                Color.white.opacity(0.4),
                                Color.clear
                            ]),
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .offset(x: isAnimating ? width : -width)
                    .animation(
                        Animation.linear(duration: 1.5).repeatForever(autoreverses: false),
                        value: isAnimating
                    )
            )
            .clipped()
            .onAppear {
                isAnimating = true
            }
    }
}

// MARK: - Pulse Loading View
struct PulseLoadingView: View {
    @State private var isPulsing = false
    
    let content: AnyView
    
    init<Content: View>(@ViewBuilder content: () -> Content) {
        self.content = AnyView(content())
    }
    
    var body: some View {
        content
            .opacity(isPulsing ? 0.5 : 1.0)
            .scaleEffect(isPulsing ? 0.98 : 1.0)
            .animation(
                Animation.easeInOut(duration: 1.0).repeatForever(autoreverses: true),
                value: isPulsing
            )
            .onAppear {
                isPulsing = true
            }
    }
}

// MARK: - Loading Button
struct LoadingButton: View {
    let title: String
    let isLoading: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: {
            if !isLoading {
                action()
            }
        }) {
            HStack(spacing: 12) {
                if isLoading {
                    InlineLoadingView(size: 16, color: .white)
                } else {
                    Text(title)
                        .font(.headline)
                        .fontWeight(.semibold)
                }
            }
            .foregroundColor(.white)
            .frame(height: 50)
            .frame(maxWidth: .infinity)
            .background(
                LinearGradient(
                    gradient: Gradient(colors: [
                        isLoading ? ColorTheme.primary.opacity(0.7) : ColorTheme.primary,
                        isLoading ? ColorTheme.accent.opacity(0.7) : ColorTheme.accent
                    ]),
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 25))
            .shadow(
                color: ColorTheme.primary.opacity(0.3),
                radius: isLoading ? 5 : 10,
                x: 0,
                y: isLoading ? 2 : 5
            )
            .scaleEffect(isLoading ? 0.98 : 1.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: isLoading)
        }
        .disabled(isLoading)
    }
}

// MARK: - Loading Card
struct LoadingCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                ShimmerLoadingView(width: 40, height: 40, cornerRadius: 20)
                VStack(alignment: .leading, spacing: 4) {
                    ShimmerLoadingView(width: 120, height: 16, cornerRadius: 8)
                    ShimmerLoadingView(width: 80, height: 12, cornerRadius: 6)
                }
                Spacer()
            }
            
            ShimmerLoadingView(width: .infinity, height: 14, cornerRadius: 7)
            ShimmerLoadingView(width: 200, height: 14, cornerRadius: 7)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.gray.opacity(0.1))
        )
    }
}