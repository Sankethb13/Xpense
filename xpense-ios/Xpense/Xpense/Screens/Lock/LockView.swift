import SwiftUI

/// Remembered Face ID preference from setup. It only gates whether we
/// *offer* the biometric prompt — the real security is the passcode +
/// the encrypted vault.
final class FaceIDState: @unchecked Sendable {
    static let shared = FaceIDState()
    private var _enabled = false
    private let lock = NSLock()

    var isEnabled: Bool {
        lock.lock(); defer { lock.unlock() }
        return _enabled
    }

    func setEnabled(_ value: Bool) {
        lock.lock(); _enabled = value; lock.unlock()
    }
}

/// The unlock screen. Face ID prompt fires on appear (if enabled);
/// the keypad is always available as the fallback.
struct LockView: View {
    var onUnlocked: () -> Void

    @State private var entry: String = ""
    @State private var failed: Bool = false
    @State private var showFaceID: Bool = false
    @State private var faceIDFailed: Bool = false

    private let digits = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "", "0", "⌫"]

    var body: some View {
        ZStack {
            GlassBackground()
            VStack(spacing: 28) {
                Spacer()
                VStack(spacing: 10) {
                    Text("9:41")
                        .font(.system(size: 64, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text("Xpense is locked")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                Spacer()

                if FaceIDState.shared.isEnabled && !faceIDFailed {
                    Button {
                        attemptFaceID()
                    } label: {
                        VStack(spacing: 8) {
                            Image(systemName: "face.id")
                                .font(.system(size: 34))
                                .foregroundStyle(.blue)
                            Text("Unlock with Face ID")
                                .font(.subheadline.weight(.semibold))
                        }
                        .frame(width: 150, height: 150)
                        .background(.thinMaterial, in: .circle)
                        .glassEffect(.regular, in: .circle) // GLASS: iOS 26
                    }
                }

                Text(entry.isEmpty ? "Enter passcode" : "")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(height: 18)

                HStack(spacing: 14) {
                    ForEach(0..<6, id: \.self) { i in
                        Circle()
                            .fill(i < entry.count ? Color.blue : Color.secondary.opacity(0.25))
                            .frame(width: 12, height: 12)
                            .animation(.easeOut(duration: 0.15), value: entry.count)
                    }
                }
                .frame(width: 140, height: 24)

                if failed {
                    Text("Wrong passcode — try again")
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .frame(height: 18)
                }

                VStack(spacing: 12) {
                    ForEach(Array(stride(from: 0, to: 12, by: 3)), id: \.self) { row in
                        HStack(spacing: 22) {
                            ForEach(0..<3, id: \.self) { col in
                                let d = digits[row + col]
                                if d.isEmpty {
                                    Spacer().frame(width: 60, height: 60)
                                } else {
                                    Button {
                                        key(d)
                                    } label: {
                                        Text(d == "⌫" ? "⌫" : d)
                                            .font(.system(size: 28, weight: .medium, design: .rounded))
                                            .frame(width: 60, height: 60)
                                            .background(.thinMaterial, in: .circle)
                                            .glassEffect(.regular, in: .circle) // GLASS: iOS 26
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }
            .padding(24)
        }
        .onChange(of: entry) { _, newValue in
            failed = false
            // Auto-submit at 4+ digits.
            if newValue.count >= 4 {
                Task { await submit() }
            }
        }
    }

    private func key(_ d: String) {
        if d == "⌫" {
            if !entry.isEmpty { entry.removeLast() }
        } else {
            if entry.count < 6 { entry.append(d) }
        }
    }

    private func attemptFaceID() {
        Task {
            let ok = await FaceIDService.authenticate(reason: "Unlock Xpense")
            if ok {
                Vault.shared.unlock()
                onUnlocked()
            } else {
                faceIDFailed = true
                // Keep the keypad as fallback.
            }
        }
    }

    private func submit() async {
        let code = entry
        entry = ""
        // PBKDF2 (600k rounds) is slow — never run it on the main thread.
        let ok = await Task.detached {
            KeychainStore.verifyPasscode(code)
        }.value
        if ok {
            Vault.shared.unlock()
            onUnlocked()
        } else {
            failed = true
            faceIDFailed = true // require re-prompt after a bad passcode
        }
    }
}
