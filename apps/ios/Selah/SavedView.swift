import SwiftUI
import SelahCore

struct SavedView: View {
    @Environment(AppModel.self) private var model
    @State private var showSettings = false

    var body: some View {
        let p = model.palette
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button { showSettings = true } label: { Image(systemName: "slider.horizontal.3") }
                    .accessibilityLabel("Reading settings")
            }
            .font(.system(size: 20)).foregroundStyle(p.secondary).padding(.horizontal, 24)
            VStack(spacing: 4) {
                Text("Saved Verses").font(.system(size: 30, design: .serif)).foregroundStyle(p.text)
                Text("Your peaceful collection").font(.system(size: 17)).foregroundStyle(p.secondary)
            }.padding(.bottom, 12)
            Divider()
            ScrollView {
                LazyVStack(spacing: 14) {
                    if model.favoriteIDs.isEmpty {
                        Text("Tap the heart on any verse to keep it here.")
                            .foregroundStyle(p.secondary).padding(.top, 48)
                    }
                    ForEach(model.favoriteIDs, id: \.self) { id in
                        if let v = model.library.verse(id: id) { card(v, p) }
                    }
                }.padding(18)
            }
            themeSection(p)
        }
        .background(p.background.ignoresSafeArea())
        .sheet(isPresented: $showSettings) { SettingsSheet() }
    }

    private func card(_ v: Verse, _ p: Palette) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                if let day = model.history.days.first(where: { model.history.verseID(on: $0) == v.id }) {
                    Text(Self.chip(day)).font(.system(size: 13, weight: .semibold)).foregroundStyle(p.accent)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(p.accent.opacity(0.15), in: RoundedRectangle(cornerRadius: 6))
                }
                Spacer()
                Button { model.toggleFavorite(v.id) } label: { Image(systemName: "heart.fill").foregroundStyle(p.accent) }
                    .accessibilityLabel("Remove from saved")
            }
            Text("“\(v.text(for: model.translation))”").font(.system(size: 21, design: .serif)).foregroundStyle(p.text)
            Divider()
            Text("\(v.reference)  •  \(model.translationName)").font(.system(size: 14)).foregroundStyle(p.secondary)
        }
        .padding(18)
        .background(p.card, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 10, y: 4)
    }

    private func themeSection(_ p: Palette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("THEMES").font(.system(size: 13)).tracking(1.5).foregroundStyle(p.secondary)
            HStack(spacing: 0) {
                ForEach(ThemeID.allCases, id: \.self) { id in
                    let c = model.tokens.colors(id)
                    let locked = !c.free && !model.isSupporter
                    Button { model.select(id) } label: {
                        VStack(spacing: 8) {
                            Circle().fill(Color(hex: c.background))
                                .overlay(Circle().strokeBorder(Color(hex: c.accent).opacity(0.5), lineWidth: model.theme == id ? 3 : 1))
                                .overlay {
                                    if model.theme == id { Image(systemName: "checkmark").foregroundStyle(Color(hex: c.secondaryText)) }
                                    else if locked { Image(systemName: "lock.fill").font(.system(size: 14)).foregroundStyle(Color(hex: c.secondaryText)) }
                                }
                                .frame(width: 52, height: 52)
                            Text(id.title).font(.system(size: 15)).foregroundStyle(p.text)
                        }.frame(maxWidth: .infinity)
                    }
                    .accessibilityLabel(id.title + (locked ? ", Supporter only" : ""))
                }
            }
            Text("Supporter features • Offline & private")
                .font(.system(size: 14)).foregroundStyle(p.secondary).frame(maxWidth: .infinity)
        }
        .padding(18)
        .background(p.background)
        .overlay(alignment: .top) { Rectangle().fill(p.secondary.opacity(0.2)).frame(height: 0.5) }
    }

    static func chip(_ key: String) -> String {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return key }
        let months = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
        return "\(months[(parts[1] - 1) % 12]) \(parts[2])"
    }
}

struct SettingsSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Form {
                Section {
                    Picker("Style", selection: Binding(
                        get: { if case .curated = model.mode { return 0 } else { return 1 } },
                        set: { model.mode = $0 == 0 ? .curated : .inOrder(startDay: model.dayKey) }
                    )) {
                        Text("Curated (varied daily verse)").tag(0)
                        Text("Sequential (read in Bible order, starting today)").tag(1)
                    }.pickerStyle(.inline).labelsHidden()
                } header: {
                    Text("Daily verse")
                } footer: {
                    Text("Sequential reading moves one verse forward each day through the Bible, in order. Curated picks a varied verse each day.")
                }
                Section("Translation") {
                    Picker("Translation", selection: $model.translation) {
                        Text("World English Bible").tag("web")
                        Text("King James Version").tag("kjv")
                    }.pickerStyle(.inline).labelsHidden()
                }
                Section("Morning reminder") {
                    Toggle("Daily verse notification", isOn: Binding(
                        get: { model.notificationsEnabled },
                        set: { on in Task { await model.setNotifications(on) } }))
                    if model.notificationsEnabled {
                        DatePicker("Time", selection: Binding(
                            get: { Calendar.current.date(bySettingHour: model.notifyMinutes / 60, minute: model.notifyMinutes % 60, second: 0, of: Date()) ?? Date() },
                            set: { let c = Calendar.current.dateComponents([.hour, .minute], from: $0); model.notifyMinutes = (c.hour ?? 8) * 60 + (c.minute ?? 0) }),
                            displayedComponents: .hourAndMinute)
                    }
                }
            }
            .navigationTitle("Reading")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
