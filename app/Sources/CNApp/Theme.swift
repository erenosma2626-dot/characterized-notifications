import CNCore
import SwiftUI

extension CNCharacter {
    var color: Color {
        switch id {
        case "makara": .orange
        case "asistan": .indigo
        case "anlatici": .purple
        default: .gray
        }
    }
}

struct CharacterBadge: View {
    let character: CNCharacter
    var size: CGFloat = 36
    var body: some View {
        Image(systemName: character.symbol)
            .font(.system(size: size * 0.46, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(character.color.gradient, in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            .accessibilityHidden(true)
    }
}

struct CharacterCard: View {
    let character: CNCharacter
    let selected: Bool
    let select: () -> Void
    let listen: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            CharacterBadge(character: character, size: 42)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(character.name).font(.headline)
                    if selected { Image(systemName: "checkmark.circle.fill").foregroundStyle(character.color) }
                }
                Text(character.tagline).font(.subheadline).foregroundStyle(.secondary)
                Text("“\(character.sample)”").font(.callout).italic().fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Button(action: listen) { Image(systemName: "play.circle.fill").font(.title) }
                .buttonStyle(.plain).foregroundStyle(character.color)
                .help("\(character.name) sesini dinle").accessibilityLabel("\(character.name) sesini dinle")
        }
        .padding(12)
        .background(selected ? AnyShapeStyle(character.color.opacity(0.12)) : AnyShapeStyle(.quaternary.opacity(0.5)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(selected ? character.color : .clear, lineWidth: 1.5))
        .contentShape(Rectangle())
        .onTapGesture(perform: select)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
