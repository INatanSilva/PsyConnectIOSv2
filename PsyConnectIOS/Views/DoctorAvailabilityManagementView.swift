import SwiftUI
import FirebaseFirestore

struct DoctorAvailabilityManagementView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var availabilityService = DoctorAvailabilityService()
    @State private var availabilities: [DoctorAvailability] = []
    @State private var isLoading = true
    @State private var errorMessage = ""
    @State private var showingAlert = false
    @State private var selectedDay: Int? = nil
    @State private var showEditSheet = false
    
    let doctorId: String
    
    private let daysOfWeek = [
        (2, "Segunda-feira"),  // iOS Calendar weekday 2
        (3, "Terça-feira"),    // iOS Calendar weekday 3
        (4, "Quarta-feira"),   // iOS Calendar weekday 4
        (5, "Quinta-feira"),   // iOS Calendar weekday 5
        (6, "Sexta-feira"),    // iOS Calendar weekday 6
        (7, "Sábado"),         // iOS Calendar weekday 7
        (1, "Domingo")         // iOS Calendar weekday 1
    ]
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // Header
                VStack(spacing: 16) {
                    Text("Gerenciar Disponibilidade")
                        .font(.title2)
                        .fontWeight(.bold)
                        .foregroundColor(ColorTheme.textPrimary)
                    
                    Text("Configure seus horários de atendimento para cada dia da semana")
                        .font(.subheadline)
                        .foregroundColor(ColorTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .padding()
                .background(ColorTheme.secondary)
                
                if isLoading {
                    Spacer()
                    ProgressView("Carregando disponibilidades...")
                        .foregroundColor(ColorTheme.textSecondary)
                    Spacer()
                } else {
                    ScrollView {
                        LazyVStack(spacing: 16) {
                            ForEach(daysOfWeek, id: \.0) { dayNumber, dayName in
                                DayAvailabilityCard(
                                    dayNumber: dayNumber,
                                    dayName: dayName,
                                    availability: availabilities.first { $0.dayOfWeek == dayNumber },
                                    onToggle: { isActive in
                                        toggleDayAvailability(dayNumber: dayNumber, isActive: isActive)
                                    },
                                    onEdit: {
                                        selectedDay = dayNumber
                                        showEditSheet = true
                                    }
                                )
                            }
                        }
                        .padding()
                    }
                }
            }
            .navigationBarHidden(true)
            .background(ColorTheme.background)
            .onAppear {
                loadAvailabilities()
            }
            .alert("Erro", isPresented: $showingAlert) {
                Button("OK") { }
            } message: {
                Text(errorMessage)
            }
            .sheet(isPresented: $showEditSheet) {
                if let selectedDay = selectedDay {
                    DayAvailabilityEditView(
                        dayNumber: selectedDay,
                        dayName: daysOfWeek.first { $0.0 == selectedDay }?.1 ?? "",
                        doctorId: doctorId,
                        availability: availabilities.first { $0.dayOfWeek == selectedDay },
                        onSave: { updatedAvailability in
                            updateAvailability(updatedAvailability)
                            showEditSheet = false
                            self.selectedDay = nil
                        },
                        onCancel: {
                            showEditSheet = false
                            self.selectedDay = nil
                        }
                    )
                }
            }
        }
    }
    
    private func loadAvailabilities() {
        isLoading = true
        Task {
            do {
                let loadedAvailabilities = try await availabilityService.getDoctorAvailabilitiesPublic(doctorId: doctorId)
                await MainActor.run {
                    self.availabilities = loadedAvailabilities
                    self.isLoading = false
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = "Erro ao carregar disponibilidades: \(error.localizedDescription)"
                    self.showingAlert = true
                    self.isLoading = false
                }
            }
        }
    }
    
    private func toggleDayAvailability(dayNumber: Int, isActive: Bool) {
        Task {
            do {
                if let existingAvailability = availabilities.first(where: { $0.dayOfWeek == dayNumber }) {
                    var updatedAvailability = existingAvailability
                    updatedAvailability.isActive = isActive
                    try await availabilityService.updateAvailability(updatedAvailability)
                    await MainActor.run {
                        if let index = availabilities.firstIndex(where: { $0.dayOfWeek == dayNumber }) {
                            availabilities[index].isActive = isActive
                        }
                    }
                } else if isActive {
                    // Criar nova disponibilidade com horários padrão
                    let newAvailability = DoctorAvailability(
                        id: UUID().uuidString,
                        doctorId: doctorId,
                        dayOfWeek: dayNumber,
                        startTime: "09:00",
                        endTime: "17:00",
                        isActive: true,
                        consultationDuration: 60,
                        breakBetweenConsultations: 0
                    )
                    try await availabilityService.createAvailability(newAvailability)
                    await MainActor.run {
                        availabilities.append(newAvailability)
                    }
                }
            } catch {
                await MainActor.run {
                    errorMessage = "Erro ao atualizar disponibilidade: \(error.localizedDescription)"
                    showingAlert = true
                }
            }
        }
    }
    
    private func updateAvailability(_ availability: DoctorAvailability) {
        if let index = availabilities.firstIndex(where: { $0.id == availability.id }) {
            availabilities[index] = availability
        } else {
            availabilities.append(availability)
        }
    }
}



