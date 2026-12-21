import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject private var appState: PrototypeAppState
    @State private var step = 1
    @State private var name = ""
    @State private var gender: Gender = .preferNotToSay
    @State private var dateOfBirth = Date()
    @State private var city = ""
    @State private var pincode = ""
    @State private var draftInterests: Set<String> = ["Jazz", "Books"]
    @State private var basicsStatus: String?
    @State private var isSavingBasics = false
    @State private var voicePromptIndex = 0
    @State private var voiceDraft = ""
    @State private var voiceAnswers: [String] = []
    @State private var voiceStatus: String?
    @State private var isSavingVoice = false

    private let onboardingInterestOptions = ["Jazz", "Books", "Design", "Travel", "Coffee", "Writing", "Mindfulness"]

    private let voiceReflectionPrompts = [
        "What has felt most energizing in your social life lately?",
        "How do you prefer to open up with new people?",
        "What topics or hobbies could you talk about for hours?"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            progressBar
            Text(questionTitle)
                .font(LMType.screenTitle)
                .tracking(LMType.screenTitleTracking)
                .foregroundStyle(LMColor.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            stepContent

            if let basicsStatus, step == 1 {
                Text(basicsStatus)
                    .font(LMType.secondary)
                    .foregroundStyle(LMColor.inkSecondary)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lmE0Card()
        .task {
            if appState.isSignedIn {
                await appState.loadCurrentPlacement()
                await appState.fetchCircles()
            }
            seedDraftsFromAppState()
        }
        .onChange(of: appState.slice?.profile.basicInfo?.name) { _, _ in
            seedDraftsFromAppState()
        }
        .onChange(of: appState.basicInfo?.name) { _, _ in
            seedDraftsFromAppState()
        }
        .onChange(of: step) { _, newStep in
            if newStep == 2 {
                appState.markVoiceProfileStarted(mode: "written_reflection")
            }
        }
    }

    private var progressBar: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(LMColor.surfaceMuted)
                Capsule()
                    .fill(LMColor.accent)
                    .frame(width: proxy.size.width * CGFloat(step) / 3)
            }
        }
        .frame(height: 3)
        .accessibilityLabel("Onboarding progress")
        .accessibilityValue("Step \(step) of 3")
    }

    private var questionTitle: String {
        switch step {
        case 2: return "Tell us how you connect."
        case 3: return "Join your first circle."
        default: return "What should we call you?"
        }
    }

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case 2:
            voiceStep
        case 3:
            joinCircleStep
        default:
            basicsStep
        }
    }

    private var basicsStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            onboardingField(label: "Your name", text: $name, prompt: "Your name")
            onboardingField(label: "Where are you based?", text: $city, prompt: "City")
            onboardingField(label: "Pincode", text: $pincode, prompt: "Pincode")
                .keyboardType(.numberPad)

            VStack(alignment: .leading, spacing: 8) {
                Text("Gender")
                    .font(LMType.eyebrow)
                    .tracking(LMType.eyebrowTracking)
                    .foregroundStyle(LMColor.inkSecondary)
                    .textCase(.uppercase)
                FlowLayout(spacing: 8) {
                    ForEach(Gender.allCases) { option in
                        Button(option.label) { gender = option }
                            .font(LMType.label)
                            .foregroundStyle(gender == option ? LMColor.accent : LMColor.inkPrimary)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 32)
                            .background(gender == option ? LMColor.accentTint : LMColor.surfaceMuted, in: RoundedRectangle(cornerRadius: LMRadius.chip, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: LMRadius.chip, style: .continuous)
                                    .stroke(LMColor.hairline, lineWidth: 1)
                            )
                            .buttonStyle(.plain)
                            .accessibilityLabel(option.label)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Birthday")
                    .font(LMType.eyebrow)
                    .tracking(LMType.eyebrowTracking)
                    .foregroundStyle(LMColor.inkSecondary)
                    .textCase(.uppercase)
                DatePicker("", selection: $dateOfBirth, displayedComponents: .date)
                    .datePickerStyle(.compact)
                    .labelsHidden()
                    .accessibilityLabel("Birthday")
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("What are you into?")
                    .font(LMType.eyebrow)
                    .tracking(LMType.eyebrowTracking)
                    .foregroundStyle(LMColor.inkSecondary)
                    .textCase(.uppercase)
                FlowLayout(spacing: 8) {
                    ForEach(onboardingInterestOptions, id: \.self) { interest in
                        onboardingInterestChip(interest)
                    }
                }
            }

            Button {
                Task { await saveBasicsAndContinue() }
            } label: {
                Text(isSavingBasics ? "Saving…" : "Continue")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(LMPrimaryButtonStyle())
            .disabled(isSavingBasics || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || city.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || pincode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityLabel("Continue")
        }
    }

    private func onboardingField(label: String, text: Binding<String>, prompt: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(LMType.eyebrow)
                .tracking(LMType.eyebrowTracking)
                .foregroundStyle(LMColor.inkSecondary)
                .textCase(.uppercase)
            TextField(prompt, text: text)
                .font(LMType.body)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(LMColor.surface, in: RoundedRectangle(cornerRadius: LMRadius.input, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: LMRadius.input, style: .continuous)
                        .stroke(LMColor.hairline, lineWidth: 1)
                )
                .accessibilityLabel(label)
        }
    }

    private func onboardingInterestChip(_ interest: String) -> some View {
        let selected = draftInterests.contains(interest)
        return Button {
            if selected {
                draftInterests.remove(interest)
            } else {
                draftInterests.insert(interest)
            }
        } label: {
            Text(interest)
                .font(LMType.label)
                .foregroundStyle(selected ? LMColor.accent : LMColor.inkPrimary)
                .padding(.horizontal, 12)
                .frame(minHeight: 32)
                .background(selected ? LMColor.accentTint : LMColor.surfaceMuted, in: RoundedRectangle(cornerRadius: LMRadius.chip, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: LMRadius.chip, style: .continuous)
                        .stroke(LMColor.hairline, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(interest)
        .accessibilityValue(selected ? "Selected" : "Not selected")
    }

    private var voiceStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Spacer()
                LMVoiceOrb(size: 120, isRecording: false)
                Spacer()
            }

            Text(voiceReflectionPrompts[voicePromptIndex])
                .font(LMType.sectionTitle)
                .tracking(LMType.sectionTitleTracking)
                .foregroundStyle(LMColor.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Text("Two minutes. Speak or type. Your answers stay private.")
                .font(LMType.secondary)
                .foregroundStyle(LMColor.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)

            TextField("Your answer", text: $voiceDraft, axis: .vertical)
                .font(LMType.body)
                .lineLimit(2...5)
                .padding(14)
                .background(LMColor.surface, in: RoundedRectangle(cornerRadius: LMRadius.input, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: LMRadius.input, style: .continuous)
                        .stroke(LMColor.hairline, lineWidth: 1)
                )
                .accessibilityLabel("Your answer")

            if let voiceStatus {
                Text(voiceStatus)
                    .font(LMType.secondary)
                    .foregroundStyle(LMColor.inkSecondary)
            }

            HStack(spacing: 12) {
                if voicePromptIndex > 0 {
                    Button("Back") {
                        voicePromptIndex -= 1
                        voiceDraft = voiceAnswers.indices.contains(voicePromptIndex)
                            ? voiceAnswers[voicePromptIndex]
                            : ""
                    }
                    .buttonStyle(LMSecondaryButtonStyle())
                }

                Button(isSavingVoice ? "Saving…" : voicePromptIndex == voiceReflectionPrompts.count - 1 ? "Finish & save" : "Continue") {
                    Task { await advanceVoiceReflection() }
                }
                .buttonStyle(LMPrimaryButtonStyle())
                .disabled(isSavingVoice || voiceDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private var joinCircleStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Review your placement and accept a starter circle to finish onboarding.")
                .font(LMType.body)
                .foregroundStyle(LMColor.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)

            if let placement = appState.slice?.placement {
                let circle = placement.primaryCircle
                formLine("Suggested circle", value: circle.name)
                formLine("Fit", value: circle.fitLabel)
                Text(circle.placementReason)
                    .font(LMType.body)
                    .foregroundStyle(LMColor.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Complete the voice profile step to generate a placement suggestion.")
                    .font(LMType.body)
                    .foregroundStyle(LMColor.inkSecondary)
            }

            Button {
                appState.requestedTab = .circles
            } label: {
                Text("Open circles")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(LMPrimaryButtonStyle())
            .accessibilityLabel("Join first circle")
        }
    }

    private func formLine(_ label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(LMType.eyebrow)
                .tracking(LMType.eyebrowTracking)
                .foregroundStyle(LMColor.inkSecondary)
                .textCase(.uppercase)
            Text(value)
                .font(LMType.cardTitle)
                .foregroundStyle(LMColor.inkPrimary)
        }
    }

    private func seedDraftsFromAppState() {
        let info = appState.slice?.profile.basicInfo ?? appState.basicInfo
        name = info?.name ?? ""
        city = info?.city ?? ""
        gender = info?.gender ?? .preferNotToSay
        pincode = info?.pincode ?? ""
        if let dob = info?.dateOfBirth {
            if let parsed = LikemindedDate.parse(dob) {
                dateOfBirth = parsed
            } else {
                let formatter = DateFormatter()
                formatter.dateFormat = "yyyy-MM-dd"
                if let parsed = formatter.date(from: dob) {
                    dateOfBirth = parsed
                }
            }
        }
        let seededInterests = appState.slice?.profile.interests.map(\.label) ?? []
        if !seededInterests.isEmpty {
            draftInterests = Set(seededInterests.prefix(4))
        }
    }

    private func saveBasicsAndContinue() async {
        isSavingBasics = true
        basicsStatus = nil
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let saved = await appState.updateProfileBasics(
            name: name,
            city: city,
            gender: gender,
            dateOfBirth: formatter.string(from: dateOfBirth),
            pincode: pincode,
            interests: Array(draftInterests).sorted()
        )
        isSavingBasics = false
        if saved {
            basicsStatus = "Saved"
            withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                step = 2
            }
        } else {
            basicsStatus = appState.loadError ?? "Profile could not be saved."
        }
    }

    private func advanceVoiceReflection() async {
        let trimmed = voiceDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if voiceAnswers.count > voicePromptIndex {
            voiceAnswers[voicePromptIndex] = trimmed
        } else {
            voiceAnswers.append(trimmed)
        }
        if voicePromptIndex < voiceReflectionPrompts.count - 1 {
            voicePromptIndex += 1
            voiceDraft = voiceAnswers.indices.contains(voicePromptIndex)
                ? voiceAnswers[voicePromptIndex]
                : ""
            return
        }
        isSavingVoice = true
        let saved = await appState.refreshProfileFromReflection(voiceAnswers)
        isSavingVoice = false
        if saved {
            voiceStatus = "Voice profile refreshed."
            withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                step = 3
            }
        } else {
            voiceStatus = appState.loadError ?? "Voice profile could not be saved."
        }
    }
}
