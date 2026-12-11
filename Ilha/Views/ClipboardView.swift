import SwiftUI

struct ClipboardView: View {
    @EnvironmentObject private var clipboard: ClipboardService
    @AppStorage(Prefs.clipboardEnabled) private var enabled = true

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                SectionLabel(text: clipboard.items.isEmpty ? "Copiados" : "Copiados · \(clipboard.items.count)")
                if !enabled {
                    Text("Pausado")
                        .font(Theme.Typo.caption)
                        .foregroundStyle(Color.orange)
                }
                Spacer(minLength: 0)
                GlassPill(title: enabled ? "Pausar" : "Retomar", icon: enabled ? "pause.fill" : "play.fill") {
                    enabled.toggle()
                }
                if !clipboard.items.isEmpty {
                    GlassPill(title: "Limpar", icon: "trash") { clipboard.clear() }
                }
            }

            if clipboard.items.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "doc.on.clipboard")
                        .font(.system(size: 22))
                        .foregroundStyle(Theme.tertiary)
                    Text("Tudo que você copiar aparece aqui")
                        .font(Theme.Typo.headline)
                    Text("Clique num item para copiar de novo.")
                        .font(Theme.Typo.caption)
                        .foregroundStyle(Theme.tertiary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(clipboard.items) { item in
                            ClipCard(item: item, justCopied: clipboard.lastCopiedID == item.id)
                        }
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
    }
}

struct ClipCard: View {
    let item: ClipItem
    let justCopied: Bool
    @EnvironmentObject private var clipboard: ClipboardService
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            preview
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            HStack(spacing: 5) {
                Image(systemName: item.kindIcon)
                    .font(.system(size: 9, weight: .bold))
                Text(item.date.formatted(.relative(presentation: .named).locale(ptBR)))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .font(Theme.Typo.micro)
            .foregroundStyle(Theme.tertiary)
            .padding(.top, 8)
        }
        .padding(12)
        .frame(width: 140, height: 118)
        .background(
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .fill(hovering ? Theme.fillStrong : Theme.fill)
        )
        .overlay {
            if justCopied {
                RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                    .fill(.black.opacity(0.75))
                    .overlay(
                        VStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 22))
                                .foregroundStyle(Color.green)
                            Text("Copiado")
                                .font(Theme.Typo.headline)
                        }
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
            }
        }
        .scaleEffect(hovering ? 1.02 : 1)
        .animation(Theme.quick, value: hovering)
        .animation(Theme.quick, value: justCopied)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture { clipboard.copy(item) }
        .contextMenu {
            Button("Copiar") { clipboard.copy(item) }
            Button("Remover", role: .destructive) { clipboard.remove(item) }
        }
    }

    @ViewBuilder
    private var preview: some View {
        switch item.kind {
        case .text(let text):
            Text(text.trimmingCharacters(in: .whitespacesAndNewlines))
                .font(.system(size: 12))
                .lineSpacing(2)
                .lineLimit(4)
                .foregroundStyle(Theme.primary.opacity(0.92))
        case .image(let image):
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        case .files(let urls):
            HStack(spacing: 8) {
                if let first = urls.first {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: first.path))
                        .resizable()
                        .frame(width: 34, height: 34)
                    Text(urls.count == 1 ? first.lastPathComponent : "\(first.lastPathComponent) +\(urls.count - 1)")
                        .font(Theme.Typo.caption)
                        .lineLimit(3)
                }
            }
        }
    }
}
