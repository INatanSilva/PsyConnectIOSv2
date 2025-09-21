import Foundation
import FirebaseFirestore

struct PatientNote: Identifiable {
	let id: String
	let doctorId: String
	let patientId: String
	var updatedAt: Date
	var shareWithPatient: Bool

	var feelingsAndSymptoms: String
	var patientNeeds: String
	var referralNeeded: Bool
	var referralDetails: String
	var diagnosticHypotheses: String
	var therapeuticGoals: String
	var interventions: String
	var observations: String
	var carePlan: String
	var riskLevel: String

	init(id: String,
		 doctorId: String,
		 patientId: String,
		 updatedAt: Date,
		 shareWithPatient: Bool,
		 feelingsAndSymptoms: String = "",
		 patientNeeds: String = "",
		 referralNeeded: Bool = false,
		 referralDetails: String = "",
		 diagnosticHypotheses: String = "",
		 therapeuticGoals: String = "",
		 interventions: String = "",
		 observations: String = "",
		 carePlan: String = "",
		 riskLevel: String = "Baixo") {
		self.id = id
		self.doctorId = doctorId
		self.patientId = patientId
		self.updatedAt = updatedAt
		self.shareWithPatient = shareWithPatient
		self.feelingsAndSymptoms = feelingsAndSymptoms
		self.patientNeeds = patientNeeds
		self.referralNeeded = referralNeeded
		self.referralDetails = referralDetails
		self.diagnosticHypotheses = diagnosticHypotheses
		self.therapeuticGoals = therapeuticGoals
		self.interventions = interventions
		self.observations = observations
		self.carePlan = carePlan
		self.riskLevel = riskLevel
	}

	init?(document: DocumentSnapshot) {
		guard let data = document.data() else { return nil }
		guard let doctorId = data["doctorId"] as? String,
				let patientId = data["patientId"] as? String,
				let updatedAt = (data["updatedAt"] as? Timestamp)?.dateValue() else { return nil }
		self.id = document.documentID
		self.doctorId = doctorId
		self.patientId = patientId
		self.updatedAt = updatedAt
		self.shareWithPatient = data["shareWithPatient"] as? Bool ?? false
		self.feelingsAndSymptoms = data["feelingsAndSymptoms"] as? String ?? ""
		self.patientNeeds = data["patientNeeds"] as? String ?? ""
		self.referralNeeded = data["referralNeeded"] as? Bool ?? false
		self.referralDetails = data["referralDetails"] as? String ?? ""
		self.diagnosticHypotheses = data["diagnosticHypotheses"] as? String ?? ""
		self.therapeuticGoals = data["therapeuticGoals"] as? String ?? ""
		self.interventions = data["interventions"] as? String ?? ""
		self.observations = data["observations"] as? String ?? ""
		self.carePlan = data["carePlan"] as? String ?? ""
		self.riskLevel = data["riskLevel"] as? String ?? "Baixo"
	}

	func toFirestoreData() -> [String: Any] {
		return [
			"doctorId": doctorId,
			"patientId": patientId,
			"updatedAt": Timestamp(date: updatedAt),
			"shareWithPatient": shareWithPatient,
			"feelingsAndSymptoms": feelingsAndSymptoms,
			"patientNeeds": patientNeeds,
			"referralNeeded": referralNeeded,
			"referralDetails": referralDetails,
			"diagnosticHypotheses": diagnosticHypotheses,
			"therapeuticGoals": therapeuticGoals,
			"interventions": interventions,
			"observations": observations,
			"carePlan": carePlan,
			"riskLevel": riskLevel
		]
	}
}

