import AppKit
import SwiftUI

struct MacRootView: View {
    @EnvironmentObject private var appState: MacAppState
    @State private var selectedScreen: MacPrototypeScreen = Self.bootstrappedScreen()

    private static func bootstrappedScreen() -> MacPrototypeScreen {
        #if DEBUG
        if let deepLink = resolvedMacScreenDeepLink() {
            return deepLink
        }
        #endif
        return .initial
    }
    @State private var returnScreen: MacPrototypeScreen?

    private var macScreenDeepLink: MacPrototypeScreen? {
        Self.resolvedMacScreenDeepLink()
    }

    private var displayedScreen: MacPrototypeScreen {
        return selectedScreen
    }

    private var backDestination: MacPrototypeScreen? {
        returnScreen ?? displayedScreen.fallbackParent
    }

    private var shouldShowSoulmateTab: Bool {
        appState.soulmateEnabled || displayedScreen.tab == .soulmate
    }

    private static func resolvedMacScreenDeepLink() -> MacPrototypeScreen? {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("--mac-screen"),
           let index = args.firstIndex(of: "--mac-screen"),
           args.indices.contains(index + 1),
           let screen = MacPrototypeScreen(rawValue: args[index + 1]),
           screen != .welcome {
            return screen
        }
        #endif
        return nil
    }

    private func navigateToScreen(_ destination: MacPrototypeScreen) {
        guard destination != selectedScreen else { return }
        returnScreen = selectedScreen
        selectedScreen = destination
    }

