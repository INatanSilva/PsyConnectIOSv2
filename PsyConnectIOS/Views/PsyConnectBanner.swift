import SwiftUI

struct PsyConnectBanner: View {
    let onFindHelp: (() -> Void)?

    init(onFindHelp: (() -> Void)? = nil) {
        self.onFindHelp = onFindHelp
    }

    var body: some View {
        ZStack {
            // Background
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white)
                .shadow(color: Color.purple.opacity(0.1), radius: 8, x: 0, y: 2)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.gray.opacity(0.1), lineWidth: 1)
                )
            
            // Decorative elements
            VStack {
                HStack {
                    Spacer()
                    VStack(spacing: 10) {
                        Circle()
                            .fill(Color.gray.opacity(0.1))
                            .frame(width: 30, height: 30)
                        
                        Circle()
                            .fill(Color.purple.opacity(0.2))
                            .frame(width: 20, height: 20)
                    }
                    .padding(.trailing, 30)
                    .padding(.top, 20)
                }
                Spacer()
            }
            
            // Heart icon
            VStack {
                HStack {
                    Spacer()
                    Image(systemName: "heart.fill")
                        .foregroundColor(.purple)
                        .font(.title2)
                        .opacity(0.6)
                        .padding(.trailing, 40)
                        .padding(.top, 30)
                }
                Spacer()
            }
            
            // Main content
            VStack(alignment: .leading, spacing: 3) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Sua saúde mental importa")
                        .font(.title2)
                        .fontWeight(.semibold)
                        .foregroundColor(.primary)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Conecte-se com profissionais qualificados")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                        
                        Text("que realmente se importam com você")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
                
                // CTA Button
                Button(action: {
                    onFindHelp?()

                }) {
                    Text("Encontrar ajuda")
                        .font(.body)
                        .fontWeight(.medium)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            LinearGradient(
                                colors: [Color.purple, Color.purple.opacity(0.8)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .cornerRadius(20)
                }
                .frame(maxWidth: 180)
                
                // Divider
                Rectangle()
                    .fill(Color.gray.opacity(0.2))
                    .frame(height: 1)
                    .padding(.vertical, 8)
                
                // Stats
                HStack(spacing: 32) {
                    StatView(number: "500+", label: "Psicólogos")
                    StatView(number: "24/7", label: "Disponível")
                    StatView(number: "98%", label: "Satisfação")
                    
                    Spacer()
                }
            }
            .padding(24)
        }
        .frame(height: 200)
    }
}

struct StatView: View {
    let number: String
    let label: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(number)
                .font(.headline)
                .fontWeight(.semibold)
                .foregroundColor(.purple)
            
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
}

struct PsyConnectBanner_Previews: PreviewProvider {
    static var previews: some View {
        VStack {
            PsyConnectBanner()
                .padding()
            
            Spacer()
        }
        .background(Color(.systemGroupedBackground))
        .previewLayout(.sizeThatFits)
    }
}


