import SwiftUI

struct RootView: View {
    @StateObject private var viewModel = CareGuideViewModel()
    @AppStorage("careguide.disclosure.acceptedOn") private var disclosureAcceptedOn = ""
    @State private var showingDisclosure = false

    var body: some View {
        TabView {
            NavigationStack {
                PatientOverviewView(viewModel: viewModel)
            }
            .tabItem {
                Label("My Cancer", systemImage: "heart.text.square")
            }

            NavigationStack {
                CareTeamView(viewModel: viewModel)
            }
            .tabItem {
                Label("Team", systemImage: "person.3.fill")
            }

            NavigationStack {
                PlanView(viewModel: viewModel)
            }
            .tabItem {
                Label("Plan", systemImage: "list.clipboard.fill")
            }

            NavigationStack {
                ProcedureView(viewModel: viewModel)
            }
            .tabItem {
                Label("Pictures", systemImage: "photo.on.rectangle")
            }

            NavigationStack {
                CureView(viewModel: viewModel)
            }
            .tabItem {
                Label("Curable", systemImage: "heart.fill")
            }
        }
        .preferredColorScheme(.light)
        .background(Color.carePaper)
        .task {
            if disclosureAcceptedOn != Self.todayString {
                showingDisclosure = true
            }
        }
        .fullScreenCover(isPresented: $showingDisclosure) {
            CancerDisclosureView {
                disclosureAcceptedOn = Self.todayString
                showingDisclosure = false
            }
        }
    }

    private static var todayString: String {
        let components = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return "\(components.year ?? 0)-\(components.month ?? 0)-\(components.day ?? 0)"
    }
}

@MainActor
final class CareGuideViewModel: ObservableObject {
    private enum Keys {
        static let plan = "careguide.plan"
    }

