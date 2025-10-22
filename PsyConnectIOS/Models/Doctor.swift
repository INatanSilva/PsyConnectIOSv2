import Foundation
import FirebaseFirestore

struct Doctor: Identifiable, Codable {
    let id: String
    let name: String
    let specialty: String
    let email: String
    var isOnline: Bool
    var profileImageURL: String?
    var priceEurCents: Int?
    var bio: String?
    var rating: Double?
    var totalReviews: Int?
    var yearsOfExperience: Int?
    var languages: [String]?
    var certifications: [String]?
    var isPromoted: Bool
    var promotionExpiresAt: Date?
    let createdAt: Date
    var updatedAt: Date
    var stripeAccountId: String?
    var stripeConfigured: Bool
    
    init(id: String = UUID().uuidString,
         name: String,
         specialty: String,
         email: String,
         isOnline: Bool = false,
         profileImageURL: String? = nil,
         priceEurCents: Int? = nil,
         bio: String? = nil,
         rating: Double? = nil,
         totalReviews: Int? = nil,
         yearsOfExperience: Int? = nil,
         languages: [String]? = nil,
         certifications: [String]? = nil,
         isPromoted: Bool = false,
         promotionExpiresAt: Date? = nil,
         stripeAccountId: String? = nil,
         stripeConfigured: Bool = false) {
        self.id = id
        self.name = name
        self.specialty = specialty
        self.email = email
        self.isOnline = isOnline
        self.profileImageURL = profileImageURL
        self.priceEurCents = priceEurCents
        self.bio = bio
        self.rating = rating
        self.totalReviews = totalReviews
        self.yearsOfExperience = yearsOfExperience
        self.languages = languages
        self.certifications = certifications
        self.isPromoted = isPromoted
        self.promotionExpiresAt = promotionExpiresAt
        self.createdAt = Date()
        self.updatedAt = Date()
        self.stripeAccountId = stripeAccountId
        self.stripeConfigured = stripeConfigured
    }
    
    // Computed properties
    var formattedPrice: String {
        guard let priceEurCents = priceEurCents else { return "Preço não definido" }
        let euros = Double(priceEurCents) / 100.0
        return String(format: "€%.2f", euros)
    }
    
    var formattedRating: String {
        guard let rating = rating else { return "N/A" }
        return String(format: "%.1f", rating)
    }
    
    var statusText: String {
        return isOnline ? "Online" : "Offline"
    }
    
    var statusColor: String {
        return isOnline ? "green" : "gray"
    }
    
    // Firestore conversion
    var dictionary: [String: Any] {
        var dict: [String: Any] = [
            "id": id,
            "name": name,
            "specialty": specialty,
            "email": email,
            "isOnline": isOnline,
            "isPromoted": isPromoted,
            "createdAt": Timestamp(date: createdAt),
            "updatedAt": Timestamp(date: updatedAt),
            "stripeConfigured": stripeConfigured
        ]
        
        if let profileImageURL = profileImageURL { dict["profileImageURL"] = profileImageURL }
        if let priceEurCents = priceEurCents { dict["priceEurCents"] = priceEurCents }
        if let bio = bio { dict["bio"] = bio }
        if let rating = rating { dict["rating"] = rating }
        if let totalReviews = totalReviews { dict["totalReviews"] = totalReviews }
        if let yearsOfExperience = yearsOfExperience { dict["yearsOfExperience"] = yearsOfExperience }
        if let languages = languages { dict["languages"] = languages }
        if let certifications = certifications { dict["certifications"] = certifications }
        if let promotionExpiresAt = promotionExpiresAt { dict["promotionExpiresAt"] = Timestamp(date: promotionExpiresAt) }
        if let stripeAccountId = stripeAccountId { dict["stripeAccountId"] = stripeAccountId }
        
        return dict
    }
    
    init?(from document: DocumentSnapshot) {
        guard let data = document.data(),
              let name = data["name"] as? String,
              let specialty = data["specialty"] as? String,
              let email = data["email"] as? String,
              let isOnline = data["isOnline"] as? Bool,
              let isPromoted = data["isPromoted"] as? Bool,
              let createdAtTimestamp = data["createdAt"] as? Timestamp,
              let updatedAtTimestamp = data["updatedAt"] as? Timestamp else {
            return nil
        }
        
        self.id = document.documentID
        self.name = name
        self.specialty = specialty
        self.email = email
        self.isOnline = isOnline
        self.isPromoted = isPromoted
        self.createdAt = createdAtTimestamp.dateValue()
        self.updatedAt = updatedAtTimestamp.dateValue()
        
        // Optional fields
        self.profileImageURL = data["profileImageURL"] as? String
        self.priceEurCents = data["priceEurCents"] as? Int
        self.bio = data["bio"] as? String
        self.rating = data["rating"] as? Double
        self.totalReviews = data["totalReviews"] as? Int
        self.yearsOfExperience = data["yearsOfExperience"] as? Int
        self.languages = data["languages"] as? [String]
        self.certifications = data["certifications"] as? [String]
        self.promotionExpiresAt = (data["promotionExpiresAt"] as? Timestamp)?.dateValue()
        self.stripeAccountId = data["stripeAccountId"] as? String
        self.stripeConfigured = data["stripeConfigured"] as? Bool ?? false
    }
}

// MARK: - Doctor Extensions

extension Doctor {
    func isAvailable(on date: Date) -> Bool {
        // This would check against the doctor's availability schedule
        // For now, return true if online
        return isOnline
    }
    
    func canAcceptNewPatients() -> Bool {
        return isOnline && stripeConfigured
    }
    
    mutating func updateOnlineStatus(_ isOnline: Bool) {
        self.isOnline = isOnline
        self.updatedAt = Date()
    }
    
    mutating func updatePrice(_ priceEurCents: Int) {
        self.priceEurCents = priceEurCents
        self.updatedAt = Date()
    }
    
    mutating func updateProfile(bio: String?, languages: [String]?, certifications: [String]?) {
        self.bio = bio
        self.languages = languages
        self.certifications = certifications
        self.updatedAt = Date()
    }
}

// MARK: - Doctor Search and Filter

extension Doctor {
    static func filterOnline(_ doctors: [Doctor]) -> [Doctor] {
        return doctors.filter { $0.isOnline }
    }
    
    static func filterBySpecialty(_ doctors: [Doctor], specialty: String) -> [Doctor] {
        return doctors.filter { $0.specialty.lowercased().contains(specialty.lowercased()) }
    }
    
    static func sortByRating(_ doctors: [Doctor]) -> [Doctor] {
        return doctors.sorted { (first, second) in
            let firstRating = first.rating ?? 0.0
            let secondRating = second.rating ?? 0.0
            return firstRating > secondRating
        }
    }
    
    static func sortByPrice(_ doctors: [Doctor]) -> [Doctor] {
        return doctors.sorted { (first, second) in
            let firstPrice = first.priceEurCents ?? Int.max
            let secondPrice = second.priceEurCents ?? Int.max
            return firstPrice < secondPrice
        }
    }
}