import Foundation
import FirebaseFirestore
import Combine

class DoctorAvailabilityService: ObservableObject {
    
    // MARK: - Properties
    
    private let db = Firestore.firestore()
    @Published var availabilities: [DoctorAvailability] = []
    @Published var timeSlots: [TimeSlot] = []
    @Published var calendarEvents: [CalendarEvent] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    
    private var cancellables = Set<AnyCancellable>()
    private var availabilityListener: ListenerRegistration?
    private var eventsListener: ListenerRegistration?
    
    // MARK: - Initialization
    
    init() {
        setupListeners()
    }
    
    deinit {
        removeListeners()
    }
    
    // MARK: - Public Methods
    
    // MARK: Doctor Availability Management
    
    func createAvailability(_ availability: DoctorAvailability) async throws {
        await MainActor.run {
            isLoading = true
        }
        
        defer {
            Task { @MainActor in
                isLoading = false
            }
        }
        
        do {
            try await db.collection("doctor_availability")
                .document(availability.id)
                .setData(availability.dictionary)
            
            print("✅ Disponibilidade criada com sucesso para o médico: \(availability.doctorId)")
        } catch {
            await MainActor.run {
                errorMessage = "Erro ao criar disponibilidade: \(error.localizedDescription)"
            }
            throw error
        }
    }
    
    func updateAvailability(_ availability: DoctorAvailability) async throws {
        await MainActor.run {
            isLoading = true
        }
        
        defer {
            Task { @MainActor in
                isLoading = false
            }
        }
        
        var updatedAvailability = availability
        updatedAvailability.updatedAt = Date()
        
        do {
            try await db.collection("doctor_availability")
                .document(availability.id)
                .updateData(updatedAvailability.dictionary)
            
            print("✅ Disponibilidade atualizada com sucesso: \(availability.id)")
        } catch {
            await MainActor.run {
                errorMessage = "Erro ao atualizar disponibilidade: \(error.localizedDescription)"
            }
            throw error
        }
    }
    
    func deleteAvailability(_ availabilityId: String) async throws {
        await MainActor.run {
            isLoading = true
        }
        
        defer {
            Task { @MainActor in
                isLoading = false
            }
        }
        
        do {
            try await db.collection("doctor_availability")
                .document(availabilityId)
                .delete()
            
            print("✅ Disponibilidade removida com sucesso: \(availabilityId)")
        } catch {
            await MainActor.run {
                errorMessage = "Erro ao remover disponibilidade: \(error.localizedDescription)"
            }
            throw error
        }
    }
    
    func loadDoctorAvailabilities(doctorId: String) async throws {
        await MainActor.run {
            isLoading = true
        }
        
        defer {
            Task { @MainActor in
                isLoading = false
            }
        }
        
        do {
            let availabilities = try await getDoctorAvailabilities(doctorId: doctorId)
            
            await MainActor.run {
                self.availabilities = availabilities
            }
            
            print("✅ Carregadas \(availabilities.count) disponibilidades para o médico: \(doctorId)")
        } catch {
            await MainActor.run {
                self.errorMessage = "Erro ao carregar disponibilidades: \(error.localizedDescription)"
            }
            throw error
        }
    }
    
    func getDoctorAvailabilitiesPublic(doctorId: String) async throws -> [DoctorAvailability] {
        return try await getDoctorAvailabilities(doctorId: doctorId)
    }
    
    // MARK: Time Slots Generation
    
    func generateTimeSlots(for doctorId: String, date: Date) async throws -> [TimeSlot] {
        let availabilities = try await getDoctorAvailabilities(doctorId: doctorId)
        let events = try await getCalendarEvents(doctorId: doctorId, date: date)
        
        print("🔍 [DEBUG] Generating time slots for doctor: \(doctorId)")
        print("🔍 [DEBUG] Found \(availabilities.count) availabilities")
        for availability in availabilities {
            print("🔍 [DEBUG] Availability - Day: \(availability.dayOfWeek), Start: \(availability.startTime), End: \(availability.endTime), Active: \(availability.isActive)")
        }
        
        let calendar = PortugalDateUtils.portugalCalendar
        let weekday = calendar.component(.weekday, from: date)
        print("🔍 [DEBUG] Looking for weekday: \(weekday)")
        
        // Encontrar disponibilidade para o dia da semana
        guard let availability = availabilities.first(where: { $0.dayOfWeek == weekday && $0.isActive }) else {
            print("🔍 [DEBUG] No availability found for weekday \(weekday)")
            return []
        }
        
        print("🔍 [DEBUG] Found availability: \(availability.startTime) - \(availability.endTime)")
        
        // Gerar slots de tempo baseados na disponibilidade
        let slots = availability.generateTimeSlots(for: date)
        print("🔍 [DEBUG] Generated \(slots.count) time slots")
        
        // Filtrar slots que conflitam com eventos existentes
        let availableSlots = slots.filter { slot in
            !events.contains { event in
                event.conflicts(with: slot)
            }
        }
        
        print("🔍 [DEBUG] Available slots after filtering: \(availableSlots.count)")
        return availableSlots
    }
    