    @Published var plan: CancerCarePlan {
        didSet { persist() }
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: Keys.plan),
           let decoded = try? JSONDecoder().decode(CancerCarePlan.self, from: data) {
            var migrated = decoded
            if migrated.providerSummary == "Your provider can use this section to summarize the cancer, the operation being proposed, and what the next few visits are meant to accomplish." {
                migrated.providerSummary = ""
            }
            plan = migrated
        } else {
            plan = .defaultPlan
        }
    }

    var diagnosisTitle: String {
        let sizeText = plan.tumorSizeCm.trimmingCharacters(in: .whitespacesAndNewlines)
        let diagnosisText = plan.cancerType.label
        let locationText = plainLocation

        if diagnosisText.isEmpty && sizeText.isEmpty && locationText.isEmpty {
            return "Your cancer summary will appear here."
        }

        var parts: [String] = []
        if !diagnosisText.isEmpty {
            parts.append(diagnosisText)
        }
        if !sizeText.isEmpty {
            parts.append("Size: \(sizeText)")
        }
        if !locationText.isEmpty {
            parts.append("Location: \(locationText)")
        }
        return parts.joined(separator: " • ")
    }

    var plainDiagnosis: String {
        plan.cancerType.label
    }

    var plainSize: String {
        let text = plan.tumorSizeCm.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? "Not entered yet" : text
    }

    var plainLocation: String {
        let laterality = plan.laterality.label
        let location = plan.tumorLocation.trimmingCharacters(in: .whitespacesAndNewlines)
        if location.isEmpty {
            return laterality
        }
        return "\(laterality), \(location)"
    }

    var plainIntroText: String {
        "This app helps explain the cancer and the plan."
    }

    var simplePlanHeadline: String {
        switch plan.surgeryPathway {
        case .lumpectomy:
            return "The current plan is to remove the cancer while keeping most of the breast."
        case .mastectomyWithImplants:
            return "The current plan is to remove the breast tissue and discuss implant reconstruction."
        }
    }

    var nextSteps: [String] {
        [
            plan.surgicalPlan,
            plan.medicalOncologyPlan,
            plan.radiationOncologyPlan
        ]
        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        .filter { !$0.isEmpty }
    }

    var receptorSummary: String {
        [
            "ER \(plan.erStatus.shortLabel)",
            "PR \(plan.prStatus.shortLabel)",
            "HER2 \(plan.her2Status.shortLabel)"
        ]
        .joined(separator: " • ")
    }

    var patientNameLine: String {
        let name = plan.patientFirstName.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "Patient Education Guide" : "\(name)'s Care Guide"
    }

    var treatmentRoadmap: [RoadmapStep] {
        [
            RoadmapStep(
                title: "Surgical Oncology",
                detail: plan.surgicalPlan,
                accent: .careBerry
            ),
            RoadmapStep(
                title: "Medical Oncology",
                detail: plan.medicalOncologyPlan,
                accent: .careNavy
            ),
            RoadmapStep(
                title: "Radiation Oncology",
                detail: plan.radiationOncologyPlan,
                accent: .careRose
            )
        ]
    }

    var receptorEducationCards: [EducationCard] {
        [
            EducationCard(
                title: "ER",
                status: plan.erStatus,
                detail: educationText(for: "ER", status: plan.erStatus)
            ),
            EducationCard(
                title: "PR",
                status: plan.prStatus,
                detail: educationText(for: "PR", status: plan.prStatus)
            ),
            EducationCard(
                title: "HER2",
                status: plan.her2Status,
                detail: educationText(for: "HER2", status: plan.her2Status)
            )
        ]
    }

    var teamCards: [TeamCard] {
        [
            TeamCard(
                title: "Breast Surgeon",
                clinicianName: "Dr. Nafisa Kuwajerwala",
                imageAssetName: "DrKuwajerwalaPortrait",
                symbol: "scissors",
                description: "This doctor plans and performs surgery.",
                providerNote: plan.surgicalPlan
            ),
            TeamCard(
                title: "Medical Oncologist",
                clinicianName: nil,
                imageAssetName: nil,
                symbol: "cross.case.fill",
                description: "This doctor helps choose medicines.",
                providerNote: plan.medicalOncologyPlan
            ),
            TeamCard(
                title: "Radiation Oncologist",
                clinicianName: nil,
                imageAssetName: nil,
                symbol: "sun.max.fill",
                description: "This doctor plans radiation treatment.",
                providerNote: plan.radiationOncologyPlan
            )
        ]
    }

    var surgeryTitle: String {
        switch plan.surgeryPathway {
        case .lumpectomy:
            return "Lumpectomy Pathway"
        case .mastectomyWithImplants:
            return "Mastectomy With Implant Reconstruction"
        }
    }

    var surgeryExplanation: String {
        switch plan.surgeryPathway {
        case .lumpectomy:
            return "A lumpectomy removes the cancer and a margin of surrounding tissue while preserving most of the breast. Radiation is often discussed after this type of surgery."
        case .mastectomyWithImplants:
            return "A mastectomy removes the breast tissue. Some patients choose implant-based reconstruction, which may happen at the same operation or in stages depending on the plan."
        }
    }

    var providerSummaryText: String {
        plan.providerSummary
    }

    var selectedRadiationTypesText: String {
        if plan.radiationTypes.isEmpty { return "No radiation type selected yet." }
        return plan.radiationTypes.map(\.label).joined(separator: ", ")
    }

    var selectedSurgeryTypesText: String {
        if plan.surgeryTypes.isEmpty { return "No surgery type selected yet." }
        return plan.surgeryTypes.map(\.label).joined(separator: ", ")
    }

    var selectedMedicationTypesText: String {
        if plan.medicationTypes.isEmpty { return "No medication type selected yet." }
        return plan.medicationTypes.map(\.label).joined(separator: ", ")
    }

    var selectedPatientGeneticsText: String {
        if plan.patientGeneticsRecommendations.isEmpty { return "No patient genetics recommendation selected yet." }
        return plan.patientGeneticsRecommendations.map(\.label).joined(separator: ", ")
    }

    var selectedFamilyGeneticsText: String {
        if plan.familyGeneticsRecommendations.isEmpty { return "No family genetics recommendation selected yet." }
        return plan.familyGeneticsRecommendations.map(\.label).joined(separator: ", ")
    }

    var patientSummaryText: String {
        let lines = [
            "Breast Cancer Summary",
            "",
            "Type: \(plan.cancerType.label)",
            "Size: \(plainSize)",
            "Location: \(plainLocation)",
            "ER: \(plan.erStatus.label)",
            "PR: \(plan.prStatus.label)",
            "HER2: \(plan.her2Status.label)",
            "Surgery: \(selectedSurgeryTypesText)",
            "Radiation: \(selectedRadiationTypesText)",
            "Medicine: \(selectedMedicationTypesText)",
            "Patient genetics: \(selectedPatientGeneticsText)",
            "Family genetics: \(selectedFamilyGeneticsText)",
            "",
            "Breast surgeon: Dr. Nafisa Kuwajerwala"
        ]

        return lines.joined(separator: "\n")
    }

    func resetToDemo() {
        plan = .defaultPlan
    }

    func lockPlan() {
        plan.isLocked = true
    }

    func togglePlanLock() {
        plan.isLocked.toggle()
    }

    private func persist() {
        let encoder = JSONEncoder()
        if let data = try? encoder.encode(plan) {
            UserDefaults.standard.set(data, forKey: Keys.plan)
        }
    }

    private func educationText(for marker: String, status: MarkerStatus) -> String {
        switch (marker, status) {
        case (_, .positive):
            return "\(marker) positive means this marker was found."
        case (_, .negative):
            return "\(marker) negative means this marker was not found."
        case (_, .unknown):
            return "\(marker) status is not shown here yet."
        }
    }

}

private struct PatientOverviewView: View {
    @ObservedObject var viewModel: CareGuideViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "You Are Not Alone", subtitle: "Breast cancer is common. It is not your fault.")
                    Text("On average, about 1 in 10 women will develop breast cancer during their lifetime.")
                        .font(.body)
                }
                .cardStyle()

                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "Where is my cancer?", subtitle: "")
                    BreastMapCard(viewModel: viewModel)
                    ProviderCancerEditor(viewModel: viewModel)
                    ProviderBiomarkerEditor(viewModel: viewModel)
                }
                .cardStyle()
            }
            .padding()
        }
        .background(careBackground)
        .toolbar(.hidden, for: .navigationBar)
    }

    private var careBackground: some View {
        LinearGradient(
            colors: [Color.careBlush, Color.carePaper],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }
}

private struct CareTeamView: View {
    @ObservedObject var viewModel: CareGuideViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(
                        title: "Your Care Team",
                        subtitle: "Different doctors help with different parts of care."
                    )
                    ForEach(viewModel.teamCards) { card in
                        TeamCardView(card: card)
                    }
                }
                .cardStyle()
            }
            .padding()
        }
        .background(Color.carePaper.ignoresSafeArea())
        .navigationTitle("Team")
    }
}

