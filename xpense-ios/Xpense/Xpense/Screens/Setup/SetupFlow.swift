import SwiftUI
import SwiftData

/// First-launch onboarding: pick your categories, set a passcode,
/// optionally enable Face ID, and optionally set a monthly budget.
struct SetupFlow: View {
    var onFinished: () -> Void

    @State private var step: Int = 0
    @State private var selected: Set<UUID> = []

    @State private var passcode: String = ""
    @State private var confirmPasscode: String = ""
    @State private var passcodeError: String?
    @State private var useFaceID: Bool = true

    @State private var monthlyBudgetText: String = ""
    @State private var showBudget: Bool = true

    @State private var showCustomSheet = false

    @Environment(\.modelContext) private var context

    var body: some View {
        ZStack {
            GlassBackground()
            VStack(spacing: 20) {
                stepHeader
                content
                Spacer(minLength: 0)
            }
            .padding(24)
        }
        .sheet(isPresented: $showCustomSheet) {
            CustomCategorySheet { name, icon, hex in
                let cat = Category(name: name, icon: icon, colorHex: hex, isPreset: false)
                context.insert(cat)
                try? context.save()
                selected.insert(cat.id)
            }
        }
        .onAppear {
            if selected.isEmpty {
                selected = Set(cats.map { $0.id }) // default: everything on
            }
        }
    }

    private var cats: [Category] {
        (try? context.fetch(FetchDescriptor<Category>())) ?? []
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case 0: categoryStep
        case 1: passcodeStep
        default: budgetStep
        }
    }

    private var stepHeader: some View {
        VStack(spacing: 10) {
            Label("Welcome to Xpense", systemImage: "sparkle")
                .font(.title2.bold())
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { i in
                    Capsule()
                        .fill(i == step ? Color.blue : Color.secondary.opacity(0.25))
                        .frame(width: i == step ? 28 : 8, height: 8)
                }
            }
            .animation(.snappy, value: step)
        }
    }

    // MARK: Step 1 — categories

    private var categoryStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Choose your categories")
                .font(.title3.bold())
            Text("Turn off any you don't need. You can change this later.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(Array(cats)) { cat in
                        let isOn = selected.contains(cat.id)
                        Button {
                            if isOn { selected.remove(cat.id) } else { selected.insert(cat.id) }
                        } label: {
                            HStack {
                                Image(systemName: cat.icon)
                                    .foregroundStyle(Color(hex: cat.colorHex))
                                    .frame(width: 34, height: 34)
                                    .background(Color(hex: cat.colorHex).opacity(0.15), in: .rect(cornerRadius: 10))
                                Text(cat.name).font(.headline)
                                Spacer()
                                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(isOn ? Color.blue : .secondary)
                            }
                            .padding(12)
                            .glassCard(cornerRadius: 18)
                        }
                        .buttonStyle(.plain)
                    }
                    Button {
                        showCustomSheet = true
                    } label: {
                        Label("Add a custom category", systemImage: "plus")
                            .font(.headline)
                            .foregroundStyle(Color.blue)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(.plain)
                }
            }
            Button {
                persistSelection()
                step = 1
            } label: {
                Text("Continue")
            }
            .buttonStyle(.glassProminent)
            .disabled(selected.isEmpty)
        }
    }

    private func persistSelection() {
        for cat in cats {
            cat.isEnabled = selected.contains(cat.id)
        }
        try? context.save()
    }

    // MARK: Step 2 — passcode

    private var passcodeStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Create a passcode")
                .font(.title3.bold())
            Text("4–6 digits. It unlocks the app and protects your data on this iPhone.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            PasscodeField(title: "New passcode", value: $passcode, onMax: {
                confirmPasscode = ""
                passcodeError = nil
            })

            if !passcode.isEmpty {
                PasscodeField(title: "Confirm passcode", value: $confirmPasscode, onMax: {
                    if confirmPasscode == passcode {
                        createPasscode()
                    } else {
                        passcodeError = "Passcodes don't match. Try again."
                        confirmPasscode = ""
                    }
                })
            }
            if let passcodeError {
                Label(passcodeError, systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
            Toggle("Use Face ID to unlock", isOn: $useFaceID)
                .disabled(!FaceIDService.isAvailable())
            if !FaceIDService.isAvailable() {
                Text("Face ID isn't available on this device — passcode only.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func createPasscode() {
        do {
            try KeychainStore.createPasscode(passcode)
            FaceIDState.shared.setEnabled(useFaceID)
            Vault.shared.unlock()
            passcode = ""; confirmPasscode = ""
            step = 2
        } catch {
            passcodeError = "Couldn't store your passcode. Try again."
        }
    }

    // MARK: Step 3 — budget (optional)

    private var budgetStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Set a monthly budget")
                .font(.title3.bold())
            Text("Optional — drives the 'budget left' bar on the Month tab.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Toggle("Add a budget", isOn: $showBudget)
            TextField("$", text: $monthlyBudgetText)
                .keyboardType(.decimalPad)
                .textFieldStyle(.roundedBorder)
                .font(.title3)
                .disabled(!showBudget)
            Button {
                finish()
            } label: {
                Text("Start using Xpense")
            }
            .buttonStyle(.glassProminent)
        }
    }

    private func finish() {
        let settings = AppSettings.current(context: context)
        if showBudget {
            let cleaned = monthlyBudgetText.replacingOccurrences(of: "$", with: "").replacingOccurrences(of: " ", with: "")
            settings.monthlyBudget = Double(cleaned)
        } else {
            settings.monthlyBudget = nil
        }
        try? context.save()
        onFinished()
    }
}

// MARK: - Passcode field (dots + secure digit entry)

struct PasscodeField: View {
    let title: String
    @Binding var value: String
    var onMax: () -> Void = {}
    let maxCount = 6

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.subheadline.weight(.semibold))
            HStack(spacing: 10) {
                ForEach(0..<maxCount, id: \.self) { i in
                    Circle()
                        .fill(i < value.count ? Color.blue : Color.secondary.opacity(0.25))
                        .frame(width: 14, height: 14)
                        .animation(.easeOut(duration: 0.12), value: value.count)
                }
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, 8)
            SecureField("", text: $value, prompt: Text("••••••").foregroundStyle(.tertiary))
                .keyboardType(.numberPad)
                .autocorrectionDisabled()
                .textContentType(.newPassword)
                .onChange(of: value) { _, newValue in
                    let cleaned = String(newValue.filter(\.isNumber).prefix(maxCount))
                    if cleaned != newValue { value = cleaned }
                    if value.count >= 4 { onMax() }
                }
        }
    }
}

