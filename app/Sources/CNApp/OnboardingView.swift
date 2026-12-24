import CNCore
import SwiftUI

struct OnboardingView: View {
    @Bindable var model: AppModel
    @State var step = 0
    @State private var key = ""
    @Environment(\.dismiss) private var dismiss
    private let last = 5

    var body: some View {
        VStack(spacing: 0) {
            content.frame(maxWidth: .infinity, maxHeight: .infinity).padding(.horizontal, 36)
            HStack {
                Button("Geri") { step -= 1 }.opacity(step > 0 ? 1 : 0).disabled(step == 0)
                Spacer()
                HStack(spacing: 6) {
                    ForEach(0...last, id: \.self) { Circle().fill($0 == step ? AnyShapeStyle(model.character.color) : AnyShapeStyle(.quaternary)).frame(width: 7, height: 7) }
                }
                .accessibilityLabel("Adım \(step + 1) / \(last + 1)")
                Spacer()
                Button(step == last ? "Bitti" : skippable ? "Şimdilik geç" : "Devam") {
                    if step == last { model.onboarded = true; dismiss() } else { step += 1 }
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding(20)
        }
        .frame(width: 580, height: 600)
        .onChange(of: model.hasAccess) { _, ok in if ok, step == 1 { step = 2 } }
    }

    private var skippable: Bool { (step == 1 && !model.hasAccess) || (step == 2 && !model.airPodsConnected) }

    @ViewBuilder private var content: some View {
        switch step {
        case 0:
            page("airpods", "Selam, ben kulağındaki ses", "Mac'ine gelen bildirimleri AirPods'una, seçtiğin karakterin ağzından okurum. Ekrana bakmana gerek kalmaz.") {
                HStack(spacing: 14) { ForEach(CNCharacter.all) { CharacterBadge(character: $0, size: 52) } }
            }
        case 1:
            page("lock.open", "Bildirimlerini görmem lazım", "macOS bunun için Tam Disk Erişimi istiyor. Açılan listede Kulaktan'ı aç; macOS yeniden başlatmamı isterse kabul et.") {
                if model.hasAccess { ok("İzin tamam") } else { Button("Sistem Ayarları'nı aç") { model.openFullDiskAccess() }.buttonStyle(.borderedProminent).controlSize(.large) }
            }
        case 2:
            page("airpods.gen3", "AirPods'unu tak", "Yalnızca AirPods'a okurum. Çıkarırsan susarım; mesajların asla hoparlörden duyulmaz.") {
                if model.airPodsConnected { ok(model.route?.name ?? "Bağlı") } else { Label("Şu an: \(model.route?.name ?? "çıkış yok")", systemImage: "speaker.wave.2").foregroundStyle(.secondary) }
            }
        case 3:
            VStack(spacing: 10) {
                Text("Kim okusun?").font(.title.bold()).padding(.top, 24)
                Text("Dinle, birini seç. Sonra istediğin an değiştirirsin.").foregroundStyle(.secondary)
                ForEach(CNCharacter.all) { c in
                    CharacterCard(character: c, selected: c.id == model.settings.characterId) { model.settings.characterId = c.id } listen: { model.preview(c) }
                }
                Spacer(minLength: 0)
            }
        case 4:
            VStack(spacing: 14) {
                Text("Cümleleri kim kursun?").font(.title.bold()).padding(.top, 40)
                Text("Kodlar ve banka mesajları hiçbirinde dışarı çıkmaz.").foregroundStyle(.secondary)
                EnginePicker(model: model).padding(.top, 6)
                if !model.hasKey {
                    HStack { SecureField("", text: $key, prompt: Text("Claude için Anthropic anahtarı")).labelsHidden().textFieldStyle(.roundedBorder); Button("Kaydet") { model.saveKey(key); key = "" }.disabled(key.isEmpty) }.padding(.horizontal, 10)
                }
                Spacer(minLength: 0)
            }
        default:
            page("checkmark.seal", "Hazırız", "Bir deneme bildirimi göndereyim, kulağında \(model.character.name) konuşsun. macOS bildirim izni sorarsa izin ver.") {
                Button("Deneme gönder") { model.sendTestNotification() }.buttonStyle(.borderedProminent).controlSize(.large)
            }
        }
    }

    private func ok(_ s: String) -> some View { Label(s, systemImage: "checkmark.circle.fill").font(.headline).foregroundStyle(.green) }

    private func page(_ symbol: String, _ title: String, _ text: String, @ViewBuilder _ action: () -> some View) -> some View {
        VStack(spacing: 18) {
            Image(systemName: symbol).font(.system(size: 60, weight: .light)).foregroundStyle(model.character.color.gradient).frame(height: 80).accessibilityHidden(true)
            Text(title).font(.title.bold())
            Text(text).multilineTextAlignment(.center).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).frame(maxWidth: 420)
            action().padding(.top, 8)
        }
    }
}