private struct PlanView: View {
    @ObservedObject var viewModel: CareGuideViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(
                        title: "Surgery Types",
                        subtitle: "This shows the surgery being planned."
                    )
                    InfoRow(title: "Selected surgery plan", value: viewModel.selectedSurgeryTypesText)
                    ProviderTreatmentEditor(
                        title: "Provider Surgery Choices",
                        allOptions: SurgeryType.allCases,
                        selectedOptions: $viewModel.plan.surgeryTypes,
                        isLocked: viewModel.plan.isLocked
                    )
                }
                .cardStyle()

                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(
                        title: "Radiation Types",
                        subtitle: "If radiation is needed, this shows the type."
                    )
                    InfoRow(title: "Selected radiation plan", value: viewModel.selectedRadiationTypesText)
                    ProviderTreatmentEditor(
                        title: "Provider Radiation Choices",
                        allOptions: RadiationType.allCases,
                        selectedOptions: $viewModel.plan.radiationTypes,
                        isLocked: viewModel.plan.isLocked
                    )
                }
                .cardStyle()

                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(
                        title: "Medicine Types",
                        subtitle: "This shows the medicines being discussed."
                    )
                    InfoRow(title: "Selected medicine plan", value: viewModel.selectedMedicationTypesText)
                    ProviderTreatmentEditor(
                        title: "Provider Medicine Choices",
                        allOptions: MedicationType.allCases,
                        selectedOptions: $viewModel.plan.medicationTypes,
                        isLocked: viewModel.plan.isLocked
                    )
                }
                .cardStyle()

                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(
                        title: "Genetic Testing",
                        subtitle: "This shows whether more hereditary cancer testing is being recommended."
                    )
                    InfoRow(title: "Patient recommendation", value: viewModel.selectedPatientGeneticsText)
                    ProviderTreatmentEditor(
                        title: "Patient Genetics Choices",
                        allOptions: PatientGeneticsRecommendation.allCases,
                        selectedOptions: $viewModel.plan.patientGeneticsRecommendations,
                        isLocked: viewModel.plan.isLocked
                    )
                    InfoRow(title: "Family recommendation", value: viewModel.selectedFamilyGeneticsText)
                    ProviderTreatmentEditor(
                        title: "Family Genetics Choices",
                        allOptions: FamilyGeneticsRecommendation.allCases,
                        selectedOptions: $viewModel.plan.familyGeneticsRecommendations,
                        isLocked: viewModel.plan.isLocked
                    )
                }
                .cardStyle()
            }
            .padding()
        }
        .background(Color.carePaper.ignoresSafeArea())
        .navigationTitle("Plan")
    }
}

private struct ProcedureView: View {
    @ObservedObject var viewModel: CareGuideViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 14) {
                    SectionHeader(title: "Pictures", subtitle: "")
                    ClinicalPhotoPlaceholderCard(title: "Post-lumpectomy")
                    ClinicalPhotoPlaceholderCard(title: "Post-mastectomy")
                    ClinicalPhotoCard(title: "Savi-Scout", imageAssetName: "SaviScout")
                    ClinicalPhotoCard(title: "Post-operative clips", imageAssetName: "PostOperativeClips")
                }
                .cardStyle()
            }
            .padding()
        }
        .background(Color.carePaper.ignoresSafeArea())
        .navigationTitle("Pictures")
    }
}

private struct CureView: View {
    @ObservedObject var viewModel: CareGuideViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("This breast cancer is curable.")
                        .font(.system(size: 34, weight: .black, design: .serif))
                        .foregroundStyle(.primary)

                    Text("Your team has a plan.")
                        .font(.title3)
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Save this plan on this phone.")
                            .font(.headline)
                            .foregroundStyle(.primary)

                        Text(viewModel.plan.isLocked ? "Status: Locked" : "Status: Unlocked")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(viewModel.plan.isLocked ? Color.careBerry : .primary)

                        Text("You can lock the choices when the plan is final, and unlock them later if the plan changes.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        if viewModel.plan.isLocked {
                            Button("Unlock Choices") {
                                viewModel.togglePlanLock()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.careBerry)
                        } else {
                            Button("Lock Choices") {
                                viewModel.togglePlanLock()
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.careBerry)
                        }

                        if viewModel.plan.isLocked {
                            Text("This plan is now locked on the patient’s phone.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        } else {
                            Text("These choices can still be updated.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .cardStyle()
            }
            .padding()
        }
        .background(Color.carePaper.ignoresSafeArea())
        .navigationTitle("Curable")
    }
}

private struct CancerDisclosureView: View {
    let onAccept: () -> Void

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [Color.careBerry.opacity(0.12), Color.carePaper],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        Text("Before You Start")
                            .font(.system(size: 34, weight: .black, design: .serif))

                        Text("This app is a teaching tool.")
                            .font(.title3)

                        VStack(alignment: .leading, spacing: 10) {
                            disclosureBullet("Your medical team makes the final decisions.")
                            disclosureBullet("This app does not replace a clinic visit.")
                            disclosureBullet("Pictures are for teaching.")
                        }

                        Button("Continue") {
                            onAccept()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(.careBerry)
                    }
                    .padding(24)
                }
            }
        }
    }

    private func disclosureBullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "checkmark.shield.fill")
                .foregroundStyle(Color.careBerry)
            Text(text)
        }
        .foregroundStyle(.secondary)
    }
}

private struct SectionHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 24, weight: .bold, design: .serif))
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

private struct MarkerChip: View {
    let title: String
    let status: MarkerStatus

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.bold))
            Text(status.shortLabel)
                .font(.subheadline.weight(.semibold))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(status.tint.opacity(0.14), in: Capsule())
        .foregroundStyle(status.tint)
    }
}