struct DayAvailabilityCard: View {
    let dayNumber: Int
    let dayName: String
    let availability: DoctorAvailability?
    let onToggle: (Bool) -> Void
    let onEdit: () -> Void
    
    var body: some View {
        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(dayName)
                        .font(.headline)
                        .foregroundColor(ColorTheme.textPrimary)
                    
                    if let availability = availability, availability.isActive {
                        Text("\(availability.startTime) - \(availability.endTime)")
                            .font(.subheadline)
                            .foregroundColor(ColorTheme.textSecondary)
                        
                        Text("Consultas de \(availability.consultationDuration)min")
                            .font(.caption)
                            .foregroundColor(ColorTheme.textSecondary)
                    } else {
                        Text("Indisponível")
                            .font(.subheadline)
                            .foregroundColor(.gray)
                    }
                }
                
                Spacer()
                
                VStack(spacing: 8) {
                    Toggle("", isOn: Binding(
                        get: { availability?.isActive ?? false },
                        set: onToggle
                    ))
                    .labelsHidden()
                    
                    if availability?.isActive == true {
                        Button("Editar") {
                            onEdit()
                        }
                        .font(.caption)
                        .foregroundColor(ColorTheme.primary)
                    }
                }
            }
        }
        .padding()
        .background(Color.white)
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 1)
    }
}

