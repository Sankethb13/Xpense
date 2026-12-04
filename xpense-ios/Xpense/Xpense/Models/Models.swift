import Foundation
import SwiftData

// MARK: - Category

@Model
final class Category {
    var id: UUID
    var name: String
    /// SF Symbol name, e.g. "house.fill".
    var icon: String
    /// Category color as hex, e.g. "5864f4".
    var colorHex: String
    var isEnabled: Bool
    var isPreset: Bool

    init(
        id: UUID = UUID(),
        name: String,
        icon: String,
        colorHex: String,
        isEnabled: Bool = true,
        isPreset: Bool = true
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.colorHex = colorHex
        self.isEnabled = isEnabled
        self.isPreset = isPreset
    }
}

// MARK: - Expense

@Model
final class Expense {
    var id: UUID
    var amount: Decimal
    var date: Date
    /// The note, encrypted with the on-device AES key. Empty when there is no note.
    var noteEncrypted: String
    var category: Category?
    var project: Project?

    init(
        id: UUID = UUID(),
        amount: Decimal,
        date: Date = .now,
        noteEncrypted: String = "",
        category: Category? = nil,
        project: Project? = nil
    ) {
        self.id = id
        self.amount = amount
        self.date = date
        self.noteEncrypted = noteEncrypted
        self.category = category
        self.project = project
    }
}

// MARK: - Project

@Model
final class Project {
    var id: UUID
    var name: String
    var icon: String
    var colorHex: String
    var budget: Double?
    var startDate: Date

    /// Deleting a project keeps its expenses (the link is nulled out).
    @Relationship(deleteRule: .nullify, inverse: \Expense.project)
    var expenses: [Expense] = []

    init(
        id: UUID = UUID(),
        name: String,
        icon: String = "flag.fill",
        colorHex: String = "5864f4",
        budget: Double? = nil,
        startDate: Date = .now
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.colorHex = colorHex
        self.budget = budget
        self.startDate = startDate
    }

    var totalSpent: Decimal {
        expenses.reduce(Decimal.zero) { $0 + $1.amount }
    }
}

// MARK: - CategoryLimit

/// A monthly cap for one category, shown on the Insights tab.
@Model
final class CategoryLimit {
    var id: UUID
    var categoryID: UUID
    var amount: Double
    var updatedAt: Date

    init(id: UUID = UUID(), categoryID: UUID, amount: Double, updatedAt: Date = .now) {
        self.id = id
        self.categoryID = categoryID
        self.amount = amount
        self.updatedAt = updatedAt
    }
}

// MARK: - AppSettings

@Model
final class AppSettings {
    var id: Int
    var monthlyBudget: Double?

    init(id: Int = 1, monthlyBudget: Double? = nil) {
        self.id = id
        self.monthlyBudget = monthlyBudget
    }

    static func current(context: ModelContext) -> AppSettings {
        if let existing = try? context.fetch(FetchDescriptor<AppSettings>()).first {
            return existing
        }
        let settings = AppSettings()
        context.insert(settings)
        try? context.save()
        return settings
    }
}

// MARK: - Presets & seeding

enum CategoryPresets {
    static let all: [(name: String, icon: String, hex: String)] = [
        ("Housing", "house.fill", "5864f4"),
        ("Food & Dining", "fork.knife", "ff9f0a"),
        ("Transport", "tram.fill", "30d158"),
        ("Entertainment", "ticket.fill", "ff375f"),
        ("Medical", "cross.case.fill", "64d2ff"),
        ("Other", "sparkles", "aeaeb2"),
    ]

    /// Inserts the preset categories on first launch, once.
    static func seedIfNeeded(context: ModelContext) {
        let count = (try? context.fetchCount(FetchDescriptor<Category>())) ?? 0
        guard count == 0 else { return }
        for preset in all {
            context.insert(Category(name: preset.name, icon: preset.icon, colorHex: preset.hex))
        }
        try? context.save()
    }
}
