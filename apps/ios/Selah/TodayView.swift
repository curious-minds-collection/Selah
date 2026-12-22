import SwiftUI
import SelahCore

struct TodayView: View {
    @Environment(AppModel.self) private var model
    let openArchive: () -> Void
    @State private var dragY: CGFloat = 0
    @State private var sharing: SharePayload?
    @State private var pageHeight: CGFloat = 800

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
            .offset(y: dragY)
            .opacity(1 - min(abs(dragY) / pageHeight, 1) * 0.6)
        }
        .background(GeometryReader { g in Color.clear.onAppear { pageHeight = g.size.height }.onChange(of: g.size.height) { _, h in pageHeight = h } })
        .clipped()
        .simultaneousGesture(DragGesture(minimumDistance: 12)
            .onChanged { v in
                guard abs(v.translation.height) > abs(v.translation.width) else { return }
                let delta = v.translation.height < 0 ? 1 : -1
                let allowed = (1...AppModel.freeMonthlyVerses).contains(model.position + delta)
                dragY = allowed ? v.translation.height : v.translation.height * 0.2
            }
            .onEnded { v in
                let delta = v.translation.height < 0 ? 1 : -1
                let travelled = abs(v.predictedEndTranslation.height) > pageHeight * 0.35 || abs(v.translation.height) > pageHeight * 0.2
                guard travelled, abs(v.translation.height) > abs(v.translation.width), (delta > 0 ? model.canGoForward : model.canGoBack) else {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { dragY = 0 }
                    return
                }
                page(delta)
            })
        .sheet(item: $sharing) { ShareSheet(items: $0.items).presentationDetents([.medium, .large]) }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) { progress(p); actionBar(p, verse) }.background(p.background)
        }
    }

    /// Slide the current verse off, then bring the next one in from the opposite edge, like a short-video feed.
    private func page(_ delta: Int) {
        let exit: CGFloat = delta > 0 ? -pageHeight : pageHeight
        withAnimation(.easeIn(duration: 0.18)) { dragY = exit }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            var t = Transaction(); t.disablesAnimations = true
            withTransaction(t) { model.step(delta); dragY = -exit }
            withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) { dragY = 0 }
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
            HStack(spacing: 14) {
                swipeHint("chevron.up", enabled: model.canGoBack, -1)
                Text("\(model.position) of \(total) free verses this month")
                    .selahFont(13).tracking(1).foregroundStyle(p.secondary)
                swipeHint("chevron.down", enabled: model.canGoForward, 1)
            }
        }
        .padding(.horizontal, 28).padding(.top, 10).padding(.bottom, 6)
        .accessibilityElement(children: .contain)
    }

    private func swipeHint(_ icon: String, enabled: Bool, _ delta: Int) -> some View {
        Button { page(delta) } label: {
            Image(systemName: icon).selahFont(13, weight: .medium).frame(width: 28, height: 28)
        }
        .disabled(!enabled)
        .opacity(enabled ? 0.8 : 0.25)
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
                AvatarView(account: model.account, size: 28, palette: p)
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

    private func share(_ verse: Verse, _ p: Palette) {
        let caption = ShareInfo.caption(text: model.verseText, reference: verse.reference)
        let card = ShareCard.render(text: model.verseText, reference: verse.reference, palette: p, artwork: model.artwork)
        sharing = SharePayload(items: [card as Any, caption].compactMap { $0 })
    }

    private func actionBar(_ p: Palette, _ verse: Verse) -> some View {
        HStack {
            Button { model.toggleFavorite() } label: {
                Image(systemName: model.isFavorite ? "heart.fill" : "heart")
            }.accessibilityLabel(model.isFavorite ? "Remove from saved" : "Save verse")
            Spacer()
            Button(action: openArchive) { Image(systemName: "calendar") }.accessibilityLabel("History")
            Spacer()
            Button { share(verse, p) } label: { Image(systemName: "square.and.arrow.up") }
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