struct DayAvailabilityEditView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var availabilityService = DoctorAvailabilityService()
    
    let dayNumber: Int
    let dayName: String
    let doctorId: String
    let availability: DoctorAvailability?
    let onSave: (DoctorAvailability) -> Void
    let onCancel: (() -> Void)?
    
    @State private var startTime = "09:00"
    @State private var endTime = "17:00"
    @State private var consultationDuration = 60
    @State private var breakBetweenConsultations = 0
    @State private var isActive = true
    @State private var isSaving = false
    @State private var errorMessage = ""
    @State private var showingAlert = false
    
    private let timeOptions = stride(from: 0, through: 23, by: 1).flatMap { hour in
        [0, 30].map { minute in
            String(format: "%02d:%02d", hour, minute)
        }
    }
    
    private let durationOptions = [30, 45, 60, 90, 120]
    private let breakOptions = [0, 15, 30, 45, 60]
    
    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Configurações do \(dayName)")) {
                    Toggle("Disponível", isOn: $isActive)
                    
                    if isActive {
                        HStack {
                            Text("Início")
                            Spacer()
                            Picker("Horário de Início", selection: $startTime) {
                                ForEach(timeOptions, id: \.self) { time in
                                    Text(time).tag(time)
                                }
                            }
                            .pickerStyle(MenuPickerStyle())
                        }
                        
                        HStack {
                            Text("Fim")
                            Spacer()
                            Picker("Horário de Fim", selection: $endTime) {
                                ForEach(timeOptions, id: \.self) { time in
                                    Text(time).tag(time)
                                }
                            }
                            .pickerStyle(MenuPickerStyle())
                        }
                        
                        HStack {
                            Text("Duração da Consulta")
                            Spacer()
                            Picker("Duração", selection: $consultationDuration) {
                                ForEach(durationOptions, id: \.self) { duration in
                                    Text("\(duration) min").tag(duration)
                                }
                            }
                            .pickerStyle(MenuPickerStyle())
                        }
                        
                        HStack {
                            Text("Intervalo entre Consultas")
                            Spacer()
                            Picker("Intervalo", selection: $breakBetweenConsultations) {
                                ForEach(breakOptions, id: \.self) { breakTime in
                                    Text("\(breakTime) min").tag(breakTime)
                                }
                            }
                            .pickerStyle(MenuPickerStyle())
                        }
                    }
                }
                
                if isActive {
                    Section(header: Text("Prévia dos Horários")) {
                        let timeSlots = generatePreviewTimeSlots()
                        if timeSlots.isEmpty {
                            Text("Nenhum horário disponível com as configurações atuais")
                                .foregroundColor(.gray)
                        } else {
                            ForEach(timeSlots, id: \.self) { slot in
                                Text(slot)
                                    .font(.caption)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Editar \(dayName)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancelar") {
                        onCancel?()
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Salvar") {
                        saveAvailability()
                    }
                    .disabled(isSaving)
                }
            }
            .onAppear {
                loadCurrentValues()
            }
            .alert("Erro", isPresented: $showingAlert) {
                Button("OK") { }
            } message: {
                Text(errorMessage)
            }
        }
    }
    
    private func loadCurrentValues() {
        if let availability = availability {
            startTime = availability.startTime
            endTime = availability.endTime
            consultationDuration = availability.consultationDuration
            breakBetweenConsultations = availability.breakBetweenConsultations
            isActive = availability.isActive
        }
    }
    
    private func generatePreviewTimeSlots() -> [String] {
        guard isActive, startTime < endTime else { return [] }
        
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        
        guard let startDate = formatter.date(from: startTime),
              let endDate = formatter.date(from: endTime) else { return [] }
        
        var slots: [String] = []
        var currentTime = startDate
        
        while currentTime.addingTimeInterval(TimeInterval(consultationDuration * 60)) <= endDate {
            let slotStart = formatter.string(from: currentTime)
            let slotEnd = formatter.string(from: currentTime.addingTimeInterval(TimeInterval(consultationDuration * 60)))
            slots.append("\(slotStart) - \(slotEnd)")
            
            currentTime = currentTime.addingTimeInterval(TimeInterval((consultationDuration + breakBetweenConsultations) * 60))
        }
        
        return slots
    }
    
    private func saveAvailability() {
        guard startTime < endTime else {
            errorMessage = "O horário de início deve ser anterior ao horário de fim"
            showingAlert = true
            return
        }
        
        isSaving = true
        
        Task {
            do {
                let updatedAvailability: DoctorAvailability
                
                if let existingAvailability = availability {
                    updatedAvailability = DoctorAvailability(
                        id: existingAvailability.id,
                        doctorId: doctorId,
                        dayOfWeek: dayNumber,
                        startTime: startTime,
                        endTime: endTime,
                        isActive: isActive,
                        consultationDuration: consultationDuration,
                        breakBetweenConsultations: breakBetweenConsultations
                    )
                    try await availabilityService.updateAvailability(updatedAvailability)
                } else {
                    updatedAvailability = DoctorAvailability(
                        id: UUID().uuidString,
                        doctorId: doctorId,
                        dayOfWeek: dayNumber,
                        startTime: startTime,
                        endTime: endTime,
                        isActive: isActive,
                        consultationDuration: consultationDuration,
                        breakBetweenConsultations: breakBetweenConsultations
                    )
                    try await availabilityService.createAvailability(updatedAvailability)
                }
                
                await MainActor.run {
                    onSave(updatedAvailability)
                    dismiss()
                }
            } catch {
                await MainActor.run {
                    errorMessage = "Erro ao salvar: \(error.localizedDescription)"
                    showingAlert = true
                    isSaving = false
                }
            }
        }
    }
}

#Preview {
    DoctorAvailabilityManagementView(doctorId: "sample-doctor-id")
}