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
                .onChange(of: scenePhase) { _, phase in
                    if phase == .background { session.backgroundChanged(true); store.save() }
                    if phase == .active { session.backgroundChanged(false) }
                }
                .onAppear { _ = NotificationService.shared }
        }
    }
}

@MainActor
struct RootView: View {
    @EnvironmentObject private var store: AppStore
    @EnvironmentObject private var session: SessionController
    /// Sits above the tabs, so it goes in each tab. Around all of them, it would cover their buttons.
    @ViewBuilder private var sessionBar: some View {
        if session.active && !session.isPresented {
            Button { session.isPresented = true } label: {
                HStack { Image(systemName: "play.circle.fill"); Text(session.phase?.title ?? "Preparing your session"); Spacer(); Text(clockText(session.remaining)).monospacedDigit() }
                    .font(.subheadline.weight(.semibold)).padding().foregroundStyle(.white).background(Petal.roseFill)
            }
        } else if session.result != nil && !session.isPresented {
            Button { session.isPresented = true } label: {
                HStack { Image(systemName: "checkmark.circle.fill"); Text("Session finished"); Spacer(); Text("See summary") }
                    .font(.subheadline.weight(.semibold)).padding().foregroundStyle(.white).background(Petal.roseFill)
            }
        }
    }
    var body: some View {
        TabView {
            NavigationStack { HomeView() }.safeAreaInset(edge: .bottom) { sessionBar }.tabItem { Label("Routines", systemImage: "square.grid.2x2") }
            NavigationStack { LibraryView() }.safeAreaInset(edge: .bottom) { sessionBar }.tabItem { Label("Discover", systemImage: "sparkles") }
            NavigationStack { ProgressViewScreen() }.safeAreaInset(edge: .bottom) { sessionBar }.tabItem { Label("Progress", systemImage: "chart.bar.xaxis") }
            NavigationStack { SettingsView() }.safeAreaInset(edge: .bottom) { sessionBar }.tabItem { Label("Settings", systemImage: "slider.horizontal.3") }
        }
        // A new day changes the streak and this week’s count, even when nothing is edited.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in store.objectWillChange.send() }
        .fullScreenCover(isPresented: $session.isPresented) { PlayerView().environmentObject(store).environmentObject(session) }
        .alert("Cygne Élégant", isPresented: Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.errorMessage = nil } })) {
            Button("OK") { store.errorMessage = nil }
        } message: { Text(store.errorMessage ?? "") }
    }
}