private struct MarkerEducationRow: View {
    let card: EducationCard

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 14) {
                MarkerChip(title: card.title, status: card.status)
                Text(card.status.label)
                    .font(.headline)
            }
            Text(card.detail)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct RoadmapStepView: View {
    let step: RoadmapStep

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Circle()
                .fill(step.accent)
                .frame(width: 12, height: 12)
                .padding(.top, 6)

            VStack(alignment: .leading, spacing: 4) {
                Text(step.title)
                    .font(.headline)
                Text(step.detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct TeamCardView: View {
    let card: TeamCard

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                if let imageAssetName = card.imageAssetName {
                    Image(imageAssetName)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 78, height: 96)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                } else {
                    Image(systemName: card.symbol)
                        .foregroundStyle(Color.careBerry)
                        .font(.title3)
                        .frame(width: 30)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        if card.imageAssetName != nil {
                            Image(systemName: card.symbol)
                                .foregroundStyle(Color.careBerry)
                        }
                        Text(card.title)
                            .font(.headline)
                    }
                    if let clinicianName = card.clinicianName {
                        Text(clinicianName)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Text(card.description)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

private struct SurgeryIllustrationCard: View {
    let pathway: SurgeryPathway

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(pathway.label)
                    .font(.headline)
                Spacer()
                Text(pathway.tagline)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.careBerry)
            }

            HStack(spacing: 16) {
                SurgeryFigure(pathway: pathway)
                    .frame(width: 140, height: 170)

                Text(pathway.explainer)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

private struct ClinicalPhotoPlaceholderCard: View {
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)

            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.white)
                    .frame(height: 240)

                VStack(spacing: 10) {
                    Image(systemName: "photo")
                        .font(.system(size: 36, weight: .medium))
                        .foregroundStyle(Color.careBerry)
                    Text("Approved clinical photo needed")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

private struct ClinicalPhotoCard: View {
    let title: String
    let imageAssetName: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)

            Image(imageAssetName)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity)
                .frame(height: 240)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
    }
}

private struct SurgeryFigure: View {
    let pathway: SurgeryPathway

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(Color.careBlush)

            VStack(spacing: 10) {
                Circle()
                    .stroke(Color.careBerry, lineWidth: 3)
                    .frame(width: 48, height: 48)

                HStack(spacing: 14) {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(Color.careBerry, lineWidth: 3)
                        .frame(width: 28, height: 50)
                        .overlay(alignment: .center) {
                            if pathway == .lumpectomy {
                                Circle()
                                    .fill(Color.careBerry)
                                    .frame(width: 10, height: 10)
                                    .offset(x: 4, y: -2)
                            } else {
                                Capsule()
                                    .fill(Color.careNavy.opacity(0.22))
                                    .frame(width: 18, height: 32)
                            }
                        }

                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .stroke(Color.careBerry, lineWidth: 3)
                        .frame(width: 28, height: 50)
                        .overlay(alignment: .center) {
                            if pathway == .mastectomyWithImplants {
                                Capsule()
                                    .fill(Color.careNavy.opacity(0.22))
                                    .frame(width: 18, height: 32)
                            }
                        }
                }
            }
            .padding()
        }
    }
}

struct CancerCarePlan: Codable {
    var patientFirstName: String
    var cancerType: CancerType
    var tumorSizeCm: String
    var tumorLocation: String
    var laterality: Laterality
    var erStatus: MarkerStatus
    var prStatus: MarkerStatus
    var her2Status: MarkerStatus
    var surgeryPathway: SurgeryPathway
    var surgeryTypes: [SurgeryType]
    var radiationTypes: [RadiationType]
    var medicationTypes: [MedicationType]
    var patientGeneticsRecommendations: [PatientGeneticsRecommendation]
    var familyGeneticsRecommendations: [FamilyGeneticsRecommendation]
    var surgicalPlan: String
    var medicalOncologyPlan: String
    var radiationOncologyPlan: String
    var providerSummary: String
    var isLocked: Bool

    init(
        patientFirstName: String,
        cancerType: CancerType,
        tumorSizeCm: String,
        tumorLocation: String,
        laterality: Laterality,
        erStatus: MarkerStatus,
        prStatus: MarkerStatus,
        her2Status: MarkerStatus,
        surgeryPathway: SurgeryPathway,
        surgeryTypes: [SurgeryType],
        radiationTypes: [RadiationType],
        medicationTypes: [MedicationType],
        patientGeneticsRecommendations: [PatientGeneticsRecommendation],
        familyGeneticsRecommendations: [FamilyGeneticsRecommendation],
        surgicalPlan: String,
        medicalOncologyPlan: String,
        radiationOncologyPlan: String,
        providerSummary: String,
        isLocked: Bool
    ) {
        self.patientFirstName = patientFirstName
        self.cancerType = cancerType
        self.tumorSizeCm = tumorSizeCm
        self.tumorLocation = tumorLocation
        self.laterality = laterality
        self.erStatus = erStatus
        self.prStatus = prStatus
        self.her2Status = her2Status
        self.surgeryPathway = surgeryPathway
        self.surgeryTypes = surgeryTypes
        self.radiationTypes = radiationTypes
        self.medicationTypes = medicationTypes
        self.patientGeneticsRecommendations = patientGeneticsRecommendations
        self.familyGeneticsRecommendations = familyGeneticsRecommendations
        self.surgicalPlan = surgicalPlan
        self.medicalOncologyPlan = medicalOncologyPlan
        self.radiationOncologyPlan = radiationOncologyPlan
        self.providerSummary = providerSummary
        self.isLocked = isLocked
    }

