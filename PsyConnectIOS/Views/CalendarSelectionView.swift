import SwiftUI
import Foundation

struct CalendarSelectionView: View {
    let doctor: Doctor
    @StateObject private var availabilityService = DoctorAvailabilityService()
    @Environment(\.dismiss) private var dismiss
    
    @State private var selectedDate: Date = Date()
    @State private var selectedTimeSlot: TimeSlot?
    @State private var availableTimeSlots: [TimeSlot] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var showingPayment = false
    @State private var doctorAvailabilities: [DoctorAvailability] = []
    
    let onTimeSlotSelected: (Date, Date) -> Void
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Header
                VStack(spacing: 12) {
                    HStack {
                        AsyncImage(url: URL(string: doctor.profileImageURL ?? "")) { image in
                            image
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                        } placeholder: {
                            Image(systemName: "person.circle.fill")
                                .foregroundColor(.blue)
                        }
                        .frame(width: 60, height: 60)
                        .clipShape(Circle())
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text(doctor.name)
                                .font(.title2)
                                .fontWeight(.bold)
                            
                            Text(doctor.specialty)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            
                            if let price = doctor.priceEurCents {
                                Text(formatPrice(priceInCents: price))
                                    .font(.headline)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.blue)
                            }
                        }
                        
                        Spacer()
                    }
                    .padding(.horizontal)
                    
                    Text("Selecione a data e horário da sua consulta")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
                .padding(.vertical)
                .background(Color(.systemGray6))
                
                ScrollView {
                    VStack(spacing: 20) {
                        // Calendar Section
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Escolha a Data")
                                .font(.headline)
                                .fontWeight(.semibold)
                                .padding(.horizontal)
                            
                            CalendarView(
                                selectedDate: $selectedDate,
                                availableDates: getAvailableDates(),
                                unavailableDates: getUnavailableDates()
                            )
                            .onChange(of: selectedDate) { newDate in
                                Task {
                                    await loadTimeSlots(for: newDate)
                                }
                            }
                        }
                        
                        // Time Slots Section
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Horários Disponíveis")
                                .font(.headline)
                                .fontWeight(.semibold)
                                .padding(.horizontal)
                            
                            if isLoading {
                                HStack {
                                    Spacer()
                                    ProgressView()
                                        .padding()
                                    Spacer()
                                }
                            } else if availableTimeSlots.isEmpty {
                                VStack(spacing: 8) {
                                    Image(systemName: "calendar.badge.exclamationmark")
                                        .font(.system(size: 30))
                                        .foregroundColor(.orange)
                                    
                                    Text("Nenhum horário disponível")
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                    
                                    Text("Selecione outra data ou tente mais tarde")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                        .multilineTextAlignment(.center)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 32)
                                .background(Color(.systemGray6))
                                .cornerRadius(12)
                                .padding(.horizontal)
                            } else {
                                LazyVGrid(columns: [
                                    GridItem(.flexible()),
                                    GridItem(.flexible()),
                                    GridItem(.flexible())
                                ], spacing: 12) {
                                    ForEach(availableTimeSlots) { timeSlot in
                                        TimeSlotButton(
                                            timeSlot: timeSlot,
                                            isSelected: selectedTimeSlot?.id == timeSlot.id
                                        ) {
                                            selectedTimeSlot = timeSlot
                                        }
                                    }
                                }
                                .padding(.horizontal)
                            }
                        }
                        
                        Spacer(minLength: 100)
                    }
                }
                
                // Bottom Action Button
                VStack(spacing: 12) {
                    if let errorMessage = errorMessage {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundColor(.red)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                    
                    Button(action: {
                        if let timeSlot = selectedTimeSlot {
                            onTimeSlotSelected(timeSlot.startTime, timeSlot.endTime)
                            dismiss()
                        }
                    }) {
                        HStack {
                            Spacer()
                            Text("Confirmar e Pagar")
                                .font(.headline)
                                .fontWeight(.semibold)
                            Spacer()
                        }
                        .padding()
                        .background(selectedTimeSlot != nil ? Color.blue : Color.gray)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                    }
                    .disabled(selectedTimeSlot == nil)
                    .padding(.horizontal)
                }
                .padding(.bottom)
                .background(Color(.systemBackground))
                .shadow(color: .black.opacity(0.1), radius: 5, x: 0, y: -2)
            }
            .navigationTitle("Agendar Consulta")
            .navigationBarTitleDisplayMode(.inline)
            .navigationBarBackButtonHidden(true)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancelar") {
                        dismiss()
                    }
                }
            }
        }
        .task {
            await loadDoctorAvailabilities()
            await loadTimeSlots(for: selectedDate)
        }
    }
    
    // MARK: - Helper Methods
    
    private func loadDoctorAvailabilities() async {
        do {
            let availabilities = try await availabilityService.getDoctorAvailabilitiesPublic(doctorId: doctor.id)
            await MainActor.run {
                self.doctorAvailabilities = availabilities
            }
        } catch {
            await MainActor.run {
                self.errorMessage = "Erro ao carregar disponibilidades: \(error.localizedDescription)"
            }
        }
    }
    
    private func loadTimeSlots(for date: Date) async {
        isLoading = true
        errorMessage = nil
        
        do {
            let slots = try await availabilityService.getAvailableTimeSlots(
                for: doctor.id,
                date: date
            )
            
            await MainActor.run {
                self.availableTimeSlots = slots
                self.selectedTimeSlot = nil
                self.isLoading = false
            }
        } catch {
            await MainActor.run {
                self.errorMessage = "Erro ao carregar horários: \(error.localizedDescription)"
                self.availableTimeSlots = []
                self.selectedTimeSlot = nil
                self.isLoading = false
            }
        }
    }
    
    private func getAvailableDates() -> Set<Date> {
        let calendar = PortugalDateUtils.portugalCalendar
        var availableDates: Set<Date> = []
        
        // Obter os dias da semana que o doutor tem disponibilidade
        let availableWeekdays = Set(doctorAvailabilities.map { $0.dayOfWeek })
        
        for i in 0..<30 {
            if let date = calendar.date(byAdding: .day, value: i, to: Date()) {
                let weekday = calendar.component(.weekday, from: date)
                
                // Só inclui o dia se o doutor tem disponibilidade nesse dia da semana
                if availableWeekdays.contains(weekday) {
                    availableDates.insert(calendar.startOfDay(for: date))
                }
            }
        }
        
        return availableDates
    }
    
    private func getUnavailableDates() -> Set<Date> {
        let calendar = PortugalDateUtils.portugalCalendar
        var unavailableDates: Set<Date> = []
        
        // Obter os dias da semana que o doutor tem disponibilidade
        let availableWeekdays = Set(doctorAvailabilities.map { $0.dayOfWeek })
        
        for i in 0..<30 {
            if let date = calendar.date(byAdding: .day, value: i, to: Date()) {
                let weekday = calendar.component(.weekday, from: date)
                
                // Inclui o dia se o doutor NÃO tem disponibilidade nesse dia da semana
                // e não é um dia no passado
                if !availableWeekdays.contains(weekday) && !calendar.isDateInToday(date) && date > Date() {
                    unavailableDates.insert(calendar.startOfDay(for: date))
                }
            }
        }
        
        return unavailableDates
    }
    
    private func formatPrice(priceInCents: Int) -> String {
        let price = Double(priceInCents) / 100.0
        return String(format: "€%.2f", price)
    }
}

