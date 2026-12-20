import SwiftUI

struct PaywallView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let p = model.palette
        let store = model.entitlements
        VStack(spacing: 18) {
            Text("Selah Supporter").font(.system(size: 28, design: .serif)).foregroundStyle(p.text)
            Text("Support an ad-free, account-free daily ritual.")
                .font(.system(size: 16)).foregroundStyle(p.secondary).multilineTextAlignment(.center)
            VStack(alignment: .leading, spacing: 10) {
                Label("Archive of past days", systemImage: "calendar")
                Label("Warm Sepia and Charcoal Dark themes", systemImage: "circle.lefthalf.filled")
                Label("Past reflections", systemImage: "text.book.closed")
            }
            .font(.system(size: 16)).foregroundStyle(p.text)
            Text("Today’s verse stays free, offline, and ad-free.")
                .font(.system(size: 14)).foregroundStyle(p.secondary)
            Button {
                Task { if await store.purchase() { dismiss() } }
            } label: {
                Text(store.product.map { "Unlock for \($0.displayPrice)" } ?? "Unavailable right now")
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(p.accent.opacity(store.product == nil ? 0.4 : 1), in: Capsule())
                    .foregroundStyle(.white)
            }
            .disabled(store.product == nil)
            Button("Restore Purchases") { Task { await store.restore(); if store.isSupporter { dismiss() } } }
                .font(.system(size: 15)).foregroundStyle(p.secondary)
            Button("Not now") { dismiss() }.font(.system(size: 15)).foregroundStyle(p.secondary)
        }
        .padding(28)
        .frame(maxHeight: .infinity)
        .background(p.background.ignoresSafeArea())
        .presentationDetents([.medium])
    }
}