    @ViewBuilder
    private var screenContent: some View {
        MacScreenView(screen: displayedScreen, appState: appState, navigate: navigateToScreen)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var isCirclesPlacementScreen: Bool {
        displayedScreen == .circlesRoom
    }

    private var usesPinnedChrome: Bool {
        switch displayedScreen {
        case .chat, .messages, .meetVideoCall, .createEvent, .createCommunity, .profileOnboarding,
             .notifications, .meetRecap:
            return true
        default:
            return false
        }
    }

    private var showsSidebar: Bool {
        appState.isSignedIn && displayedScreen != .welcome
    }

    var body: some View {
        HStack(spacing: 0) {
            if showsSidebar {
                MacLeftSidebar(
                    selectedScreen: displayedScreen,
                    soulmateEnabled: shouldShowSoulmateTab,
                    unreadNotifications: appState.notifications.contains { !appState.readNotificationIds.contains($0.id) }
                ) { destination in
                    returnScreen = nil
                    selectedScreen = destination
                }
            }

            ZStack {
                (displayedScreen == .meetVideoCall ? LMColor.callCanvas : MacPalette.background)
                    .ignoresSafeArea()
                // Operational screens stay opaque warm paper so no horizon plate can show through.
                if displayedScreen != .welcome && displayedScreen != .meetRecap {
                    MacPalette.background
                        .ignoresSafeArea()
                        .allowsHitTesting(false)
                }

                Group {
                    if displayedScreen == .welcome || isCirclesPlacementScreen || usesPinnedChrome {
                        screenContent
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                            .padding(displayedScreen == .welcome || displayedScreen == .meetVideoCall ? 0 : 24)
                    } else {
                        VStack(spacing: 0) {
                            GeometryReader { proxy in
                                MacScrollCanvas {
                                    VStack(spacing: 18) {
                                        screenContent
                                    }
                                    .frame(maxWidth: .infinity, minHeight: max(0, proxy.size.height - 48), alignment: .top)
                                    .padding(.horizontal, 28)
                                    .padding(.top, 18)
                                    .padding(.bottom, 36)
                                }
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .macDetailCrossfade(id: displayedScreen)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if displayedScreen == .meetRecap {
                        Color.clear
                            .frame(height: LMHorizonMetrics.height(viewport: MacWindowMetrics.defaultHeight))
                            .accessibilityHidden(true)
                    }
                }
                .overlay(alignment: .bottom) {
                    if displayedScreen == .meetRecap {
                        LMHorizonBottomOverlay()
                    }
                }
                .overlay(alignment: .topLeading) {
                    if appState.isSignedIn,
                       displayedScreen != .welcome,
                       !showsSidebar,
                       backDestination != nil {
                        MacBackButton {
                            navigateBack()
                        }
                        .padding(.top, 18)
                        .padding(.leading, 20)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(MacPalette.background.ignoresSafeArea())
        .containerBackground(MacPalette.background, for: .window)
        .toolbarBackground(.hidden, for: .windowToolbar)
        .foregroundStyle(MacPalette.ink)
        .macSuppressFocusRing()
        .frame(
            minWidth: MacWindowMetrics.minWidth,
            minHeight: MacWindowMetrics.minHeight
        )
        .task {
            if macScreenDeepLink == nil, ProcessInfo.processInfo.arguments.contains("--likeminded-validation-welcome") {
                selectedScreen = .welcome
            }
            await appState.signInForLocalValidationIfNeeded()
            await appState.validateStoredAppleCredentialIfNeeded()
            if macScreenDeepLink == nil, ProcessInfo.processInfo.arguments.contains("--likeminded-validation-welcome") {
                selectedScreen = .welcome
            }
            if appState.isSignedIn {
                await appState.loadCurrentProfile()
                await appState.fetchMeetings()
                await appState.fetchCircles()
                await appState.fetchCommunities()
                await appState.fetchSoulmateStatus()
                await appState.fetchNotifications()
                routeEmptyProfileIfNeeded()
            }
        }
        .onAppear {
            DispatchQueue.main.async {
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
        }
        .onReceive(NotificationCenter.default.publisher(for: .macPrototypeSelectMeet)) { _ in
            selectedScreen = .meetOverview
        }
        .onReceive(NotificationCenter.default.publisher(for: .macPrototypeSelectCircles)) { _ in
            selectedScreen = .circlesRoom
        }
        .onReceive(NotificationCenter.default.publisher(for: .macPrototypeSelectCommunities)) { _ in
            selectedScreen = .communitiesBrowse
        }
        .onReceive(NotificationCenter.default.publisher(for: .macPrototypeSelectProfile)) { _ in
            selectedScreen = .myProfile
        }
        .onReceive(NotificationCenter.default.publisher(for: .macPrototypeSelectSoulmate)) { _ in
            selectedScreen = .soulmateDiscover
        }
        .onReceive(NotificationCenter.default.publisher(for: .macPrototypeSelectSettings)) { _ in
            selectedScreen = .settingsSoulmate
        }
        .onReceive(NotificationCenter.default.publisher(for: .macPrototypeFocusSearch)) { _ in
            selectedScreen = .messages
        }
        .onAppear {
            NSApplication.shared.setActivationPolicy(.regular)
            NSApplication.shared.activate(ignoringOtherApps: true)
            for window in NSApplication.shared.windows {
                window.makeKeyAndOrderFront(nil)
            }
        }
        .onChange(of: appState.isSignedIn) { _, isSignedIn in
            if !isSignedIn {
                selectedScreen = .welcome
                returnScreen = nil
                return
            }
            if selectedScreen == .welcome {
                selectedScreen = .meetOverview
            }
            routeEmptyProfileIfNeeded()
        }
        .onChange(of: displayedScreen.tab) { _, tab in
            switch tab {
            case .circles, .communities, .profile, .soulmate:
                LikemindedAnalytics.shared.track("Tab Viewed", ["tab": tab.rawValue.lowercased()])
            case .meet:
                break
            }
        }
    }

    private var activeTab: MacTab {
        // Contextual screens inherit their owning destination for stable dock selection.
        displayedScreen.tab
    }

    private var titleActionIcon: String {
        switch selectedScreen {
        case .settingsSoulmate, .messages, .notifications:
            return "xmark"
        case .myProfile:
            return "gearshape"
        case .meetOverview, .meetRecap:
            return "bell"
        default:
            return "bubble.left.and.bubble.right"
        }
    }

    private var titleActionAccessibilityLabel: String {
        switch selectedScreen {
        case .settingsSoulmate, .messages, .notifications:
            return "Close"
        case .myProfile:
            return "Settings"
        case .meetOverview, .meetRecap:
            return "Notifications"
        default:
            return "Messages"
        }
    }

    private var titleActionAvailable: Bool {
        // Meet bell must appear even while dev-auth is still resolving — concept
        // header already shows "When you meet." before isSignedIn flips true.
        if selectedScreen == .meetOverview || selectedScreen == .meetRecap {
            return true
        }
        guard appState.isSignedIn else { return false }
        switch selectedScreen {
        case .soulmateOverview, .soulmateDiscover:
            return false
        case .myProfile, .settingsSoulmate, .messages, .notifications:
            return true
        default:
            return !appState.soulmateMatches.isEmpty
        }
    }

    private func performTitleAction() {
        switch selectedScreen {
        case .settingsSoulmate, .messages, .notifications:
            navigateBack()
        case .myProfile:
            returnScreen = selectedScreen
            selectedScreen = .settingsSoulmate
        case .meetOverview, .meetRecap:
            returnScreen = selectedScreen
            selectedScreen = .notifications
        default:
            returnScreen = selectedScreen
            selectedScreen = .messages
        }
    }

    private func navigateBack() {
        guard let destination = backDestination else { return }
        selectedScreen = destination
        returnScreen = nil
    }

    private func routeEmptyProfileIfNeeded() {
        let emptyPreview = ProcessInfo.processInfo.arguments.contains("--likeminded-dev-profile-empty")
        if emptyPreview {
            selectedScreen = .profileOnboarding
            return
        }
        guard macScreenDeepLink == nil else { return }
        if appState.profile == nil && appState.loadError != nil {
            selectedScreen = .profileOnboarding
        }
    }

}

struct MacLeftSidebar: View {
    let selectedScreen: MacPrototypeScreen
    let soulmateEnabled: Bool
    let unreadNotifications: Bool
    let select: (MacPrototypeScreen) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Likeminded")
                .font(LMType.sectionTitle)
                .foregroundStyle(LMColor.inkPrimary)
                .padding(.horizontal, 20)
                .padding(.top, 28)
                .padding(.bottom, 12)

            sidebarButton("Meet", icon: "house", screen: .meetOverview, selected: selectedScreen.tab == .meet && selectedScreen != .messages && selectedScreen != .notifications)
            sidebarButton("Circles", icon: "person.2", screen: .circlesRoom, selected: selectedScreen.tab == .circles)
            sidebarButton("Communities", icon: "rectangle.3.group", screen: .communitiesBrowse, selected: selectedScreen.tab == .communities)
            if soulmateEnabled {
                sidebarButton("Soulmate", icon: "heart", screen: .soulmateDiscover, selected: selectedScreen == .soulmateDiscover || selectedScreen == .soulmateOverview || selectedScreen == .soulmateDetail)
            }
            sidebarButton("Messages", icon: "bubble.left.and.bubble.right", screen: .messages, selected: selectedScreen == .messages || selectedScreen == .chat)
            sidebarButton("Notifications", icon: "bell", screen: .notifications, selected: selectedScreen == .notifications, unread: unreadNotifications)

            Spacer(minLength: 12)

            sidebarButton("Profile", icon: "person", screen: .myProfile, selected: selectedScreen.tab == .profile && selectedScreen != .settingsSoulmate)
            sidebarButton("Settings", icon: "gearshape", screen: .settingsSoulmate, selected: selectedScreen == .settingsSoulmate)
                .padding(.bottom, 20)
        }
        .frame(width: 220)
        .frame(maxHeight: .infinity, alignment: .top)
        .lmSidebarGlass()
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(LMColor.hairline)
                .frame(width: 1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mac-left-sidebar")
        .accessibilityLabel("Main navigation")
    }

    private func sidebarButton(_ title: String, icon: String, screen: MacPrototypeScreen, selected: Bool, unread: Bool = false) -> some View {
        Button {
            select(screen)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(LMType.button)
                    .frame(width: 20)
                Text(title)
                    .font(LMType.label)
                Spacer(minLength: 0)
                if unread {
                    Circle()
                        .fill(LMColor.liveClay)
                        .frame(width: 8, height: 8)
                        .accessibilityHidden(true)
                }
            }
            .foregroundStyle(selected ? LMColor.accent : LMColor.inkSecondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(selected ? LMColor.accentTint : Color.clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 14)
        .accessibilityLabel(title)
        .accessibilityValue(selected ? "Selected" : "Not selected")
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}

#Preview {
    MacRootView()
        .environmentObject(MacAppState())
        .frame(width: MacWindowMetrics.defaultWidth, height: MacWindowMetrics.defaultHeight)
}
