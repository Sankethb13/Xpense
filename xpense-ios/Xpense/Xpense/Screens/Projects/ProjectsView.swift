import SwiftUI
import SwiftData

/// Projects tab: a card per project (name, spend vs budget, progress),
/// tap into detail, and a "new project" sheet.
struct ProjectsView: View {
    @Environment(\.modelContext) private var context
    @State private var showNewProject = false
    @State private var detail: Project?

    private var projects: [Project] {
        (try? context.fetch(FetchDescriptor<Project>(
            sortBy: [SortDescriptor(\Project.startDate, order: .reverse)]
        ))) ?? []
    }

    var body: some View {
        ZStack {
            GlassBackground()
            NavigationStack {
                Group {
                    if projects.isEmpty {
                        ContentUnavailableView(
                            "No projects yet",
                            systemImage: "briefcase",
                            description: Text("Projects track money toward a big goal — like buying a house.")
                        )
                    } else {
                        ScrollView {
                            VStack(spacing: 13) {
                                ForEach(projects) { project in
                                    NavigationLink(value: project) {
                                        ProjectCard(project: project)
                                    }
                                    .buttonStyle(.plain)
                                }
                                Button {
                                    showNewProject = true
                                } label: {
                                    Label("New project", systemImage: "plus")
                                        .font(.headline)
                                        .foregroundStyle(Color.blue)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 16)
                                }
                                .buttonStyle(.plain)
                                .glassCard(cornerRadius: 22)
                            }
                            .padding(.horizontal, 20)
                            .padding(.bottom, 8)
                        }
                    }
                }
                .navigationTitle("Projects")
                .navigationBarTitleDisplayMode(.large)
                .navigationDestination(for: Project.self) { project in
                    ProjectDetailView(project: project)
                }
                .sheet(isPresented: $showNewProject) {
                    NewProjectSheet()
                        .presentationDetents([.medium])
                }
            }
        }
    }
}

// MARK: - Card

struct ProjectCard: View {
    let project: Project

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: project.icon)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Color(hex: project.colorHex))
                    .frame(width: 46, height: 46)
                    .background(Color(hex: project.colorHex).opacity(0.18), in: .rect(cornerRadius: 15))
                VStack(alignment: .leading, spacing: 2) {
                    Text(project.name)
                        .font(.headline.weight(.bold))
                    Text("Started \(project.startDate.formatted(.dateTime.month(.abbreviated).year())) · \(project.expenses.count) expenses")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            ProjectProgressRow(project: project)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }
}

// MARK: - Detail

struct ProjectDetailView: View {
    let project: Project
    @Environment(\.modelContext) private var context
    @State private var showPDF: Bool = false

    private var expenses: [Expense] {
        project.expenses
            .filter { $0.date >= Date().startOfYear }
            .sorted { $0.date > $1.date }
    }

    var body: some View {
        ZStack {
            GlassBackground()
            ScrollView {
                VStack(spacing: 14) {
                    ProjectProgressRow(project: project)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassCard()

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Recent expenses").font(.headline.bold())
                        ForEach(expenses.prefix(10)) { expense in
                            ExpenseRow(expense: expense)
                        }
                        if expenses.isEmpty {
                            Text("No expenses tagged to this project yet. Use the + tab and pick this project.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassCard()

                    Button {
                        showPDF = true
                    } label: {
                        Label("Export project PDF", systemImage: "doc.badge.arrow.up")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent)
                }
                .padding(.horizontal, 20)
            }
            .navigationTitle(project.name)
            .navigationBarTitleDisplayMode(.inline)
        }
        .sheet(isPresented: $showPDF) {
            StatementView(project: project)
        }
    }
}

// MARK: - New project sheet

struct NewProjectSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var budgetText = ""
    @State private var icon = "flag.fill"
    @State private var colorHex = "5864f4"

    private let icons = ["flag.fill", "house.fill", "airplane", "bicycle", "book.fill", "heart.fill", "car.fill"]
    private let colors = ["5864f4", "ff9f0a", "30d158", "ff375f", "64d2ff", "bf5af2"]

    var body: some View {
        NavigationStack {
            Form {
                Section("Goal") {
                    TextField("e.g. House Purchase", text: $name)
                }
                Section("Budget (optional)") {
                    TextField("$", text: $budgetText)
                        .keyboardType(.decimalPad)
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
                    HStack(spacing: 10) {
                        ForEach(colors, id: \.self) { c in
                            Circle()
                                .fill(Color(hex: c))
                                .frame(width: 30, height: 30)
                                .overlay {
                                    if colorHex == c {
                                        Circle().strokeBorder(.white, lineWidth: 3)
                                    }
                                }
                                .onTapGesture { colorHex = c }
                        }
                        Spacer()
                    }
                }
            }
            .navigationTitle("New project")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        let budget = Double(budgetText.replacingOccurrences(of: "$", with: ""))
                        let project = Project(
                            name: name.trimmingCharacters(in: .whitespaces),
                            icon: icon,
                            colorHex: colorHex,
                            budget: (budget ?? 0) > 0 ? budget : nil
                        )
                        context.insert(project)
                        try? context.save()
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