// MARK: - Custom category sheet

struct CustomCategorySheet: View {
    var onSave: (String, String, String) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var icon = "tag.fill"
    @State private var hex = "5864f4"

    private let icons = ["tag.fill", "lightbulb.fill", "heart.fill", "briefcase.fill", "graduationcap.fill", "gift.fill", "banknote.fill"]
    private let colors = ["5864f4", "ff9f0a", "30d158", "ff375f", "64d2ff", "bf5af2"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("e.g. Investments", text: $name)
                }
                Section("Icon") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 10) {
                        ForEach(icons, id: \.self) { sym in
                            Button {
                                icon = sym
                            } label: {
                                Image(systemName: sym)
                                    .font(.title3)
                                    .frame(width: 44, height: 44)
                                    .background(icon == sym ? Color.blue.opacity(0.2) : Color.secondary.opacity(0.08), in: .rect(cornerRadius: 10))
                                    .foregroundStyle(icon == sym ? Color.blue : .primary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                Section("Color") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 10) {
                        ForEach(colors, id: \.self) { c in
                            Circle()
                                .fill(Color(hex: c))
                                .frame(width: 30, height: 30)
                                .overlay {
                                    if hex == c {
                                        Circle().strokeBorder(.white, lineWidth: 3)
                                    }
                                }
                                .onTapGesture { hex = c }
                        }
                    }
                }
            }
            .navigationTitle("New category")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        let clean = name.trimmingCharacters(in: .whitespaces)
                        onSave(clean.isEmpty ? "Custom" : clean, icon, hex)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