// MARK: - Calendar View Component

struct CalendarView: View {
    @Binding var selectedDate: Date
    let availableDates: Set<Date>
    let unavailableDates: Set<Date>
    
    @State private var currentMonth = Date()
    
    private let calendar = PortugalDateUtils.portugalCalendar
    private let dateFormatter = PortugalDateUtils.monthYearFormatter
    
    var body: some View {
        VStack(spacing: 16) {
            // Month Navigation
            HStack {
                Button(action: previousMonth) {
                    Image(systemName: "chevron.left")
                        .font(.title2)
                        .foregroundColor(.blue)
                }
                
                Spacer()
                
                Text(dateFormatter.string(from: currentMonth))
                    .font(.title2)
                    .fontWeight(.semibold)
                
                Spacer()
                
                Button(action: nextMonth) {
                    Image(systemName: "chevron.right")
                        .font(.title2)
                        .foregroundColor(.blue)
                }
            }
            .padding(.horizontal)
            
            // Days of Week Header
            HStack {
                ForEach(["Dom", "Seg", "Ter", "Qua", "Qui", "Sex", "Sáb"], id: \.self) { day in
                    Text(day)
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal)
            
            // Calendar Grid
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 8) {
                ForEach(getDaysInMonth(), id: \.self) { date in
                    if let date = date {
                        DayButton(
                            date: date,
                            isSelected: calendar.isDate(date, inSameDayAs: selectedDate),
                            isAvailable: availableDates.contains(calendar.startOfDay(for: date)),
                            isUnavailable: unavailableDates.contains(calendar.startOfDay(for: date)),
                            isToday: calendar.isDateInToday(date)
                        ) {
                            selectedDate = date
                        }
                    } else {
                        Color.clear
                            .frame(height: 40)
                    }
                }
            }
            .padding(.horizontal)
        }
        .padding(.vertical)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.1), radius: 2)
        .padding(.horizontal)
    }
    
    private func previousMonth() {
        withAnimation {
            currentMonth = calendar.date(byAdding: .month, value: -1, to: currentMonth) ?? currentMonth
        }
    }
    
    private func nextMonth() {
        withAnimation {
            currentMonth = calendar.date(byAdding: .month, value: 1, to: currentMonth) ?? currentMonth
        }
    }
    
    private func getDaysInMonth() -> [Date?] {
        let startOfMonth = calendar.dateInterval(of: .month, for: currentMonth)?.start ?? currentMonth
        let range = calendar.range(of: .day, in: .month, for: currentMonth) ?? 1..<32
        
        let firstWeekday = calendar.component(.weekday, from: startOfMonth)
        let numberOfDays = range.count
        
        var days: [Date?] = []
        
        // Add empty cells for days before the first day of the month
        for _ in 1..<firstWeekday {
            days.append(nil)
        }
        
        // Add days of the month
        for day in range {
            if let date = calendar.date(byAdding: .day, value: day - 1, to: startOfMonth) {
                days.append(date)
            }
        }
        
        return days
    }
}

