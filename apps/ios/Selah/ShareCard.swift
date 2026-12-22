import SwiftUI
import UIKit

enum ShareInfo {
    /// Store link appended to shares. Leave empty until the app is live so no dead link goes out.
    static let appLink = ""

    static func caption(text: String, reference: String) -> String {
        var s = "“\(text)” — \(reference)\n\nShared from Selah: One Daily Bible Verse"
        if !appLink.isEmpty { s += "\n\(appLink)" }
        return s
    }
}

/// 4:5 verse card in the user's current theme, rendered off-screen for sharing.
struct ShareCard: View {
    let text: String
    let reference: String
    let palette: Palette
    let artwork: UIImage?

    var body: some View {
        VStack(spacing: 44) {
            Spacer(minLength: 0)
            if let artwork {
                Image(uiImage: artwork).resizable().scaledToFill()
                    .frame(width: 840, height: 330).clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
            }
            Text(text)
                .font(.system(size: 62, design: .serif)).lineSpacing(12)
                .multilineTextAlignment(.center).minimumScaleFactor(0.4)
                .foregroundStyle(palette.text)
            Text(reference.uppercased())
                .font(.system(size: 34)).tracking(4).foregroundStyle(palette.secondary)
            Rectangle().fill(palette.accent.opacity(0.5)).frame(width: 110, height: 2)
            Spacer(minLength: 0)
            Text("SELAH").font(.system(size: 36, design: .serif)).tracking(10).foregroundStyle(palette.secondary)
        }
        .padding(.horizontal, 100).padding(.vertical, 90)
        .frame(width: 1080, height: 1350)
        .background(palette.background)
    }

    @MainActor static func render(text: String, reference: String, palette: Palette, artwork: UIImage?) -> UIImage? {
        let r = ImageRenderer(content: ShareCard(text: text, reference: reference, palette: palette, artwork: artwork))
        r.scale = 1
        return r.uiImage
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: items, applicationActivities: nil) }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

struct SharePayload: Identifiable {
    let id = UUID()
    let items: [Any]
}
