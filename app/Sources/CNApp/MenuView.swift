import CNCore
import SwiftUI

struct MenuIcon: View {
    let status: AppModel.Status
    var body: some View {
        switch status {
        case .noAccess, .noEngine: Image(systemName: "exclamationmark.triangle")
        case .paused: Image(systemName: "pause.circle")
        case .speaking: Image(systemName: "waveform")
        case .noAirPods, .loading: Image(systemName: "airpods").opacity(0.45)
        case .ready: Image(systemName: "airpods")
        }
    }
}

struct MenuView: View {
    @Bindable var model: AppModel
    @State private var expanded: UUID?
    @State var showSkipped = false
    @Environment(\.openWindow) private var openWindow
    @Environment(\.openSettings) private var openSettings

    private var headline: (String, String) {
        switch model.status {
        case .loading: ("Sesimi açıyorum…", "Birkaç saniye sürer")
        case .noEngine: ("Bir sorun var", model.problem ?? "")
        case .noAccess: ("Bildirimlerini göremiyorum", "Tam Disk Erişimi izni gerekiyor")
        case .paused: ("Susuyorum", "Devam et deyince okurum")
        case .noAirPods: ("AirPods'unu bekliyorum", "Takınca okumaya başlarım")
        case .speaking: ("Okuyorum", model.route?.name ?? "")
        case .ready: ("Kulağım sende", model.route?.name ?? "")
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                MenuIcon(status: model.status).font(.title2).frame(width: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text(headline.0).font(.headline)
                    Text(headline.1).font(.caption).foregroundStyle(.secondary).lineLimit(3)
                }
                Spacer()
                Button { model.settings.paused.toggle() } label: {
                    Image(systemName: model.settings.paused ? "play.fill" : "pause.fill").frame(width: 26, height: 26)
                        .background(.quaternary, in: Circle())
                }
                .buttonStyle(.plain)
                .help(model.settings.paused ? "Devam et" : "Duraklat").accessibilityLabel(model.settings.paused ? "Devam et" : "Duraklat")
            }
            if model.status == .noAccess {
                Button("İzni ver") { show("onboarding") }.buttonStyle(.borderedProminent).frame(maxWidth: .infinity)
            }

            if model.style != nil {
                Button { model.settings.characterId = CNSettings.auto } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "wand.and.stars").foregroundStyle(model.isAuto ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                        Text("Otomatik").fontWeight(model.isAuto ? .semibold : .regular)
                        Text("Kişiye göre değişir").font(.caption).foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                        if model.isAuto { Image(systemName: "checkmark").foregroundStyle(.tint) }
                    }
                    .padding(.vertical, 8).padding(.horizontal, 10)
                    .background(model.isAuto ? Color.accentColor.opacity(0.14) : .clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityAddTraits(model.isAuto ? .isSelected : [])
            }
            HStack(spacing: 8) {
                ForEach(CNCharacter.all) { c in
                    let on = c.id == model.settings.characterId
                    Button { model.settings.characterId = c.id } label: {
                        VStack(spacing: 5) {
                            CharacterBadge(character: c, size: 34).saturation(on ? 1 : 0.35).opacity(on ? 1 : 0.7)
                            Text(c.name).font(.caption).fontWeight(on ? .semibold : .regular)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 8)
                        .background(on ? c.color.opacity(0.15) : .clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).help(c.tagline).accessibilityAddTraits(on ? .isSelected : [])
                }
            }

            Divider()
            if model.history.isEmpty {
                Text("Henüz bir şey okumadım.").font(.callout).foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.vertical, 10)
            } else {
                Text("Son okuduklarım").font(.caption).foregroundStyle(.secondary)
                ScrollView {
                    VStack(spacing: 2) { ForEach(model.history) { row($0) } }
                }
                .frame(height: min(CGFloat(model.history.count) * 34 + (expanded == nil ? 0 : 60), 220))
            }
            if model.isAuto, !model.skipped.isEmpty {
                Button { withAnimation(.snappy) { showSkipped.toggle() } } label: {
                    HStack { Text("Okumadıklarım (\(model.skipped.count))"); Spacer(); Image(systemName: showSkipped ? "chevron.down" : "chevron.right") }
                        .font(.caption).foregroundStyle(.secondary).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if showSkipped {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(Array(model.skipped.enumerated()), id: \.offset) { _, n in
                                VStack(alignment: .leading, spacing: 1) {
                                    Text([n.sender, n.group].compactMap { $0 }.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                    Text(n.body).font(.callout).lineLimit(2)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .frame(height: min(CGFloat(model.skipped.count) * 46, 160))
                }
            }
            Divider()
            HStack {
                Button("Ayarlar…") { NSApp.activate(ignoringOtherApps: true); openSettings() }
                Spacer()
                Button("Çık") { NSApp.terminate(nil) }
            }
            .buttonStyle(.plain).font(.callout)
        }
        .padding(14)
        .frame(width: 330)
    }

    private func show(_ id: String) { NSApp.activate(ignoringOtherApps: true); openWindow(id: id) }

    private func row(_ r: ReadingRecord) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text(verbatim: r.date.formatted(Date.VerbatimFormatStyle(format: "\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits)" as Date.FormatString, timeZone: .current, calendar: .current))).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                Text(r.sender).lineLimit(1)
                Text(AppCatalog.name(for: r.metadata.app)).font(.caption).foregroundStyle(.tertiary).lineLimit(1)
                Spacer(minLength: 0)
                Button { model.replay(r) } label: { Image(systemName: "play.circle") }
                    .buttonStyle(.plain).foregroundStyle(CNCharacter.find(r.line.character).color)
                    .help("Tekrar dinle").accessibilityLabel("\(r.sender) mesajını tekrar dinle")
            }
            if expanded == r.id {
                Text(r.line.text).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                if model.settings.engine == .claude, let why = r.templateReason { Text(why).font(.caption2).foregroundStyle(.tertiary).fixedSize(horizontal: false, vertical: true) }
            }
        }
        .padding(.vertical, 6).padding(.horizontal, 6)
        .contentShape(Rectangle())
        .onTapGesture { withAnimation(.snappy) { expanded = expanded == r.id ? nil : r.id } }
    }
}
