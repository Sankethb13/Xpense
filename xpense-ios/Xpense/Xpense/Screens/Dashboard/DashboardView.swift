import SwiftUI
import SwiftData
import Charts

/// Insights tab: weekly / monthly / per-project views, donut with a
/// Total↔Top toggle, and category limits.
struct DashboardView: View {
    @State private var view: DashboardViewKind = .monthly
    @State private var donutShowsTop = false
    @State private var filterProject: Project?
    @State private var showNewLimit = false

    @Environment(\.modelContext) private var context

    enum DashboardViewKind: String, CaseIterable, Identifiable {
        case weekly = "This week"
        case monthly = "This month"
        case project = "Project"
        var id: String { rawValue }
    }

    struct CategorySlice: Identifiable {
        let category: Category
        let total: Decimal
        let share: Double
        var id: UUID { category.id }
    }

    struct LimitEntry: Identifiable {
        let limit: CategoryLimit
        let category: Category?
        let spent: Decimal
        var id: UUID { limit.id }
    }

    private struct DayBucket: Identifiable {
        let index: Int
        let label: String
        let amount: Double
        var id: Int { index }
    }

    var body: some View {
        ZStack {
            GlassBackground()
            NavigationStack {
                ScrollView {
                    VStack(spacing: 16) {
                        chipRow
                        switch view {
                        case .weekly: weeklyCard
                        case .monthly:
                            donutCard
                            topSpendingCard
                        case .project: projectCards
                        }
                        limitsCard
                        insightCard
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
                }
                .navigationTitle("Insights")
                .navigationBarTitleDisplayMode(.large)
            }
        }
        .onAppear {
            let projects = (try? context.fetch(FetchDescriptor<Project>())) ?? []
            filterProject = projects.first
        }
    }

    // MARK: Chips

    private var chipRow: some View {
        HStack(spacing: 8) {
            ForEach(DashboardViewKind.allCases) { kind in
                Button {
                    view = kind
                    donutShowsTop = false
                } label: {
                    Text(kind.rawValue)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(view == kind ? Color.blue.opacity(0.15) : Color.primary.opacity(0.05), in: .capsule)
                        .overlay {
                            if view == kind {
                                Capsule().stroke(Color.blue, lineWidth: 1.5)
                            }
                        }
                        .foregroundStyle(view == kind ? Color.blue : .primary)
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
    }

    // MARK: Data

    private var weekExpenses: [Expense] {
        let start = Date.startOfCurrentWeek
        let end = start.addingTimeInterval(7 * 86400)
        return (try? context.fetch(
            FetchDescriptor<Expense>(predicate: #Predicate { $0.date >= start && $0.date < end })
        )) ?? []
    }

    private var monthExpenses: [Expense] {
        let start = Date().startOfMonth
        let end = Date().endOfMonth
        return (try? context.fetch(
            FetchDescriptor<Expense>(predicate: #Predicate { $0.date >= start && $0.date <= end })
        )) ?? []
    }

    private var allCategories: [Category] {
        (try? context.fetch(FetchDescriptor<Category>())) ?? []
    }

    private var byCategory: [CategorySlice] {
        let totalD = monthExpenses.reduce(Decimal.zero) { $0 + $1.amount }.asDouble
        let groups = Dictionary(grouping: monthExpenses) { $0.category }
        return groups.compactMap { cat, expenses -> CategorySlice? in
            guard let cat else { return nil }
            let sum = expenses.reduce(Decimal.zero) { $0 + $1.amount }
            return CategorySlice(category: cat, total: sum, share: totalD > 0 ? sum.asDouble / totalD : 0)
        }
        .sorted { $0.total > $1.total }
    }

    private var limitEntries: [LimitEntry] {
        let all = (try? context.fetch(FetchDescriptor<CategoryLimit>())) ?? []
        return all.map { limit in
            LimitEntry(
                limit: limit,
                category: allCategories.first { $0.id == limit.categoryID },
                spent: monthExpenses.filter { $0.category?.id == limit.categoryID }
                    .reduce(Decimal.zero) { $0 + $1.amount }
            )
        }
    }

    // MARK: Weekly card

    private var weeklyCard: some View {
        let total = weekExpenses.reduce(Decimal.zero) { $0 + $1.amount }
        let buckets: [DayBucket] = (0..<7).map { offset in
            let day = Date.startOfCurrentWeek.addingTimeInterval(Double(offset) * 86400)
            let inDay = weekExpenses
                .filter { Calendar.current.isDate($0.date, inSameDayAs: day) }
                .reduce(Decimal.zero) { $0 + $1.amount }
            return DayBucket(
                index: offset,
                label: day.formatted(.dateTime.weekday(.narrow)),
                amount: inDay.asDouble
            )
        }
        let peak = buckets.max { $0.amount < $1.amount }

        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Week monitor").font(.headline.bold())
                Spacer()
                Text("Daily avg \((total.asDouble / 7).money)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Week total").font(.caption2).foregroundStyle(.secondary)
                    Text(total.money).font(.title3.bold()).monospacedDigit()
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Peak day").font(.caption2).foregroundStyle(.secondary)
                    Text(peak.map { $0.label } ?? "—").font(.headline.bold())
                }
                Spacer()
            }
            Chart(buckets) { bucket in
                BarMark(
                    x: .value("Day", bucket.label),
                    y: .value("Amount", bucket.amount)
                )
                .foregroundStyle(bucket.index == peak?.index ? Color.red : Color.blue)
                .cornerRadius(5)
            }
            .frame(height: 140)
            .padding(.top, 4)
        }
        .glassCard()
    }

    // MARK: Monthly cards

    private var donutCard: some View {
        let slices = byCategory
        let total = slices.reduce(Decimal.zero) { $0 + $1.total }
        let top = slices.first

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("By category").font(.headline.bold())
                Spacer()
                Button {
                    donutShowsTop.toggle()
                } label: {
                    Text(donutShowsTop ? "Total" : "Top")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(donutShowsTop ? Color.blue.opacity(0.2) : Color.primary.opacity(0.06), in: .capsule)
                        .foregroundStyle(donutShowsTop ? Color.blue : .secondary)
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: 16) {
                ZStack {
                    Chart(slices) { slice in
                        SectorMark(
                            angle: .value("Amount", slice.total.asDouble),
                            innerRadius: .ratio(0.62),
                            angularInset: 1.5
                        )
                        .foregroundStyle(Color(hex: slice.category.colorHex))
                        .cornerRadius(4)
                    }
                    VStack(spacing: 2) {
                        if donutShowsTop {
                            Text(top?.category.name ?? "—")
                                .font(.headline.bold())
                                .lineLimit(1)
                            Text("Top · \(Int((top?.share ?? 0) * 100))%")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        } else {
                            Text(total.money)
                                .font(.headline.bold())
                                .monospacedDigit()
                            Text("This month")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(width: 170, height: 170)

                VStack(alignment: .leading, spacing: 6) {
                    ForEach(slices.prefix(5)) { slice in
                        HStack(spacing: 8) {
                            Circle()
                                .fill(Color(hex: slice.category.colorHex))
                                .frame(width: 10, height: 10)
                            Text(slice.category.name)
                                .font(.caption.weight(.semibold))
                            Spacer()
                            Text("\(Int(slice.share * 100))%")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                    if slices.isEmpty {
                        Text("No expenses yet")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .glassCard()
    }

    private var topSpendingCard: some View {
        let slices = byCategory
        return VStack(alignment: .leading, spacing: 10) {
            Text("Top spending").font(.headline.bold())
            ForEach(slices.prefix(5)) { slice in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(slice.category.name).font(.caption.weight(.semibold))
                        Spacer()
                        Text(slice.total.money).font(.caption.weight(.bold)).monospacedDigit()
                    }
                    ProgressView(value: min(slice.share, 1))
                        .tint(Color(hex: slice.category.colorHex))
                        .frame(height: 8)
                }
            }
            if slices.isEmpty {
                Text("No expenses this month yet.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .glassCard()
    }

    // MARK: Project card

    @ViewBuilder
    private var projectCards: some View {
        if let project = filterProject {
            VStack(alignment: .leading, spacing: 12) {
                Label(project.name, systemImage: project.icon)
                    .font(.headline.bold())
                ProjectProgressRow(project: project)
                Text("See its expenses on the Projects tab.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassCard()
        } else {
            Text("No projects yet. Create one on the Projects tab.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .glassCard()
        }
    }

    // MARK: Limits card

    private var limitsCard: some View {
        let entries = limitEntries
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Category limits").font(.headline.bold())
                Spacer()
                Button {
                    showNewLimit = true
                } label: {
                    Label("Add", systemImage: "plus")
                        .font(.caption.weight(.bold))
                }
                .buttonStyle(.plain)
            }
            ForEach(entries) { entry in
                LimitRow(entry: entry)
            }
            if entries.isEmpty {
                Text("No limits yet. Set a monthly cap for any category.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .glassCard()
        .sheet(isPresented: $showNewLimit) {
            NewLimitSheet()
                .presentationDetents([.medium])
        }
    }

    // MARK: Insight card

    @ViewBuilder
    private var insightCard: some View {
        let entries = limitEntries
        let over = entries.filter { $0.limit.amount > 0 && $0.spent.asDouble > $0.limit.amount }
        if let first = over.first {
            let overBy = first.spent.asDouble - first.limit.amount
            return HStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .font(.title3)
                Text("\(first.category?.name ?? "A category") is over its limit (\(overBy.money) over). Consider raising it or trimming spend.")
                    .font(.footnote.weight(.semibold))
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
            }
            .glassCard(cornerRadius: 20)
        } else {
            return HStack(spacing: 12) {
                Image(systemName: "checkmark.seal.fill")
                    .foregroundStyle(.green)
                    .font(.title3)
                Text(entries.isEmpty
                     ? "Set a category limit to get smarter insights."
                     : "All categories are under their limits — nice work.")
                    .font(.footnote.weight(.semibold))
                Spacer(minLength: 0)
            }
            .glassCard(cornerRadius: 20)
        }
    }
}

// MARK: - Limit row

struct LimitRow: View {
    let entry: DashboardView.LimitEntry

    private var ratio: Double {
        guard entry.limit.amount > 0 else { return 0 }
        return entry.spent.asDouble / entry.limit.amount
    }

    private var badgeText: String {
        if ratio > 1 {
            let overBy = entry.spent.asDouble - entry.limit.amount
            return "Over by \(overBy.money)"
        } else if ratio > 0.8 {
            return "\(Int(ratio * 100))%"
        } else {
            return "On track"
        }
    }

    private var badgeColor: Color {
        ratio > 1 ? .red : (ratio > 0.8 ? .orange : .green)
    }

    var body: some View {
        HStack(spacing: 10) {
            CategoryIcon(category: entry.category, size: 34)
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(entry.category?.name ?? "Unknown")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Text("\(entry.spent.money) / \(entry.limit.amount.money)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                ProgressView(value: min(ratio, 1))
                    .tint(badgeColor)
                    .frame(height: 8)
            }
            Text(badgeText)
                .font(.caption2.weight(.bold))
                .foregroundStyle(badgeColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(badgeColor.opacity(0.15), in: .capsule)
        }
    }
}

// MARK: - New limit sheet

struct NewLimitSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var categoryID: UUID?
    @State private var amountText: String = ""

    private var categories: [Category] {
        (try? context.fetch(FetchDescriptor<Category>(
            predicate: #Predicate { $0.isEnabled }
        ), sortBy: [SortDescriptor(\Category.name)])) ?? []
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Category") {
                    Picker("Category", selection: $categoryID) {
                        Text("Choose…").tag(UUID?.none)
                        ForEach(categories) { cat in
                            Label(cat.name, systemImage: cat.icon).tag(Optional(cat.id))
                        }
                    }
                }
                Section("Monthly limit") {
                    TextField("$", text: $amountText)
                        .keyboardType(.decimalPad)
                }
            }
            .navigationTitle("New limit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save()
                    }
                    .disabled(categoryID == nil || (Double(amountText) ?? 0) <= 0)
                }
            }
        }
    }

    private func save() {
        guard let categoryID, let amount = Double(amountText), amount > 0 else { return }
        var descriptor = FetchDescriptor<CategoryLimit>()
        descriptor.predicate = #Predicate { $0.categoryID == categoryID }
        if let existing = (try? context.fetch(descriptor))?.first {
            existing.amount = amount
            existing.updatedAt = .now
        } else {
            context.insert(CategoryLimit(categoryID: categoryID, amount: amount))
        }
        try? context.save()
        dismiss()
    }
}

// MARK: - Project progress (shared with the Projects tab)

struct ProjectProgressRow: View {
    let project: Project

    var body: some View {
        let total = project.totalSpent
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Spent \(total.money)")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if let budget = project.budget {
                    Text("of \(budget.money) budget")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("no budget")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            if let budget = project.budget, budget > 0 {
                ProgressView(value: min(total.asDouble / budget, 1))
                    .tint(total.asDouble > budget ? .red : .blue)
            }
        }
    }
}
