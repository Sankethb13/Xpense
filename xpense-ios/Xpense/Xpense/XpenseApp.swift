import SwiftUI
import SwiftData

@main
struct XpenseApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: [
            Category.self,
            Expense.self,
            Project.self,
            CategoryLimit.self,
            AppSettings.self,
        ])
    }
}
