import SwiftUI
import SelahCore

/// Past days, computed deterministically from the same picker, so it works fully offline.
/// Supporter gating is replaced by a real entitlement check in the billing step.
struct ArchiveView: View {
    @Environment(AppModel.self) private var model
    private let days = 30

    var body: some View {
        let p = model.palette
        VStack(spacing: 0) {
        VStack(spacing: 4) {
            Text("Archive").font(.system(size: 30, design: .serif)).foregroundStyle(p.text)
            Text("Verses from days gone by").font(.system(size: 17)).foregroundStyle(p.secondary)
        }.padding(.vertical, 12)
        Divider()
        if model.isSupporter {
            ScrollView {
                LazyVStack(spacing: 14) {
                    ForEach(1...days, id: \.self) { n in
                        if let entry = model.verse(onDaysAgo: n) { row(entry.key, entry.verse, p) }
                    }
                }.padding(18)
            }
            .background(p.background)
        } else {
            VStack(spacing: 10) {
                Image(systemName: "lock").font(.system(size: 28))
                Text("The archive is a Supporter feature").font(.system(size: 17, design: .serif))
                Text("Today’s verse is always free, offline, and ad-free.").font(.system(size: 14))
                Button("Become a Supporter") { model.showPaywall = true }.padding(.top, 8).foregroundStyle(p.accent)
            }
            .foregroundStyle(p.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(p.background)
        }
        }
        .background(p.background.ignoresSafeArea())
    }

    private func row(_ key: String, _ v: Verse, _ p: Palette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(SavedView.chip(key)).font(.system(size: 13, weight: .semibold)).foregroundStyle(p.accent)
            Text("“\(v.text(for: model.translation))”").font(.system(size: 20, design: .serif)).foregroundStyle(p.text)
            Text(v.reference).font(.system(size: 14)).foregroundStyle(p.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(p.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}
