import Foundation
import FirebaseFirestore

class PromotionService {
    static let shared = PromotionService()
    private let db = Firestore.firestore()

    func activatePromotion(doctorId: String, days: Int) async throws {
        let expires = Calendar.current.date(byAdding: .day, value: days, to: Date()) ?? Date().addingTimeInterval(Double(days) * 86400)
        try await db.collection("doutores").document(doctorId).setData([
            "isPromoted": true,
            "promotionExpiresAt": Timestamp(date: expires)
        ], merge: true)
    }

    func deactivatePromotion(doctorId: String) async throws {
        try await db.collection("doutores").document(doctorId).setData([
            "isPromoted": false,
            "promotionExpiresAt": FieldValue.delete()
        ], merge: true)
    }
}

