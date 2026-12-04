import SwiftUI
import SwiftData

/// Month tab: totals, budget bar, day-grouped expense list.
struct MonthView: View {
    @State private var anchorMonth = Date()
    @Environment(\.modelContext) private var context

    private var monthLabel: String {
        anchorMonth.formatted(.dateTime.month(.wide).year())
    }

    private var monthExpenses: [Expense] {
        let start = anchorMonth.startOfMonth
        let end = anchorMonth.endOfMonth
        return (try? context.fetch(
            FetchDescriptor<Expense>(predicate: #Predicate { $0.date >= start && $0.date <= end })
        ))?.sorted { $0.date > $1.date } ?? []
    }

    private var total: Decimal {
        monthExpenses.reduce(.zero) { $0 + $1.amount }
    }

    private var budget: Double? {
        AppSettings.current(context: context).monthlyBudget
    }

    var body: some View {
        ZStack {
            GlassBackground()
            NavigationStack {
                ScrollView {
                    VStack(spacing: 16) {
                        summaryCard
                        groupedList
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
                }
                .navigationTitle("Xpense")
                .navigationBarTitleDisplayMode(.large)
            }
        }
        .onAppear { anchorMonth = .now }
    }

    // MARK: Summary card

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                monthControls
                Spacer()
                Text(monthLabel)
                    .font(.headline.weight(.semibold))
            }
            Text(total.money)
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
            if let budget, budget > 0 {
                let spent = total.asDouble
                let left = max(0, budget - spent)
                VStack(spacing: 6) {
                    HStack {
                        Text("Budget \(budget.money)")
                        Spacer()
                        Text(left > 0 ? "\(left.money) left" : "\(spent - budget.money) over")
                            .foregroundStyle(left > 0 ? .primary : .red)
                    }
                    .font(.caption)
                    .foregroundStyle(left > 0 ? .secondary : .red)
                    ProgressView(value: min(spent / budget, 1), total: 1)
                        .tint(spent > budget ? .red : .blue)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private var monthControls: some View {
        HStack(spacing: 8) {
            Button {
                anchorMonth = Calendar.current.date(byAdding: .month, value: -1, to: anchorMonth)!
            } label: {
                Image(systemName: "chevron.left")
                    .font(.headline)
                    .frame(width: 34, height: 34)
                    .background(.thinMaterial, in: .circle)
            }
            Button {
                anchorMonth = Calendar.current.date(byAdding: .month, value: 1, to: anchorMonth)!
            } label: {
                Image(systemName: "chevron.right")
                    .font(.headline)
                    .frame(width: 34, height: 34)
                    .background(.thinMaterial, in: .circle)
            }
        }
        .buttonStyle(.plain)
        .tint(.primary)
    }

    // MARK: Grouped list

    private struct DayGroup: Identifiable {
        let day: Date
        let items: [Expense]
        var id: Date { day }
    }

    private var grouped: [DayGroup] {
        let cal = Calendar.current
        let groups = Dictionary(grouping: monthExpenses) { cal.startOfDay(for: $0.date) }
        return groups.sorted { $0.key > $1.key }
            .map { DayGroup(day: $0.key, items: $0.value) }
    }

    private var groupedList: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(grouped) { group in
                VStack(alignment: .leading, spacing: 8) {
                    Text(dayLabel(for: group.day))
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                    ForEach(group.items) { expense in
                        ExpenseRow(expense: expense)
                            .contextMenu {
                                Button(role: .destructive) {
                                    delete(expense)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                    }
                }
            }
            if monthExpenses.isEmpty {
                ContentUnavailableView(
                    "No expenses yet",
                    systemImage: "creditcard",
                    description: "Tap the + tab to add your first one."
                )
            }
        }
    }

    private func dayLabel(for date: Date) -> String {
        if Calendar.current.isDateInToday(date) { return "Today" }
        if Calendar.current.isDateInYesterday(date) { return "Yesterday" }
        return date.formatted(.dateTime.month(.abbreviated).day())
    }

    private func delete(_ expense: Expense) {
        context.delete(expense)
        try? context.save()
    }
}

// MARK: - Row

struct ExpenseRow: View {
    let expense: Expense

    var body: some View {
        HStack(spacing: 12) {
            CategoryIcon(category: expense.category, size: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text(expense.category?.name ?? "Uncategorized")
                    .font(.subheadline.weight(.semibold))
                HStack(spacing: 4) {
                    if let project = expense.project {
                        Label(project.name, systemImage: "flag")
                    }
                    let note = Vault.shared.decrypt(expense.noteEncrypted)
                    if !note.isEmpty {
                        Text("· \(note)").lineLimit(1)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
            Text(expense.amount.money)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
        }
        .glassCard(cornerRadius: 20)
    }
}

struct CategoryIcon: View {
    let category: Category?
    var size: CGFloat = 42

    var body: some View {
        Image(systemName: category?.icon ?? "questionmark.circle")
            .font(.system(size: size * 0.42, weight: .semibold))
            .foregroundStyle(category.map { Color(hex: $0.colorHex) } ?? .secondary)
            .frame(width: size, height: size)
            .background(
                (category.map { Color(hex: $0.colorHex).opacity(0.18) } ?? Color.secondary.opacity(0.15)),
                in: .rect(cornerRadius: size * 0.3)
            )
    }
}
