import SwiftUI

@main
@MainActor
struct PetalStretchApp: App {
    @StateObject private var store = AppStore()
    @StateObject private var session = SessionController()
    @Environment(\.scenePhase) private var scenePhase
    // Light until you choose, as in earlier versions.
    @AppStorage(Appearance.setting) private var appearance = Appearance.light

    var body: some Scene {
        WindowGroup {
            Dressed(appearance: appearance) { RootView() }
                .environmentObject(store).environmentObject(session)
                .modifier(AutoBackups(worthKeeping: store.worthBackingUp && !session.active))
                .onChange(of: scenePhase) { _, phase in
                    if phase == .background { session.backgroundChanged(true); store.save() }
                    if phase == .active {
                        session.backgroundChanged(false)
                        // Puts back the weekly reminder that a finished day replaced.
                        Task { await NotificationService.shared.restoreReminders(store.data.reminders) }
                    }
                }
                .onAppear { _ = NotificationService.shared }
                .task { await NotificationService.shared.restoreReminders(store.data.reminders) }
                // The plan and routine names can change on any page.
                .onChange(of: store.data.reminders) { _, reminders in Task { await NotificationService.shared.updateReminders(reminders) } }
        }
    }
}

@MainActor
struct RootView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var session: SessionController
    /// Each tab has its own bar below its pages. Around all the tabs, it would cover their buttons.
    private func page(@ViewBuilder content: () -> some View) -> some View {
        VStack(spacing: 0) {
            NavigationStack { content() }
            sessionBar
        }.background(Petal.background)
    }
    @ViewBuilder private var sessionBar: some View {
        if session.active && !session.isPresented {
            Button { session.isPresented = true } label: {
                HStack { Image(systemName: "play.circle.fill"); Text(session.phase?.spokenTitle ?? "Preparing your session"); Spacer(); Text(clockText(session.remaining)).monospacedDigit() }
                    .font(.subheadline.weight(.semibold)).padding().foregroundStyle(.white).background(Petal.roseFill, ignoresSafeAreaEdges: [])
            }
            .accessibilityLabel("Open session, \(session.phase?.spokenTitle ?? "Preparing")")
            .accessibilityValue("\(session.remaining) seconds remaining, \(session.clock?.isRunning == true ? "running" : "paused")")
        } else if session.result != nil && !session.isPresented {
            Button { session.isPresented = true } label: {
                HStack { Image(systemName: "checkmark.circle.fill"); Text("Session finished"); Spacer(); Text("See summary") }
                    .font(.subheadline.weight(.semibold)).padding().foregroundStyle(.white).background(Petal.roseFill, ignoresSafeAreaEdges: [])
            }
        }
    }
    var body: some View {
        TabView {
            page { HomeView() }.tabItem { Label("Routines", systemImage: "square.grid.2x2") }
            page { LibraryView() }.tabItem { Label("Discover", systemImage: "sparkles") }
            page { ProgressViewScreen() }.tabItem { Label("Progress", systemImage: "chart.bar.xaxis") }
            page { SettingsView() }.tabItem { Label("Settings", systemImage: "slider.horizontal.3") }
        }
        // A new day changes the streak and this week’s count, even when nothing is edited.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in store.objectWillChange.send() }
        .fullScreenCover(isPresented: $session.isPresented) { PlayerView().environmentObject(store).environmentObject(session) }
        .alert("Cygne Élégant", isPresented: Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.errorMessage = nil } })) {
            Button("OK") { store.errorMessage = nil }
        } message: { Text(store.errorMessage ?? "") }
    }
}
