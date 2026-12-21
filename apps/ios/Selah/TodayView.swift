import SwiftUI
import SelahCore

struct TodayView: View {
    @Environment(AppModel.self) private var model
    let openArchive: () -> Void

    var body: some View {
        let p = model.palette
        let verse = model.verse
        ZStack {
            p.background.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 22) {
                    header(p)
                    if let img = model.artwork {
                        Image(uiImage: img)
                            .resizable().scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                            .opacity(model.theme == .charcoalDark ? 0.8 : 1)
                            .accessibilityHidden(true)
                    }
                    Text(model.verseText)
                        .selahFont(model.tokens.typography.scale["verse"]?.size ?? 28, design: .serif)
                        .lineSpacing(6)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(p.text)
                    Text(verse.reference.uppercased())
                        .selahFont(15, weight: .regular).tracking(1.8)
                        .foregroundStyle(p.secondary)
                    Rectangle().fill(p.accent.opacity(0.4)).frame(width: 64, height: 1)
                    if model.viewOffset == 0, let note = model.extras?.explainer {
                        Text(note)
                            .selahFont(17).lineSpacing(4)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(p.secondary)
                    }
                }
                .padding(.horizontal, 28).padding(.top, 12).padding(.bottom, 24)
            }
        }
        .simultaneousGesture(DragGesture(minimumDistance: 40).onEnded { v in
            guard abs(v.translation.height) > 80, abs(v.translation.height) > abs(v.translation.width) * 1.5 else { return }
            withAnimation(.easeInOut(duration: 0.2)) { model.step(v.translation.height < 0 ? 1 : -1) }
        })
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) { progress(p); actionBar(p, verse) }.background(p.background)
        }
    }

    private func progress(_ p: Palette) -> some View {
        let total = AppModel.freeMonthlyVerses
        return VStack(spacing: 8) {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(p.accent.opacity(0.35))
                    Capsule().fill(p.secondary.opacity(0.75))
                        .frame(width: g.size.width * CGFloat(model.position) / CGFloat(total))
                }
            }
            .frame(height: 10)
            .animation(.easeInOut(duration: 0.2), value: model.position)
            Text("\(model.position) of \(total) free verses this month")
                .selahFont(13).tracking(1).foregroundStyle(p.secondary)
            HStack {
                navButton("Yesterday", "chevron.up", enabled: model.canGoBack, -1)
                Spacer()
                navButton("Tomorrow", "chevron.down", enabled: model.canGoForward, 1)
            }
        }
        .padding(.horizontal, 28).padding(.top, 10).padding(.bottom, 6)
        .accessibilityElement(children: .contain)
    }

    private func navButton(_ title: String, _ icon: String, enabled: Bool, _ delta: Int) -> some View {
        Button { withAnimation(.easeInOut(duration: 0.2)) { model.step(delta) } } label: {
            VStack(spacing: 2) {
                Image(systemName: icon).selahFont(14)
                Text(title).selahFont(12)
            }
        }
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.3)
        .accessibilityLabel(delta < 0 ? "Previous verse" : "Next verse")
    }

    private func header(_ p: Palette) -> some View {
        VStack(spacing: 6) {
            Text("SELAH").selahFont(26, design: .serif).tracking(5).foregroundStyle(p.text)
            Text(dateLine).selahFont(13).tracking(1.5).foregroundStyle(p.secondary)
        }
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .topTrailing) {
            Button { model.showAccount = true } label: {
                Image(systemName: model.account.isSignedIn ? "person.crop.circle.fill" : "person.crop.circle")
                    .selahFont(24, weight: .light).foregroundStyle(p.text)
            }
            .accessibilityLabel(model.account.isSignedIn ? "Account" : "Sign in (optional)")
        }
    }

    private var dateLine: String {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let f = DateFormatter()
        f.dateFormat = "EEEE, MMMM d"
        return "TODAY • " + (cal.date(from: model.today).map { f.string(from: $0) } ?? "").uppercased()
    }

    private func actionBar(_ p: Palette, _ verse: Verse) -> some View {
        HStack {
            Button { model.toggleFavorite() } label: {
                Image(systemName: model.isFavorite ? "heart.fill" : "heart")
            }.accessibilityLabel(model.isFavorite ? "Remove from saved" : "Save verse")
            Spacer()
            Button(action: openArchive) { Image(systemName: "calendar") }.accessibilityLabel("History")
            Spacer()
            ShareLink(item: "“\(model.verseText)” — \(verse.reference)") { Image(systemName: "square.and.arrow.up") }
                .accessibilityLabel("Share verse")
            Spacer()
            Menu {
                ForEach(ThemeID.allCases, id: \.self) { id in
                    Button { model.select(id) } label: {
                        Label(id.title, systemImage: model.theme == id ? "checkmark" : (model.tokens.colors(id).free || model.isSupporter ? "" : "lock"))
                    }
                }
            } label: { Image(systemName: "circle.lefthalf.filled") }.accessibilityLabel("Theme")
        }
        .selahFont(22)
        .foregroundStyle(p.secondary)
        .padding(.horizontal, 36).padding(.vertical, 14)
        .background(p.background)
        .overlay(alignment: .top) { Rectangle().fill(p.secondary.opacity(0.2)).frame(height: 0.5) }
    }
}
