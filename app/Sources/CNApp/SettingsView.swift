import CNCore
import SwiftUI

struct SettingsView: View {
    @Bindable var model: AppModel
    @State var tab = 0
    var body: some View {
        TabView(selection: $tab) {
            CharactersTab(model: model).tabItem { Label("Karakterler", systemImage: "theatermasks") }.tag(0)
            RulesTab(model: model).tabItem { Label("Neyi okuyayım", systemImage: "line.3.horizontal.decrease.circle") }.tag(1)
            CloudTab(model: model).tabItem { Label("Zekâ ve gizlilik", systemImage: "lock.shield") }.tag(2)
        }
        .frame(width: 560, height: 560)
    }
}

struct CharactersTab: View {
    @Bindable var model: AppModel
    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                ForEach(CNCharacter.all) { c in
                    CharacterCard(character: c, selected: c.id == model.settings.characterId) { model.settings.characterId = c.id } listen: { model.preview(c) }
                }
                HStack {
                    Text("Konuşma hızı")
                    Slider(value: $model.settings.speed, in: 0.8...1.3)
                    Text(model.settings.speed, format: .number.precision(.fractionLength(2))).monospacedDigit().foregroundStyle(.secondary)
                }
                .padding(.top, 6)
            }
            .padding(20)
        }
    }
}

struct RulesTab: View {
    @Bindable var model: AppModel
    @State private var name = ""
    @State private var choice = "never"
    private let apps = ["net.whatsapp.whatsapp", "com.apple.mobilesms", "com.apple.mail", "com.apple.ical", "com.tinyspeck.slackmacgap", "com.microsoft.teams2"]

    var body: some View {
        Form {
            Section("Uygulamalar") {
                ForEach(apps, id: \.self) { id in
                    Toggle(AppCatalog.name(for: id), isOn: Binding(get: { model.settings.allowedApps.contains(id) },
                                                                    set: { if $0 { model.settings.allowedApps.insert(id) } else { model.settings.allowedApps.remove(id) } }))
                }
            }
            Section("Kalabalık") {
                Toggle("Grup mesajlarını oku", isOn: $model.settings.readGroups)
                Picker("Reklamlar", selection: $model.settings.ads) {
                    Text("Hiç okuma").tag(CNSettings.AdPolicy.skip)
                    Text("Tek cümleyle geçiştir").tag(CNSettings.AdPolicy.brief)
                }
            }
            Section {
                ForEach(people, id: \.self) { p in
                    HStack {
                        Text(p)
                        Spacer()
                        Text(describe(p)).foregroundStyle(.secondary)
                        Button { model.settings.rules[p] = nil; model.settings.personCharacters[p] = nil } label: { Image(systemName: "minus.circle") }
                            .buttonStyle(.plain).accessibilityLabel("\(p) kuralını sil")
                    }
                }
                HStack {
                    TextField("", text: $name, prompt: Text("Kişi veya grup adı")).labelsHidden().textFieldStyle(.roundedBorder)
                    Picker("", selection: $choice) {
                        Text("Hiç okuma").tag("never")
                        Text("Her zaman oku").tag("always")
                        Divider()
                        ForEach(CNCharacter.all) { Text("\($0.name) okusun").tag($0.id) }
                    }
                    .labelsHidden().fixedSize()
                    Button("Ekle", action: add).disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            } header: { Text("Kişiler ve gruplar") } footer: { Text("Adı bildirimde göründüğü gibi yaz.").foregroundStyle(.secondary).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading) }
            Section("Zaman") {
                Toggle("Sessiz saatler", isOn: $model.settings.quietHoursEnabled)
                if model.settings.quietHoursEnabled {
                    DatePicker("Başlangıç", selection: time(\.quietStart), displayedComponents: .hourAndMinute)
                    DatePicker("Bitiş", selection: time(\.quietEnd), displayedComponents: .hourAndMinute)
                }
                Toggle("Mac açılınca başla", isOn: Binding(get: { model.launchAtLogin }, set: { model.launchAtLogin = $0 }))
            }
        }
        .formStyle(.grouped)
    }

    private var people: [String] { Set(model.settings.rules.keys).union(model.settings.personCharacters.keys).sorted() }
    private func describe(_ p: String) -> String {
        if let c = model.settings.personCharacters[p] { return CNCharacter.find(c).name + " okur" }
        return model.settings.rules[p] == .always ? "Her zaman okunur" : "Okunmaz"
    }
    private func add() {
        let n = name.trimmingCharacters(in: .whitespaces)
        model.settings.rules[n] = CNSettings.Rule(rawValue: choice)
        model.settings.personCharacters[n] = CNSettings.Rule(rawValue: choice) == nil ? choice : nil
        name = ""
    }
    private func time(_ path: WritableKeyPath<CNSettings, Int>) -> Binding<Date> {
        Binding(get: { Calendar.current.startOfDay(for: Date()).addingTimeInterval(Double(model.settings[keyPath: path]) * 60) },
                set: { let c = Calendar.current.dateComponents([.hour, .minute], from: $0); model.settings[keyPath: path] = (c.hour ?? 0) * 60 + (c.minute ?? 0) })
    }
}

struct CloudTab: View {
    @Bindable var model: AppModel
    @State private var key = ""
    var body: some View {
        Form {
            Section {
                Toggle("Cümleleri Claude yazsın", isOn: $model.settings.cloudEnabled).disabled(!model.hasKey && !model.settings.cloudEnabled)
                HStack {
                    SecureField("", text: $key, prompt: Text(model.hasKey ? "Anahtar kayıtlı, değiştirmek için yaz" : "Anthropic API anahtarı")).labelsHidden().textFieldStyle(.roundedBorder)
                    Button("Kaydet") { model.saveKey(key); key = "" }.disabled(key.isEmpty)
                }
            } footer: {
                Text("Açıkken mesajların Anthropic'e gider ve karakterler gerçekten kendi cümlelerini kurar. Kapalıyken hiçbir şey Mac'inden çıkmaz; karakterler hazır kalıplarla konuşur.").foregroundStyle(.secondary).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
            }
            Section("Her durumda Mac'inde kalanlar") {
                Label("Doğrulama kodları ve şifreler", systemImage: "key")
                Label("Banka bildirimleri", systemImage: "creditcard")
                Label("Üretilen ses", systemImage: "waveform")
            }
        }
        .formStyle(.grouped)
    }
}
