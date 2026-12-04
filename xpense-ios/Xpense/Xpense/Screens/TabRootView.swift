import SwiftUI

/// Main navigation: Month, Insights, Projects, Statement + a quiet
/// "+" tab that opens the quick-add sheet (no center capsule — by design).
struct TabRootView: View {
    enum Tab: Int, CaseIterable {
        case month, insights, projects, statement, add
    }

    @State private var selection: Tab = .month
    @State private var showQuickAdd = false

    var body: some View {
        TabView(selection: $selection) {
            MonthView()
                .tabItem { Label("Month", systemImage: "calendar") }
                .tag(Tab.month)

            DashboardView()
                .tabItem { Label("Insights", systemImage: "chart.pie") }
                .tag(Tab.insights)

            ProjectsView()
                .tabItem { Label("Projects", systemImage: "briefcase") }
                .tag(Tab.projects)

            StatementView()
                .tabItem { Label("Statement", systemImage: "doc.text") }
                .tag(Tab.statement)

            // The "+" tab: selecting it just presents the sheet; the tab is
            // not a destination of its own.
            Color.clear
                .tabItem { Label("Add", systemImage: "plus") }
                .tag(Tab.add)
        }
        .onChange(of: selection) { _, newTab in
            if newTab == .add {
                selection = .month
                showQuickAdd = true
            }
        }
        .sheet(isPresented: $showQuickAdd) {
            QuickAddSheet()
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }
}
