import SwiftUI
import SwiftData

/// Routes between Setup (first launch) → Lock → Main app,
/// and re-locks the app after a background timeout.
struct RootView: View {
    enum Phase {
        case deciding, setup, locked, unlocked
    }

    @State private var phase: Phase = .deciding
    @State private var backgroundedAt: Date?
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.modelContext) private var context

    var body: some View {
        Group {
            switch phase {
            case .deciding:
                ProgressView("Getting ready…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .setup:
                SetupFlow(onFinished: { phase = .unlocked })
            case .locked:
                LockView(onUnlocked: { phase = .unlocked })
            case .unlocked:
                TabRootView()
            }
        }
        .onAppear {
            CategoryPresets.seedIfNeeded(context: context)
            phase = KeychainStore.hasPasscode ? .locked : .setup
        }
        .onChange(of: scenePhase) { _, newValue in
            switch newValue {
            case .background:
                backgroundedAt = .now
            case .active:
                if let started = backgroundedAt {
                    backgroundedAt = nil
                    // Re-lock after 60 s in the background.
                    if Date().timeIntervalSince(started) > SecurityState.lockTimeout, phase == .unlocked {
                        Vault.shared.lock()
                        phase = .locked
                    }
                }
            default:
                break
            }
        }
    }
}
