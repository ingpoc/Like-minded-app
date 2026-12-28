import AppKit
import AuthenticationServices
import SwiftUI
#if canImport(GoogleSignIn)
import GoogleSignIn
#endif

@main
struct LikemindedMacApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var appState = MacAppState()
    @AppStorage("likeminded.appearance") private var appearancePreference = "system"

    init() {
        LikemindedAnalytics.shared.start()
        Task { @MainActor in
            GoogleSignInSupport.configureIfNeeded()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            Self.restoreCollapsedWindows()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            Self.restoreCollapsedWindows()
        }
    }

    private static func restoreCollapsedWindows() {
        for window in NSApp.windows where window.frame.height < 200 || window.frame.width < 400 {
            var frame = window.frame
            frame.size = NSSize(width: MacWindowMetrics.defaultWidth, height: MacWindowMetrics.defaultHeight)
            if let screen = window.screen ?? NSScreen.main {
                let visible = screen.visibleFrame
                frame.origin.x = visible.midX - frame.size.width / 2
                frame.origin.y = visible.midY - frame.size.height / 2
            }
            window.setFrame(frame, display: true)
            window.makeKeyAndOrderFront(nil)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    var body: some Scene {
        WindowGroup {
            MacRootView()
                .environmentObject(appState)
                .frame(
                    minWidth: MacWindowMetrics.minWidth,
                    minHeight: MacWindowMetrics.minHeight
                )
                .preferredColorScheme(appColorScheme)
                .tint(MacPalette.accent)
                .background(MacWindowChromeHider())
                .likemindedTypography()
                .onAppear {
                    LikemindedTypeRuntime.applyLaunchOverride()
                    applyLaunchAppearanceOverride()
                    applyAppearancePreference()
                }
                .onChange(of: appearancePreference) { _, _ in
                    applyAppearancePreference()
                }
                .onChange(of: scenePhase) { _, phase in
                    guard phase == .active else { return }
                    Task { await appState.validateStoredAppleCredentialIfNeeded() }
                }
                .onReceive(NotificationCenter.default.publisher(for: ASAuthorizationAppleIDProvider.credentialRevokedNotification)) { _ in
                    appState.handleAppleCredentialRevoked()
                }
                .onOpenURL { url in
                    #if canImport(GoogleSignIn)
                    _ = GIDSignIn.sharedInstance.handle(url)
                    #endif
                    if let callback = WalletSignInSupport.parseCallbackURL(url) {
                        Task {
                            let response = AppleAuthResponse(
                                user: APIUser(id: callback.userId, email: nil, fullName: callback.fullName),
                                sessionToken: callback.sessionToken,
                                expiresIn: 60 * 60 * 24 * 30
                            )
                            await appState.completeWalletSignIn(response)
                        }
                    }
                }
        }
        .defaultSize(
            width: MacWindowMetrics.defaultWidth,
            height: MacWindowMetrics.defaultHeight
        )
        .commands {
            CommandMenu("Prototype") {
                Button("Meet") {
                    NotificationCenter.default.post(name: .macPrototypeSelectMeet, object: nil)
                }
                .keyboardShortcut("1", modifiers: .command)

                Button("Circles") {
                    NotificationCenter.default.post(name: .macPrototypeSelectCircles, object: nil)
                }
                .keyboardShortcut("2", modifiers: .command)

                Button("Communities") {
                    NotificationCenter.default.post(name: .macPrototypeSelectCommunities, object: nil)
                }
                .keyboardShortcut("3", modifiers: .command)

                Button("Soulmate") {
                    NotificationCenter.default.post(name: .macPrototypeSelectSoulmate, object: nil)
                }
                .keyboardShortcut("4", modifiers: .command)

                Button("Profile") {
                    NotificationCenter.default.post(name: .macPrototypeSelectProfile, object: nil)
                }
                .keyboardShortcut("5", modifiers: .command)

                Button("Settings") {
                    NotificationCenter.default.post(name: .macPrototypeSelectSettings, object: nil)
                }
                .keyboardShortcut("6", modifiers: .command)

                Button("Search") {
                    NotificationCenter.default.post(name: .macPrototypeFocusSearch, object: nil)
                }
                .keyboardShortcut("k", modifiers: .command)
            }
        }
    }

    private var appColorScheme: ColorScheme? {
        switch appearancePreference {
        case "light": .light
        case "dark": .dark
        default: nil
        }
    }

    private func applyLaunchAppearanceOverride() {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "--likeminded-appearance"),
              arguments.indices.contains(index + 1) else { return }
        let value = arguments[index + 1]
        guard ["light", "dark", "system"].contains(value) else { return }
        appearancePreference = value
    }

    private func applyAppearancePreference() {
        switch appearancePreference {
        case "light": NSApp.appearance = NSAppearance(named: .aqua)
        case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
        default: NSApp.appearance = nil
        }
    }
}
