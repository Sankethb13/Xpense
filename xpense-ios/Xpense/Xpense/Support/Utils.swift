import SwiftUI
import Foundation

// MARK: - Dates

extension Date {
    var startOfMonth: Date {
        Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: self))!
    }

    var startOfYear: Date {
        Calendar.current.date(from: Calendar.current.dateComponents([.year], from: self))!
    }

    var endOfMonth: Date {
        Calendar.current.date(byAdding: DateComponents(month: 1, day: -1), to: startOfMonth)!
    }

    /// The start (midnight) of the current week, Monday-based.
    static var startOfCurrentWeek: Date {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        // Weekday: 1 = Sunday … 7 = Saturday → 0 offset means Monday.
        let daysFromMonday = (cal.component(.weekday, from: today) + 5) % 7
        return cal.date(byAdding: .day, value: -daysFromMonday, to: today)!
    }

    func atStartOfDay() -> Date {
        Calendar.current.startOfDay(for: self)
    }
}

// MARK: - Money

extension Decimal {
    var asDouble: Double {
        (self as NSDecimalNumber).doubleValue
    }

    var money: String {
        asDouble.formatted(.currency(code: "USD")) // v1 is single-currency (USD)
    }
}

extension Double {
    var money: String {
        formatted(.currency(code: "USD"))
    }
}

// MARK: - Colors

extension Color {
    init(hex: String) {
        var value: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&value)
        let r = Double((value >> 16) & 0xFF) / 255
        let g = Double((value >> 8) & 0xFF) / 255
        let b = Double(value & 0xFF) / 255
        self = Color(red: r, green: g, blue: b)
    }
}

// MARK: - App constants

enum SecurityState {
    /// Re-lock the app after this much time in the background.
    static let lockTimeout: TimeInterval = 60
}
