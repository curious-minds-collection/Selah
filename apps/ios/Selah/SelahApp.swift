import SwiftUI
import SelahCore

@main
struct SelahApp: App {
    @State private var model = AppModel()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .onChange(of: phase) { _, new in if new == .active { model.refreshDay() } }
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var tab = 0

    var body: some View {
        let p = model.palette
        @Bindable var model = model
        TabView(selection: $tab) {
            TodayView(openArchive: { tab = 2 })
                .tabItem { Label("Today", systemImage: "sun.max") }.tag(0)
            SavedView()
                .tabItem { Label("Saved", systemImage: "heart") }.tag(1)
            ArchiveView()
                .tabItem { Label("Archive", systemImage: "calendar") }.tag(2)
        }
        .tint(p.text)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .toolbarBackground(p.background, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .preferredColorScheme(model.theme == .charcoalDark ? .dark : .light)
        .sheet(isPresented: $model.showPaywall) { PaywallView() }
        .sheet(isPresented: $model.showAccount) { AccountView() }
        .task { model.syncNotifications(); await model.entitlements.start() }
        .task { await model.account.validate() }
        .task(id: "\(model.dayKey)/\(model.verse.id)") { await model.loadExtras() }
    }
}
