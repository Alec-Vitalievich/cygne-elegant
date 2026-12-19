import SwiftUI

@main
@MainActor
struct PetalStretchApp: App {
    @StateObject private var store = AppStore()
    @StateObject private var session = SessionController()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store).environmentObject(session)
                .tint(Petal.rose).preferredColorScheme(.light)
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
    var body: some View {
        TabView {
            NavigationStack { HomeView() }.tabItem { Label("Routines", systemImage: "square.grid.2x2") }
            NavigationStack { LibraryView() }.tabItem { Label("Discover", systemImage: "sparkles") }
            NavigationStack { ProgressViewScreen() }.tabItem { Label("Progress", systemImage: "chart.bar.xaxis") }
            NavigationStack { SettingsView() }.tabItem { Label("Settings", systemImage: "slider.horizontal.3") }
        }
        .safeAreaInset(edge: .bottom) {
            if session.active && !session.isPresented {
                Button { session.isPresented = true } label: {
                    HStack { Image(systemName: "play.circle.fill"); Text(session.phase?.title ?? "Preparing your session"); Spacer(); Text(clockText(session.remaining)).monospacedDigit() }
                        .font(.subheadline.weight(.semibold)).padding().foregroundStyle(.white).background(Petal.rose)
                }
            }
        }
        .fullScreenCover(isPresented: $session.isPresented) { PlayerView().environmentObject(store).environmentObject(session) }
        .alert("Couldn’t save that change", isPresented: Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.errorMessage = nil } })) {
            Button("OK") { store.errorMessage = nil }
        } message: { Text(store.errorMessage ?? "") }
    }
}
