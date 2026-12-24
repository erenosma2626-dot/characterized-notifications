import CNCore
import SwiftUI
import UniformTypeIdentifiers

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
                StyleCard(model: model)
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

struct StyleCard: View {
    @Bindable var model: AppModel
    @State private var picking = false
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "wand.and.stars").font(.title2).foregroundStyle(.tint).frame(width: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text("Otomatik").font(.headline)
                Text(model.styleProblem ?? model.style.map { "Tarz dosyan: \($0.description)" } ?? "Tarz dosyanı seç; kimin, nasıl okuyacağına ona göre karar vereyim.")
                    .font(.callout).foregroundStyle(model.styleProblem == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.orange)).fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button(model.style == nil ? "Dosya seç…" : "Değiştir…") { picking = true }
                    if model.style != nil {
                        Button("Düzenle") { model.editStyle() }
                        if !model.isAuto { Button("Otomatiğe geç") { model.settings.characterId = CNSettings.auto } }
                    }
                }
                .controlSize(.small).padding(.top, 4)
            }
            Spacer(minLength: 0)
            if model.isAuto { Image(systemName: "checkmark.circle.fill").foregroundStyle(.tint) }
        }
        .padding(12)
        .background(model.isAuto ? Color.accentColor.opacity(0.12) : Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .fileImporter(isPresented: $picking, allowedContentTypes: [.plainText, UTType(filenameExtension: "md") ?? .plainText]) { if case .success(let url) = $0 { model.importStyle(url) } }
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
                EnginePicker(model: model)
            } header: { Text("Cümleleri kim kursun?") }
            Section {
                HStack {
                    SecureField("", text: $key, prompt: Text(model.hasKey ? "Anahtar kayıtlı, değiştirmek için yaz" : "Anthropic API anahtarı")).labelsHidden().textFieldStyle(.roundedBorder)
                    Button("Kaydet") { model.saveKey(key); key = "" }.disabled(key.isEmpty)
                }
            } footer: {
                Text("Yalnızca Claude için gerekir. Kaydedince Claude seçilir ve mesajların Anthropic'e gitmeye başlar.").foregroundStyle(.secondary).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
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

struct EnginePicker: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(spacing: 8) {
            row(.templates, "text.quote", "Hazır kalıplar", "Bedava. Mesajın Mac'inden çıkmaz.", enabled: true)
            row(.apple, "apple.logo", "Apple modeli", apple, enabled: model.appleAvailability == .ready)
            row(.claude, "sparkles", "Claude", model.hasKey ? "Karakter cümleyi baştan kurar. Ücretli, mesajların Anthropic'e gider." : "Karakter cümleyi baştan kurar. Ücretli, mesajların Anthropic'e gider; önce anahtar gir.", enabled: model.hasKey)
        }
    }

    private var apple: String {
        switch model.appleAvailability {
        case .ready: "Bedava. Karakter mesajı kendi girişiyle okur, mesajın Mac'inden çıkmaz." + (model.isAuto ? " Otomatik modda hazır kalıplar kullanılır." : "")
        case .needsMacOS26: "macOS 26 veya üstü gerekiyor."
        case .turnedOff: "Önce Sistem Ayarları'ndan Apple Intelligence'ı aç."
        case .downloading: "macOS modeli henüz indiriyor, biraz sonra dene."
        case .unsupported: "Bu Mac'te Türkçe için kullanılamıyor."
        }
    }

    private func row(_ engine: CNSettings.Engine, _ symbol: String, _ title: String, _ detail: String, enabled: Bool) -> some View {
        let selected = model.settings.engine == engine
        return Button { model.settings.engine = engine } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.title3).frame(width: 26).foregroundStyle(selected ? AnyShapeStyle(model.character.color) : AnyShapeStyle(.secondary))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).fontWeight(.semibold)
                    Text(detail).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                if selected { Image(systemName: "checkmark.circle.fill").foregroundStyle(model.character.color) }
            }
            .padding(10)
            .contentShape(Rectangle())
            .background(selected ? model.character.color.opacity(0.14) : .clear, in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.55)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