    static let defaultPlan = CancerCarePlan(
        patientFirstName: "Patient",
        cancerType: .invasiveDuctalCarcinoma,
        tumorSizeCm: "1.8 cm",
        tumorLocation: "Upper outer quadrant",
        laterality: .right,
        erStatus: .unknown,
        prStatus: .unknown,
        her2Status: .unknown,
        surgeryPathway: .lumpectomy,
        surgeryTypes: [.lumpectomyWithSNLB],
        radiationTypes: [.wholeBreast],
        medicationTypes: [.endocrineTherapy],
        patientGeneticsRecommendations: [.geneticCounselingReferral],
        familyGeneticsRecommendations: [.familyHistoryReview],
        surgicalPlan: "Breast-conserving surgery with sentinel lymph node evaluation is being discussed.",
        medicalOncologyPlan: "Systemic treatment recommendations will depend on the final pathology and receptor profile.",
        radiationOncologyPlan: "Radiation is expected to be reviewed after surgery because breast-conserving surgery is planned.",
        providerSummary: "",
        isLocked: false
    )

    private enum CodingKeys: String, CodingKey {
        case patientFirstName
        case cancerType
        case tumorSizeCm
        case tumorLocation
        case laterality
        case erStatus
        case prStatus
        case her2Status
        case surgeryPathway
        case surgeryTypes
        case radiationTypes
        case medicationTypes
        case patientGeneticsRecommendations
        case familyGeneticsRecommendations
        case surgicalPlan
        case medicalOncologyPlan
        case radiationOncologyPlan
        case providerSummary
        case isLocked
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        patientFirstName = try container.decodeIfPresent(String.self, forKey: .patientFirstName) ?? "Patient"
        cancerType = try container.decodeIfPresent(CancerType.self, forKey: .cancerType) ?? .invasiveDuctalCarcinoma
        tumorSizeCm = try container.decodeIfPresent(String.self, forKey: .tumorSizeCm) ?? ""
        tumorLocation = try container.decodeIfPresent(String.self, forKey: .tumorLocation) ?? ""
        laterality = try container.decodeIfPresent(Laterality.self, forKey: .laterality) ?? .right
        erStatus = try container.decodeIfPresent(MarkerStatus.self, forKey: .erStatus) ?? .unknown
        prStatus = try container.decodeIfPresent(MarkerStatus.self, forKey: .prStatus) ?? .unknown
        her2Status = try container.decodeIfPresent(MarkerStatus.self, forKey: .her2Status) ?? .unknown
        surgeryPathway = try container.decodeIfPresent(SurgeryPathway.self, forKey: .surgeryPathway) ?? .lumpectomy
        surgeryTypes = try container.decodeIfPresent([SurgeryType].self, forKey: .surgeryTypes) ?? []
        radiationTypes = try container.decodeIfPresent([RadiationType].self, forKey: .radiationTypes) ?? []
        medicationTypes = try container.decodeIfPresent([MedicationType].self, forKey: .medicationTypes) ?? []
        patientGeneticsRecommendations = try container.decodeIfPresent([PatientGeneticsRecommendation].self, forKey: .patientGeneticsRecommendations) ?? []
        familyGeneticsRecommendations = try container.decodeIfPresent([FamilyGeneticsRecommendation].self, forKey: .familyGeneticsRecommendations) ?? []
        surgicalPlan = try container.decodeIfPresent(String.self, forKey: .surgicalPlan) ?? ""
        medicalOncologyPlan = try container.decodeIfPresent(String.self, forKey: .medicalOncologyPlan) ?? ""
        radiationOncologyPlan = try container.decodeIfPresent(String.self, forKey: .radiationOncologyPlan) ?? ""
        providerSummary = try container.decodeIfPresent(String.self, forKey: .providerSummary) ?? ""
        isLocked = try container.decodeIfPresent(Bool.self, forKey: .isLocked) ?? false
    }
}

enum CancerType: String, Codable, CaseIterable, Identifiable {
    case invasiveDuctalCarcinoma
    case invasiveLobularCarcinoma
    case ductalCarcinomaInSitu
    case fibroadenoma
    case fibrocysticBreastChanges
    case breastCyst
    case usualDuctalHyperplasia
    case atypicalDuctalHyperplasia
    case lobularCarcinomaInSitu
    case atypicalLobularHyperplasia
    case tripleNegativeBreastCancer
    case her2PositiveBreastCancer
    case inflammatoryBreastCancer
    case mucinousCarcinoma
    case tubularCarcinoma
    case papillaryCarcinoma
    case cribriformCarcinoma
    case medullaryCarcinoma
    case metaplasticCarcinoma
    case micropapillaryCarcinoma
    case pagetDiseaseOfTheBreast
    case phyllodesTumor
    case intraductalPapilloma
    case sclerosingAdenosis
    case radialScarComplexSclerosingLesion
    case apocrineMetaplasia
    case fatNecrosis
    case mammaryDuctEctasia
    case mastitis
    case breastAbscess
    case gynecomastia
    case maleBreastCarcinoma
    case other

    var id: String { rawValue }