// MARK: - Day Button Component

struct DayButton: View {
    let date: Date
    let isSelected: Bool
    let isAvailable: Bool
    let isUnavailable: Bool
    let isToday: Bool
    let action: () -> Void
    
    private let calendar = PortugalDateUtils.portugalCalendar
    
    var body: some View {
        Button(action: action) {
            Text("\(calendar.component(.day, from: date))")
                .font(.system(size: 16, weight: isSelected ? .bold : .medium))
                .foregroundColor(textColor)
                .frame(width: 40, height: 40)
                .background(backgroundColor)
                .cornerRadius(8)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(borderColor, lineWidth: isToday ? 2 : 0)
                )
        }
        .disabled(!isAvailable || isUnavailable)
    }
    
    private var textColor: Color {
        if isUnavailable {
            return .white
        } else if !isAvailable {
            return .gray
        } else if isSelected {
            return .white
        } else {
            return .primary
        }
    }
    
    private var backgroundColor: Color {
        if isUnavailable {
            return .red
        } else if isSelected {
            return .blue
        } else if isAvailable {
            return Color(.systemGray6)
        } else {
            return Color.clear
        }
    }
    
    private var borderColor: Color {
        return isToday ? .blue : .clear
    }
}

// MARK: - Time Slot Button Component

struct TimeSlotButton: View {
    let timeSlot: TimeSlot
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text(timeSlot.timeString)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(isSelected ? .white : .primary)
                
                Text("Disponível")
                    .font(.caption)
                    .foregroundColor(isSelected ? .white.opacity(0.8) : .secondary)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
            .background(isSelected ? Color.blue : Color(.systemGray6))
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.blue.opacity(0.3), lineWidth: isSelected ? 0 : 1)
            )
        }
    }
}

// MARK: - Preview

#Preview {
    CalendarSelectionView(
        doctor: Doctor(
            id: "1",
            name: "Dr. João Silva",
            specialty: "Psicologia Clínica",
            isOnline: true,
            profileImageURL: nil,
            priceEurCents: 5000,
            isPromoted: false,
            promotionExpiresAt: nil
        )
    ) { startTime, endTime in
        print("Selected time: \(startTime) - \(endTime)")
    }
}