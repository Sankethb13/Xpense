import SwiftUI
import SwiftData

/// The quick-add sheet: amount, required category grid, project chips,
/// optional encrypted note. The save button label updates live to show
/// where the expense will land ("Add to July" → "Add to July · House").
struct QuickAddSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var amountText: String = ""
    @State private var selectedCategory: Category?
    @State private var selectedProject: Project?
    @State private var note: String = ""
    @State private var date: Date = .now

    private var categories: [Category] {
        (try? context.fetch(FetchDescriptor<Category>(
            predicate: #Predicate { $0.isEnabled }
        ), sortBy: [SortDescriptor(\Category.name)])) ?? []
    }

    private var projects: [Project] {
        (try? context.fetch(FetchDescriptor<Project>(
            sortBy: [SortDescriptor(\Project.name)]
        ))) ?? []
    }

    private var amount: Decimal {
        Decimal(string: amountText) ?? 0
    }

    private var monthName: String {
        date.formatted(.dateTime.month(.wide))
    }

    private var saveLabel: String {
        let target = "Add to \(monthName)"
        if let project = selectedProject {
            return "\(target) · \(project.name)"
        }
        return target
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    amountSection
                    categorySection
                    projectSection
                    noteSection
                }
                .padding(20)
            }
            .navigationTitle("Add Expense")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    save()
                } label: {
                    Text(saveLabel)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .disabled(amount <= 0 || selectedCategory == nil)
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
            }
        }
    }

    private var amountSection: some View {
        VStack(spacing: 12) {
            TextField("0.00", text: $amountText)
                .font(.system(size: 44, weight: .bold, design: .rounded))
                .multilineTextAlignment(.center)
                .keyboardType(.decimalPad)
                .autocorrectionDisabled()
                .onSubmit { }
        }
        .frame(maxWidth: .infinity)
    }

    private var categorySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Category")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 10) {
                ForEach(categories) { cat in
                    Button {
                        selectedCategory = cat
                    } label: {
                        VStack(spacing: 6) {
                            CategoryIcon(category: cat, size: 44)
                            Text(cat.name)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(selectedCategory?.id == cat.id
                                      ? Color(hex: cat.colorHex).opacity(0.25)
                                      : Color.primary.opacity(0.05))
                                .overlay {
                                    if selectedCategory?.id == cat.id {
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .stroke(Color(hex: cat.colorHex), lineWidth: 2)
                                    }
                                }
                        )
                        .glassEffect(.regular, in: .rect(cornerRadius: 16)) // GLASS: iOS 26
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var projectSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Project (optional)")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            if projects.isEmpty {
                Text("No projects yet — create one on the Projects tab.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        projectChip(nil, label: "None", icon: "circle.slash")
                        ForEach(projects) { project in
                            projectChip(project, label: project.name, icon: project.icon)
                        }
                    }
                }
                if let project = selectedProject {
                    Text("This counts toward \(project.name) — its total and PDF update automatically.")
                        .font(.caption)
                        .foregroundStyle(.green)
                }
            }
        }
    }

    private func projectChip(_ project: Project?, label: String, icon: String) -> some View {
        let isSelected = (selectedProject?.id == project?.id)
        return Button {
            selectedProject = project
        } label: {
            Label(label, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(isSelected ? Color.blue.opacity(0.2) : Color.primary.opacity(0.06), in: .capsule)
                .overlay {
                    if isSelected {
                        Capsule().stroke(Color.blue, lineWidth: 1.5)
                    }
                }
                .foregroundStyle(isSelected ? .blue : .primary)
        }
        .buttonStyle(.plain)
    }

    private var noteSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Note (optional, encrypted on this device)")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            TextField("What was this for?", text: $note)
                .textFieldStyle(.roundedBorder)
            Text("Date: \(date.formatted(date: .abbreviated, time: .omitted))")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
    }

    private func save() {
        guard let category = selectedCategory else { return }
        let expense = Expense(
            amount: amount,
            date: date,
            noteEncrypted: note.isEmpty ? "" : Vault.shared.encrypt(note),
            category: category,
            project: selectedProject
        )
        context.insert(expense)
        try? context.save()
        dismiss()
    }
}