    func getAvailableTimeSlots(for doctorId: String, date: Date) async throws -> [TimeSlot] {
        return try await generateTimeSlots(for: doctorId, date: date)
    }
    
    func getAvailableTimeSlots(for doctorId: String, dateRange: DateInterval) async throws -> [Date: [TimeSlot]] {
        var slotsDict: [Date: [TimeSlot]] = [:]
        let calendar = PortugalDateUtils.portugalCalendar
        
        var currentDate = dateRange.start
        while currentDate <= dateRange.end {
            let daySlots = try await generateTimeSlots(for: doctorId, date: currentDate)
            if !daySlots.isEmpty {
                slotsDict[calendar.startOfDay(for: currentDate)] = daySlots
            }
            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate) ?? currentDate
        }
        
        return slotsDict
    }
    
    // MARK: Calendar Events Management
    
    func createCalendarEvent(_ event: CalendarEvent) async throws {
        await MainActor.run {
            isLoading = true
        }
        
        defer {
            Task { @MainActor in
                isLoading = false
            }
        }
        
        // Verificar conflitos antes de criar
        let conflicts = try await checkForConflicts(event: event)
        if !conflicts.isEmpty {
            throw CalendarError.conflictDetected(conflicts)
        }
        
        do {
            try await db.collection("calendar_events")
                .document(event.id)
                .setData(event.dictionary)
            
            print("✅ Evento de calendário criado com sucesso: \(event.id)")
        } catch {
            await MainActor.run {
                errorMessage = "Erro ao criar evento: \(error.localizedDescription)"
            }
            throw error
        }
    }
    
    func updateCalendarEvent(_ event: CalendarEvent) async throws {
        await MainActor.run {
            isLoading = true
        }
        
        defer {
            Task { @MainActor in
                isLoading = false
            }
        }
        
        var updatedEvent = event
        updatedEvent.updatedAt = Date()
        
        do {
            try await db.collection("calendar_events")
                .document(event.id)
                .updateData(updatedEvent.dictionary)
            
            print("✅ Evento de calendário atualizado com sucesso: \(event.id)")
        } catch {
            await MainActor.run {
                errorMessage = "Erro ao atualizar evento: \(error.localizedDescription)"
            }
            throw error
        }
    }
    
    func deleteCalendarEvent(_ eventId: String) async throws {
        await MainActor.run {
            isLoading = true
        }
        
        defer {
            Task { @MainActor in
                isLoading = false
            }
        }
        
        do {
            try await db.collection("calendar_events")
                .document(eventId)
                .delete()
            
            print("✅ Evento de calendário removido com sucesso: \(eventId)")
        } catch {
            await MainActor.run {
                errorMessage = "Erro ao remover evento: \(error.localizedDescription)"
            }
            throw error
        }
    }
    
    // MARK: Conflict Detection
    
    func checkForConflicts(event: CalendarEvent) async throws -> [CalendarEvent] {
        let existingEvents = try await getCalendarEvents(
            doctorId: event.doctorId,
            startDate: event.startDate,
            endDate: event.endDate
        )
        
        return existingEvents.filter { existingEvent in
            existingEvent.id != event.id && existingEvent.conflicts(with: event)
        }
    }
    
    func isTimeSlotAvailable(doctorId: String, startTime: Date, endTime: Date) async throws -> Bool {
        let events = try await getCalendarEvents(
            doctorId: doctorId,
            startDate: startTime,
            endDate: endTime
        )
        
        let tempTimeSlot = TimeSlot(
            startTime: startTime,
            endTime: endTime,
            isAvailable: true,
            doctorId: doctorId
        )
        
        return !events.contains { event in
            event.conflicts(with: tempTimeSlot)
        }
    }
    
    // MARK: Booking Management
    
    func bookTimeSlot(doctorId: String, patientId: String, startTime: Date, endTime: Date, appointmentId: String) async throws -> CalendarEvent {
        // Verificar se o slot ainda está disponível
        let isAvailable = try await isTimeSlotAvailable(
            doctorId: doctorId,
            startTime: startTime,
            endTime: endTime
        )
        
        guard isAvailable else {
            throw CalendarError.slotNotAvailable
        }
        
        // Criar evento de consulta
        let event = CalendarEvent(
            title: "Consulta",
            startDate: startTime,
            endDate: endTime,
            doctorId: doctorId,
            patientId: patientId,
            appointmentId: appointmentId,
            type: .appointment,
            status: .scheduled
        )
        
        try await createCalendarEvent(event)
        return event
    }
    
    func cancelBooking(eventId: String) async throws {
        do {
            try await db.collection("calendar_events")
                .document(eventId)
                .updateData([
                    "status": CalendarEvent.EventStatus.cancelled.rawValue,
                    "updatedAt": Timestamp(date: Date())
                ])
            
            print("✅ Agendamento cancelado com sucesso: \(eventId)")
        } catch {
            await MainActor.run {
                errorMessage = "Erro ao cancelar agendamento: \(error.localizedDescription)"
            }
            throw error
        }
    }
    
    // MARK: - Private Methods
    
    private func getDoctorAvailabilities(doctorId: String) async throws -> [DoctorAvailability] {
        print("🔍 [DEBUG] Fetching availabilities for doctor: \(doctorId)")
        
        let snapshot = try await db.collection("doctor_availability")
            .whereField("doctorId", isEqualTo: doctorId)
            .whereField("isActive", isEqualTo: true)
            .getDocuments()
        
        print("🔍 [DEBUG] Found \(snapshot.documents.count) availability documents")
        
        let availabilities = snapshot.documents.compactMap { document in
            let availability = DoctorAvailability(from: document)
            if let availability = availability {
                print("🔍 [DEBUG] Parsed availability: Day \(availability.dayOfWeek), \(availability.startTime)-\(availability.endTime)")
            } else {
                print("🔍 [DEBUG] Failed to parse document: \(document.documentID)")
            }
            return availability
        }
        
        return availabilities
    }
    
    private func getCalendarEvents(doctorId: String, date: Date) async throws -> [CalendarEvent] {
        let calendar = PortugalDateUtils.portugalCalendar
        let startOfDay = calendar.startOfDay(for: date)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
        
        return try await getCalendarEvents(
            doctorId: doctorId,
            startDate: startOfDay,
            endDate: endOfDay
        )
    }
    
    private func getCalendarEvents(doctorId: String, startDate: Date, endDate: Date) async throws -> [CalendarEvent] {
        let snapshot = try await db.collection("calendar_events")
            .whereField("doctorId", isEqualTo: doctorId)
            .whereField("startDate", isGreaterThanOrEqualTo: Timestamp(date: startDate))
            .whereField("startDate", isLessThan: Timestamp(date: endDate))
            .getDocuments()
        
        // Filtrar por status no código para evitar erro de índice
        return snapshot.documents.compactMap { document in
            guard let event = CalendarEvent(from: document) else { return nil }
            
            // Filtrar apenas eventos agendados ou confirmados
            if event.status == .scheduled || event.status == .confirmed {
                return event
            }
            return nil
        }
    }
    
    private func setupListeners() {
        // Implementar listeners em tempo real se necessário
    }
    
    private func removeListeners() {
        availabilityListener?.remove()
        eventsListener?.remove()
    }
    
    // MARK: Real-time Listeners
    
    func startListeningToAvailabilities(doctorId: String) {
        availabilityListener?.remove()
        
        availabilityListener = db.collection("doctor_availability")
            .whereField("doctorId", isEqualTo: doctorId)
            .whereField("isActive", isEqualTo: true)
            .addSnapshotListener { [weak self] snapshot, error in
                guard let self = self else { return }
                
                if let error = error {
                    DispatchQueue.main.async {
                        self.errorMessage = "Erro ao escutar disponibilidades: \(error.localizedDescription)"
                    }
                    return
                }
                
                guard let documents = snapshot?.documents else { return }
                
                let availabilities = documents.compactMap { DoctorAvailability(from: $0) }
                
                DispatchQueue.main.async {
                    self.availabilities = availabilities
                }
            }
    }
    
    func startListeningToEvents(doctorId: String, date: Date) {
        eventsListener?.remove()
        
        let calendar = PortugalDateUtils.portugalCalendar
        let startOfDay = calendar.startOfDay(for: date)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay)!
        
        eventsListener = db.collection("calendar_events")
            .whereField("doctorId", isEqualTo: doctorId)
            .whereField("startDate", isGreaterThanOrEqualTo: Timestamp(date: startOfDay))
            .whereField("startDate", isLessThan: Timestamp(date: endOfDay))
            .addSnapshotListener { [weak self] snapshot, error in
                guard let self = self else { return }
                
                if let error = error {
                    DispatchQueue.main.async {
                        self.errorMessage = "Erro ao escutar eventos: \(error.localizedDescription)"
                    }
                    return
                }
                
                guard let documents = snapshot?.documents else { return }
                
                let events = documents.compactMap { CalendarEvent(from: $0) }
                
                DispatchQueue.main.async {
                    self.calendarEvents = events
                }
            }
    }
    
    func stopListening() {
        removeListeners()
    }
    
    // MARK: - Data Seeding
    
    /// Cria disponibilidades padrão para todos os doutores que não possuem disponibilidade configurada
    func seedDefaultAvailabilities() async throws {
        print("🌱 Iniciando seed de disponibilidades padrão...")
        
        // Buscar todos os doutores
        let doctorsSnapshot = try await db.collection("doutores").getDocuments()
        
        for doctorDoc in doctorsSnapshot.documents {
            let doctorId = doctorDoc.documentID
            
            // Verificar se o doutor já tem disponibilidades
            let existingAvailabilities = try await db.collection("doctor_availability")
                .whereField("doctorId", isEqualTo: doctorId)
                .getDocuments()
            
            if existingAvailabilities.documents.isEmpty {
                print("🌱 Criando disponibilidades padrão para doutor: \(doctorId)")
                
                // Criar disponibilidades padrão (Segunda a Sexta, 9h às 17h)
                let defaultAvailabilities = [
                    // Segunda-feira (2)
                    DoctorAvailability(
                        doctorId: doctorId,
                        dayOfWeek: 2,
                        startTime: "09:00",
                        endTime: "17:00",
                        consultationDuration: 60,
                        breakBetweenConsultations: 15
                    ),
                    // Terça-feira (3)
                    DoctorAvailability(
                        doctorId: doctorId,
                        dayOfWeek: 3,
                        startTime: "09:00",
                        endTime: "17:00",
                        consultationDuration: 60,
                        breakBetweenConsultations: 15
                    ),
                    // Quarta-feira (4)
                    DoctorAvailability(
                        doctorId: doctorId,
                        dayOfWeek: 4,
                        startTime: "09:00",
                        endTime: "17:00",
                        consultationDuration: 60,
                        breakBetweenConsultations: 15
                    ),
                    // Quinta-feira (5)
                    DoctorAvailability(
                        doctorId: doctorId,
                        dayOfWeek: 5,
                        startTime: "09:00",
                        endTime: "17:00",
                        consultationDuration: 60,
                        breakBetweenConsultations: 15
                    ),
                    // Sexta-feira (6)
                    DoctorAvailability(
                        doctorId: doctorId,
                        dayOfWeek: 6,
                        startTime: "09:00",
                        endTime: "17:00",
                        consultationDuration: 60,
                        breakBetweenConsultations: 15
                    )
                ]
                
                // Salvar cada disponibilidade
                for availability in defaultAvailabilities {
                    try await createAvailability(availability)
                }
                
                print("✅ Disponibilidades padrão criadas para doutor: \(doctorId)")
            } else {
                print("ℹ️ Doutor \(doctorId) já possui disponibilidades configuradas")
            }
        }
        
        print("🌱 Seed de disponibilidades concluído!")
    }
}

// MARK: - Calendar Errors

enum CalendarError: LocalizedError {
    case conflictDetected([CalendarEvent])
    case slotNotAvailable
    case invalidTimeRange
    case doctorNotFound
    case availabilityNotFound
    
    var errorDescription: String? {
        switch self {
        case .conflictDetected(let events):
            return "Conflito detectado com \(events.count) evento(s) existente(s)"
        case .slotNotAvailable:
            return "Horário não está mais disponível"
        case .invalidTimeRange:
            return "Intervalo de tempo inválido"
        case .doctorNotFound:
            return "Médico não encontrado"
        case .availabilityNotFound:
            return "Disponibilidade não encontrada para este médico"
        }
    }
}