    var label: String {
        switch self {
        case .invasiveDuctalCarcinoma: return "Invasive ductal carcinoma (IDC)"
        case .invasiveLobularCarcinoma: return "Invasive lobular carcinoma (ILC)"
        case .ductalCarcinomaInSitu: return "Ductal carcinoma in situ (DCIS)"
        case .fibroadenoma: return "Fibroadenoma"
        case .fibrocysticBreastChanges: return "Fibrocystic breast changes"
        case .breastCyst: return "Breast cyst"
        case .usualDuctalHyperplasia: return "Usual ductal hyperplasia"
        case .atypicalDuctalHyperplasia: return "Atypical ductal hyperplasia (ADH)"
        case .lobularCarcinomaInSitu: return "Lobular carcinoma in situ (LCIS)"
        case .atypicalLobularHyperplasia: return "Atypical lobular hyperplasia (ALH)"
        case .tripleNegativeBreastCancer: return "Triple-negative breast cancer"
        case .her2PositiveBreastCancer: return "HER2-positive breast cancer"
        case .inflammatoryBreastCancer: return "Inflammatory breast cancer"
        case .mucinousCarcinoma: return "Mucinous carcinoma"
        case .tubularCarcinoma: return "Tubular carcinoma"
        case .papillaryCarcinoma: return "Papillary carcinoma"
        case .cribriformCarcinoma: return "Cribriform carcinoma"
        case .medullaryCarcinoma: return "Medullary carcinoma"
        case .metaplasticCarcinoma: return "Metaplastic carcinoma"
        case .micropapillaryCarcinoma: return "Micropapillary carcinoma"
        case .pagetDiseaseOfTheBreast: return "Paget disease of the breast"
        case .phyllodesTumor: return "Phyllodes tumor"
        case .intraductalPapilloma: return "Intraductal papilloma"
        case .sclerosingAdenosis: return "Sclerosing adenosis"
        case .radialScarComplexSclerosingLesion: return "Radial scar / complex sclerosing lesion"
        case .apocrineMetaplasia: return "Apocrine metaplasia"
        case .fatNecrosis: return "Fat necrosis"
        case .mammaryDuctEctasia: return "Mammary duct ectasia"
        case .mastitis: return "Mastitis"
        case .breastAbscess: return "Breast abscess"
        case .gynecomastia: return "Gynecomastia"
        case .maleBreastCarcinoma: return "Male breast carcinoma"
        case .other: return "Other"
        }
    }

    static var commonCases: [CancerType] {
        [
            .invasiveDuctalCarcinoma,
            .invasiveLobularCarcinoma,
            .ductalCarcinomaInSitu,
            .fibroadenoma,
            .fibrocysticBreastChanges
        ]
    }

    static var additionalCases: [CancerType] {
        allCases.filter { !commonCases.contains($0) }
    }
}

enum Laterality: String, Codable, CaseIterable, Identifiable {
    case left
    case right
    case bilateral

    var id: String { rawValue }

    var label: String {
        switch self {
        case .left: return "Left breast"
        case .right: return "Right breast"
        case .bilateral: return "Both breasts"
        }
    }
}

enum MarkerStatus: String, Codable, CaseIterable, Identifiable {
    case positive
    case negative
    case unknown

    var id: String { rawValue }

    var label: String {
        switch self {
        case .positive:
            return "Positive"
        case .negative:
            return "Negative"
        case .unknown:
            return "Unknown"
        }
    }

    var shortLabel: String {
        switch self {
        case .positive:
            return "+"
        case .negative:
            return "-"
        case .unknown:
            return "?"
        }
    }

    var tint: Color {
        switch self {
        case .positive:
            return .careBerry
        case .negative:
            return .careNavy
        case .unknown:
            return .secondary
        }
    }
}

enum SurgeryPathway: String, Codable, CaseIterable, Identifiable {
    case lumpectomy
    case mastectomyWithImplants

    var id: String { rawValue }

    var label: String {
        switch self {
        case .lumpectomy:
            return "Lumpectomy"
        case .mastectomyWithImplants:
            return "Mastectomy + Implants"
        }
    }

    var tagline: String {
        switch self {
        case .lumpectomy:
            return "Breast-conserving"
        case .mastectomyWithImplants:
            return "Reconstruction"
        }
    }

    var explainer: String {
        switch self {
        case .lumpectomy:
            return "This view represents a breast-conserving operation, where the cancer and a small amount of surrounding tissue are removed."
        case .mastectomyWithImplants:
            return "This view represents implant-based reconstruction after mastectomy. Some patients have reconstruction immediately, while others have it in stages."
        }
    }
}

enum SurgeryType: String, Codable, CaseIterable, Identifiable {
    case lumpectomy
    case lumpectomyWithSNLB
    case mastectomy
    case mastectomyWithSNLB
    case mastectomyWithReconstruction

    var id: String { rawValue }

    var label: String {
        switch self {
        case .lumpectomy: return "Lumpectomy"
        case .lumpectomyWithSNLB: return "Lumpectomy with SNLB"
        case .mastectomy: return "Mastectomy"
        case .mastectomyWithSNLB: return "Mastectomy with SNLB"
        case .mastectomyWithReconstruction: return "Mastectomy with reconstruction"
        }
    }
}

extension SurgeryType: TreatmentOptionLabel {}

enum RadiationType: String, Codable, CaseIterable, Identifiable {
    case wholeBreast
    case partialBreast
    case chestWall
    case regionalNodes
    case proton

    var id: String { rawValue }

    var label: String {
        switch self {
        case .wholeBreast: return "Whole-breast radiation"
        case .partialBreast: return "Partial-breast radiation"
        case .chestWall: return "Chest-wall radiation"
        case .regionalNodes: return "Regional nodal radiation"
        case .proton: return "Proton radiation"
        }
    }
}

extension RadiationType: TreatmentOptionLabel {}

enum MedicationType: String, Codable, CaseIterable, Identifiable {
    case endocrineTherapy
    case chemotherapy
    case her2TargetedTherapy
    case immunotherapy
    case parpInhibitor

    var id: String { rawValue }

    var label: String {
        switch self {
        case .endocrineTherapy: return "Anti-estrogen / endocrine therapy"
        case .chemotherapy: return "Chemotherapy"
        case .her2TargetedTherapy: return "HER2-targeted therapy"
        case .immunotherapy: return "Immunotherapy"
        case .parpInhibitor: return "PARP inhibitor"
        }
    }
}

