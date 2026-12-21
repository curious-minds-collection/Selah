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
                        .font(.system(size: model.tokens.typography.scale["verse"]?.size ?? 28, design: .serif))
                        .lineSpacing(6)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(p.text)
                    Text(verse.reference.uppercased())
                        .font(.system(size: 15, weight: .regular)).tracking(1.8)
                        .foregroundStyle(p.secondary)
                    Rectangle().fill(p.accent.opacity(0.4)).frame(width: 64, height: 1)
                    if let note = model.extras?.explainer {
                        Text(note)
                            .font(.system(size: 17)).lineSpacing(4)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(p.secondary)
                    }
                }
                .padding(.horizontal, 28).padding(.top, 12).padding(.bottom, 24)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { actionBar(p, verse) }
    }

    private func header(_ p: Palette) -> some View {
        VStack(spacing: 6) {
            Text("SELAH").font(.system(size: 26, design: .serif)).tracking(5).foregroundStyle(p.text)
            Text(dateLine).font(.system(size: 13)).tracking(1.5).foregroundStyle(p.secondary)
        }
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .topTrailing) {
            Button { model.showAccount = true } label: {
                Image(systemName: model.account.isSignedIn ? "person.crop.circle.fill" : "person.crop.circle")
                    .font(.system(size: 24, weight: .light)).foregroundStyle(p.text)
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
        .font(.system(size: 22))
        .foregroundStyle(p.secondary)
        .padding(.horizontal, 36).padding(.vertical, 14)
        .background(p.background)
        .overlay(alignment: .top) { Rectangle().fill(p.secondary.opacity(0.2)).frame(height: 0.5) }
    }
}
