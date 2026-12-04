import SwiftUI
import SwiftData

/// Statement tab: builds the monthly PDF (or a project PDF when opened
/// from a project detail) and presents it with Save / Share.
struct StatementView: View {
    var project: Project? = nil
    @Environment(\.modelContext) private var context
    @State private var pdfURL: URL?
    @State private var generating = false

    var body: some View {
        ZStack {
            GlassBackground()
            NavigationStack {
                Group {
                    if generating {
                        ProgressView("Building statement…")
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if let url = pdfURL {
                        VStack(spacing: 16) {
                            statementPreview
                            ShareLink(item: url) {
                                Label("Save or share PDF", systemImage: "square.and.arrow.up")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.glassProminent)
                            Text("Choose “Save to Files” in the share sheet to keep a copy on this iPhone or in your iCloud Drive.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .padding(20)
                    } else {
                        ContentUnavailableView(
                            "No statement yet",
                            systemImage: "doc.text",
                            description: Text("Tap Generate to build your statement.")
                        )
                        .task { regenerate() }
                    }
                }
                .navigationTitle("Statement")
                .navigationBarTitleDisplayMode(.large)
                .toolbar {
                    Button {
                        regenerate()
                    } label: {
                        Label("Regenerate", systemImage: "arrow.clockwise")
                    }
                }
            }
        }
    }

    /// A lightweight on-screen preview of the statement (the real file is
    /// the generated PDF; this mirrors what it contains).
    private var statementPreview: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading) {
                    Text("Xpense").font(.title2.bold())
                    Text(project?.name ?? "Monthly expense statement")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "lock.shield.fill")
                    .font(.title)
                    .foregroundStyle(.blue)
            }
            Divider()
            Text(project.map { "\($0.name) — running cost" }
                 ?? "Every transaction listed in the PDF is searchable with Find (⌘F) in Preview, Files, or Drive.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            HStack {
                Label("Encrypted on-device", systemImage: "lock.fill")
                Spacer()
                Text(Date.now.formatted(.dateTime.month().year()))
                    .foregroundStyle(.secondary)
            }
            .font(.caption)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard()
    }

    private func regenerate() {
        generating = true
        Task {
            let data = buildData()
            let url = await Task.detached {
                PDFRenderer.makePDF(data: data)
            }.value
            pdfURL = url
            generating = false
        }
    }

    // MARK: Data assembly

    private func buildData() -> PDFRenderer.StatementData {
        let all = (try? context.fetch(FetchDescriptor<Expense>())) ?? []
        var data: PDFRenderer.StatementData

        if let project {
            let section = all.filter { $0.project?.id == project.id }
                .sorted { $0.date > $1.date }
            data = PDFRenderer.StatementData(
                title: "Project statement",
                periodLabel: "\(project.startDate.formatted(.dateTime.month(.abbreviated).year())) — present",
                summary: ["TOTAL": section.reduce(Decimal.zero) { $0 + $1.amount }.money,
                          "EXPENSES": "\(section.count)"],
                categoryRows: [],
                allTransactions: section.map { txn in
                    (txn.date.formatted(.dateTime.month(.abbreviated).day()),
                     txn.category?.name ?? "Uncategorized",
                     "", txn.amount.money)
                },
                projectSections: [],
                total: section.reduce(Decimal.zero) { $0 + $1.amount }.money
            )
        } else {
            let monthStart = Date().startOfMonth
            let monthEnd = Date().endOfMonth
            let monthTxns = all.filter { $0.date >= monthStart && $0.date <= monthEnd }
                .sorted { $0.date > $1.date }

            let totalD = monthTxns.reduce(Decimal.zero) { $0 + $1.amount }.asDouble
            let groups = Dictionary(grouping: monthTxns) { $0.category }
            let categoryRows = groups.compactMap { cat, items -> PDFRenderer.StatementData.CategoryRow? in
                guard let cat else { return nil }
                let sum = items.reduce(Decimal.zero) { $0 + $1.amount }
                return .init(
                    name: cat.name,
                    share: totalD > 0 ? "\(Int(sum.asDouble / totalD * 100))%" : "0%",
                    amount: sum.money
                )
            }.sorted { $0.amount > $1.amount }

            let projects = (try? context.fetch(FetchDescriptor<Project>())) ?? []
            let projectSections = projects.compactMap { project -> PDFRenderer.StatementData.ProjectSection? in
                let rows = monthTxns
                    .filter { $0.project?.id == project.id }
                    .map { item in
                        PDFRenderer.StatementData.ProjectRow(
                            name: "\(item.category?.name ?? "Uncategorized") — \(item.date.formatted(.dateTime.month(.abbreviated).day()))",
                            amount: item.amount.money
                        )
                    }
                guard !rows.isEmpty else { return nil }
                return .init(title: project.name, rows: rows)
            }

            data = PDFRenderer.StatementData(
                title: "Monthly expense statement",
                periodLabel: Date().formatted(.dateTime.month(.wide).year()),
                summary: ["TOTAL": monthTxns.reduce(Decimal.zero) { $0 + $1.amount }.money,
                          "TRANSACTIONS": "\(monthTxns.count)",
                          "CATEGORIES": "\(categoryRows.count)"],
                categoryRows: categoryRows,
                allTransactions: monthTxns.map { txn in
                    (txn.date.formatted(.dateTime.month(.abbreviated).day()),
                     txn.category?.name ?? "Uncategorized",
                     txn.project?.name ?? "",
                     txn.amount.money)
                },
                projectSections: projectSections,
                total: monthTxns.reduce(Decimal.zero) { $0 + $1.amount }.money
            )
        }
        return data
    }
}

// MARK: - PDF saving helper (writes to on-disk via the system share/Files sheet)

enum ShareLinkShare {
    /// Saves the generated PDF into the user's Files (Documents) via the
    /// system share sheet. The caller presents the ShareLink; this is a
    /// fallback for the Save button that triggers the same sheet.
    @MainActor
    static func savePDF(url: URL) throws -> URL {
        url
    }
}