extension MedicationType: TreatmentOptionLabel {}

enum PatientGeneticsRecommendation: String, Codable, CaseIterable, Identifiable {
    case geneticCounselingReferral
    case brcaOrMultigeneTesting
    case treatmentGuidingGermlineTesting

    var id: String { rawValue }

    var label: String {
        switch self {
        case .geneticCounselingReferral: return "Genetic counseling referral"
        case .brcaOrMultigeneTesting: return "BRCA / multigene testing"
        case .treatmentGuidingGermlineTesting: return "Testing to help guide treatment"
        }
    }
}

extension PatientGeneticsRecommendation: TreatmentOptionLabel {}

enum FamilyGeneticsRecommendation: String, Codable, CaseIterable, Identifiable {
    case familyHistoryReview
    case cascadeTestingIfMutationFound
    case relativesSeeGeneticsTeam

    var id: String { rawValue }

    var label: String {
        switch self {
        case .familyHistoryReview: return "Review family history"
        case .cascadeTestingIfMutationFound: return "Family testing if a mutation is found"
        case .relativesSeeGeneticsTeam: return "Relatives meet genetics team"
        }
    }
}

extension FamilyGeneticsRecommendation: TreatmentOptionLabel {}

struct EducationCard: Identifiable {
    let id = UUID()
    let title: String
    let status: MarkerStatus
    let detail: String
}

struct RoadmapStep: Identifiable {
    let id = UUID()
    let title: String
    let detail: String
    let accent: Color
}

struct TeamCard: Identifiable {
    let id = UUID()
    let title: String
    let clinicianName: String?
    let imageAssetName: String?
    let symbol: String
    let description: String
    let providerNote: String
}

