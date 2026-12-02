import SwiftUI
import CloudKit

/// Which Dialed this is, and where to find out more about it.
enum About {
    static let website = URL(string: "https://mosattler.github.io/dialed/")!
    static let support = URL(string: "https://mosattler.github.io/dialed/support/")!
    static let privacy = URL(string: "https://mosattler.github.io/dialed/privacy/")!
    static let source = URL(string: "https://github.com/MoSattler/dialed")!

    /// "0.6.1 (1)": the version and build from the app's Info.plist, as TestFlight shows them.
    static var version: String? {
        let info = Bundle.main.infoDictionary
        guard let version = info?["CFBundleShortVersionString"] as? String else { return nil }
        guard let build = info?["CFBundleVersion"] as? String else { return version }
        return "\(version) (\(build))"
    }
}

/// The Settings tab: the daily reminder and iCloud sync, then the version and links about Dialed.
struct SettingsView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ReminderToggle()
                SyncToggle()

                VStack(spacing: 0) {
                    if let version = About.version {
                        HStack {
                            Text("Version").foregroundStyle(Theme.muted)
                            Spacer()
                            Text(version).monospacedDigit().foregroundStyle(Theme.ink)
                        }
                        .frame(minHeight: 48)
                        .accessibilityElement(children: .combine)
                        Divider().overlay(Theme.line)
                    }
                    link("Website", About.website)
                    Divider().overlay(Theme.line)
                    link("Support", About.support)
                    Divider().overlay(Theme.line)
                    link("Privacy policy", About.privacy)
                    Divider().overlay(Theme.line)
                    link("Source code on GitHub", About.source)
                }
                .font(.system(size: 16))
                .padding(.horizontal, 14)
                .card(padding: 0)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(Theme.ground)
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.large)
    }

    /// A row that opens a page in the browser, with an arrow saying so.
    private func link(_ label: String, _ destination: URL) -> some View {
        Link(destination: destination) {
            HStack {
                Text(label).foregroundStyle(Theme.ink)
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.tick)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
    }
}

/// The iCloud sync switch, as a card. Off until turned on. While on, says if this iPhone isn't
/// signed in to iCloud, since nothing syncs then.
private struct SyncToggle: View {
    @AppStorage(Store.syncKey) private var sync = false
    @State private var hasAccount = true

    var body: some View {
        Toggle(isOn: $sync) {
            VStack(alignment: .leading, spacing: 2) {
                Text("iCloud sync")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(detail)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
            }
        }
        .tint(Theme.blue)
        .card(padding: 14)
        .task(id: sync) {
            guard sync else { return }
            let status = try? await CKContainer(identifier: Store.cloudContainer).accountStatus()
            hasAccount = status == .available
        }
    }

    private var detail: String {
        guard sync else { return "Off. Your habits stay on this iPhone." }
        return hasAccount ? "Your habits, on every iPhone with your Apple Account" : "Sign in to iCloud on this iPhone to sync"
    }
}