private struct InfoRow: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(Color.careBerry)
            Text(value)
                .font(.body)
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct SimplePlanCard: View {
    let stepNumber: Int
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color.careBerry)
                Text("\(stepNumber)")
                    .font(.headline.bold())
                    .foregroundStyle(.white)
            }
            .frame(width: 32, height: 32)

            Text(text)
                .font(.body)
                .foregroundStyle(.primary)
        }
        .padding(14)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct BreastMapCard: View {
    @ObservedObject var viewModel: CareGuideViewModel

    var body: some View {
        HStack(spacing: 18) {
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.white)

                BreastSelectionFigure(viewModel: viewModel)
                    .padding()
            }
            .frame(width: 190, height: 220)

            VStack(alignment: .leading, spacing: 8) {
                Text("At a glance")
                    .font(.headline)
                Text("Cancer type: \(viewModel.plainDiagnosis)")
                    .font(.subheadline)
                Text("Size: \(viewModel.plainSize)")
                    .font(.subheadline)
                Text(viewModel.plainLocation)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct BreastSelectionFigure: View {
    @ObservedObject var viewModel: CareGuideViewModel

    private let breastWidth: CGFloat = 72
    private let breastHeight: CGFloat = 104

    var body: some View {
        VStack(spacing: 8) {
            Text("Tap location")
                .font(.caption.weight(.bold))
                .foregroundStyle(Color.careBerry)

            HStack(spacing: 14) {
                breast(side: .right)
                breast(side: .left)
            }
        }
    }

    @ViewBuilder
    private func breast(side: Laterality) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.careBerry, lineWidth: 2)
                .frame(width: breastWidth, height: breastHeight)

            VStack(spacing: 4) {
                HStack(spacing: 4) {
                    locationButton(side: side, location: leadingLocation(for: side, vertical: "Upper"))
                    locationButton(side: side, location: "Upper lateral")
                    locationButton(side: side, location: trailingLocation(for: side, vertical: "Upper"))
                }
                HStack(spacing: 4) {
                    locationButton(side: side, location: leadingLocation(for: side, vertical: "Middle"))
                    locationButton(side: side, location: "Center")
                    locationButton(side: side, location: trailingLocation(for: side, vertical: "Middle"))
                }
                HStack(spacing: 4) {
                    locationButton(side: side, location: leadingLocation(for: side, vertical: "Lower"))
                    locationButton(side: side, location: "Lower lateral")
                    locationButton(side: side, location: trailingLocation(for: side, vertical: "Lower"))
                }
            }
        }
        .overlay(alignment: .bottom) {
            Text(side == .left ? "L" : "R")
                .font(.caption2.weight(.bold))
                .foregroundStyle(Color.careBerry)
                .offset(y: 14)
        }
    }

    private func innerLocation(for side: Laterality, vertical: String) -> String {
        "\(vertical) inner quadrant"
    }

    private func outerLocation(for side: Laterality, vertical: String) -> String {
        "\(vertical) outer quadrant"
    }

    private func leadingLocation(for side: Laterality, vertical: String) -> String {
        side == .right ? outerLocation(for: side, vertical: vertical) : innerLocation(for: side, vertical: vertical)
    }

    private func trailingLocation(for side: Laterality, vertical: String) -> String {
        side == .right ? innerLocation(for: side, vertical: vertical) : outerLocation(for: side, vertical: vertical)
    }

    private func locationButton(side: Laterality, location: String) -> some View {
        let isSelected = viewModel.plan.laterality == side && viewModel.plan.tumorLocation == location
        return Button {
            viewModel.plan.laterality = side
            viewModel.plan.tumorLocation = location
        } label: {
            Circle()
                .fill(isSelected ? Color.careBerry : Color.careBlush)
                .frame(width: 16, height: 16)
                .overlay {
                    Circle()
                        .stroke(Color.careBerry.opacity(0.45), lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
        .disabled(viewModel.plan.isLocked)
    }
}

private struct ProviderCancerEditor: View {
    @ObservedObject var viewModel: CareGuideViewModel
    @State private var showingAdditionalTypes = false

    private let quickSizeChoices = ["0.5 cm", "1.0 cm", "1.5 cm", "2.0 cm", "3.0 cm", "5.0 cm"]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Cancer type")
                    .font(.subheadline.weight(.semibold))

                cancerTypeGroup(title: "Most common", options: CancerType.commonCases)

                DisclosureGroup(isExpanded: $showingAdditionalTypes) {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(CancerType.additionalCases) { type in
                            cancerTypeButton(type)
                        }
                    }
                    .padding(.top, 8)
                } label: {
                    HStack {
                        Text("Additional types")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Color.careBerry)
                        Spacer()
                        Text(showingAdditionalTypes ? "Hide" : "Show")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                .disabled(viewModel.plan.isLocked)
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("Cancer size")
                    .font(.subheadline.weight(.semibold))

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(quickSizeChoices, id: \.self) { size in
                        quickSizeButton(size)
                    }
                }

                TextField("Custom size", text: $viewModel.plan.tumorSizeCm)
                    .textFieldStyle(.roundedBorder)
                    .disabled(viewModel.plan.isLocked)
            }
        }
        .padding(14)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func cancerTypeGroup(title: String, options: [CancerType]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(Color.careBerry)

            ForEach(options) { type in
                cancerTypeButton(type)
            }
        }
    }

    private func cancerTypeButton(_ type: CancerType) -> some View {
        let isSelected = viewModel.plan.cancerType == type
        return Button {
            viewModel.plan.cancerType = type
        } label: {
            HStack {
                Text(type.label)
                    .font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(.leading)
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.white)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(isSelected ? Color.careBerry : Color.carePaper, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .foregroundStyle(isSelected ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
        .disabled(viewModel.plan.isLocked)
    }

    private func quickSizeButton(_ size: String) -> some View {
        let isSelected = viewModel.plan.tumorSizeCm == size
        return Button {
            viewModel.plan.tumorSizeCm = size
        } label: {
            Text(size)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(isSelected ? Color.careBerry : Color.carePaper, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .foregroundStyle(isSelected ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
        .disabled(viewModel.plan.isLocked)
    }
}

private struct ProviderBiomarkerEditor: View {
    @ObservedObject var viewModel: CareGuideViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("These are the cell markers that help us determine what type of cancer you have.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            biomarkerButtons(title: "ER", selection: $viewModel.plan.erStatus)
            biomarkerButtons(title: "PR", selection: $viewModel.plan.prStatus)
            biomarkerButtons(title: "HER2", selection: $viewModel.plan.her2Status)
        }
        .padding(14)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func biomarkerButtons(title: String, selection: Binding<MarkerStatus>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))
            HStack(spacing: 10) {
                statusButton("Positive", status: .positive, selection: selection)
                statusButton("Negative", status: .negative, selection: selection)
            }
        }
    }

    private func statusButton(_ title: String, status: MarkerStatus, selection: Binding<MarkerStatus>) -> some View {
        let isSelected = selection.wrappedValue == status
        return Button {
            selection.wrappedValue = status
        } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .background(isSelected ? status.tint : Color.carePaper, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .foregroundStyle(isSelected ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
        .disabled(viewModel.plan.isLocked)
    }
}

private struct ProviderProcedureEditor: View {
    @ObservedObject var viewModel: CareGuideViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Surgery pathway", selection: $viewModel.plan.surgeryPathway) {
                ForEach(SurgeryPathway.allCases) { pathway in
                    Text(pathway.label).tag(pathway)
                }
            }
            .disabled(viewModel.plan.isLocked)
            TextField("Surgery plan", text: $viewModel.plan.surgicalPlan, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(2...4)
                .disabled(viewModel.plan.isLocked)
            TextField("Medical oncology plan", text: $viewModel.plan.medicalOncologyPlan, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(2...4)
                .disabled(viewModel.plan.isLocked)
            TextField("Radiation oncology plan", text: $viewModel.plan.radiationOncologyPlan, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(2...4)
                .disabled(viewModel.plan.isLocked)
            Button("Reset Demo Content", role: .destructive) {
                viewModel.resetToDemo()
            }
            .disabled(viewModel.plan.isLocked)
        }
        .padding(14)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct ProviderTreatmentEditor<Option: CaseIterable & Identifiable & Hashable & TreatmentOptionLabel>: View {
    let title: String
    let allOptions: [Option]
    @Binding var selectedOptions: [Option]
    let isLocked: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.headline)
            ForEach(allOptions) { option in
                Toggle(option.label, isOn: binding(for: option))
                    .disabled(isLocked)
            }
        }
        .padding(14)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func binding(for option: Option) -> Binding<Bool> {
        Binding(
            get: { selectedOptions.contains(option) },
            set: { isSelected in
                if isSelected {
                    if !selectedOptions.contains(option) {
                        selectedOptions.append(option)
                    }
                } else {
                    selectedOptions.removeAll { $0 == option }
                }
            }
        )
    }
}

private protocol TreatmentOptionLabel {
    var label: String { get }
}

extension Color {
    static let carePaper = Color(red: 0.98, green: 0.96, blue: 0.94)
    static let careBlush = Color(red: 0.96, green: 0.89, blue: 0.90)
    static let careBerry = Color(red: 0.59, green: 0.12, blue: 0.23)
    static let careRose = Color(red: 0.79, green: 0.33, blue: 0.42)
    static let careNavy = Color(red: 0.14, green: 0.21, blue: 0.35)
}
