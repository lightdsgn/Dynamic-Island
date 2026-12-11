import SwiftUI

struct ClipboardView: View {
    @EnvironmentObject private var clipboard: ClipboardService
    @AppStorage(Prefs.clipboardEnabled) private var enabled = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("Área de transferência")
                    .font(.system(size: 13, weight: .bold))
                Text("\(clipboard.items.count)")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.5))
                Spacer(minLength: 0)
                if !enabled {
                    Text("Pausado")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.orange)
                }
                IconButton(systemName: enabled ? "pause.fill" : "play.fill", size: 11,
                           help: enabled ? "Pausar histórico" : "Retomar histórico") {
                    enabled.toggle()
                }
                if !clipboard.items.isEmpty {
                    IconButton(systemName: "trash", size: 11, help: "Limpar histórico") {
                        clipboard.clear()
                    }
                }
            }

            if clipboard.items.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "doc.on.clipboard")
                        .font(.system(size: 26))
                        .foregroundStyle(.white.opacity(0.4))
                    Text("Tudo que você copiar aparece aqui")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.55))
                    Text("Clique num item para copiar de novo")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.35))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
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
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Image(systemName: item.kindIcon)
                    .font(.system(size: 9, weight: .bold))
                Text(item.date.formatted(.relative(presentation: .named).locale(ptBR)))
                    .font(.system(size: 9))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .foregroundStyle(.white.opacity(0.45))

            preview
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(9)
        .frame(width: 138, height: 116)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(hovering ? 0.12 : 0.07))
        )
        .overlay {
            if justCopied {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.green.opacity(0.85))
                    .overlay(
                        Label("Copiado!", systemImage: "checkmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.black)
                    )
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: justCopied)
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
            Text(text)
                .font(.system(size: 11))
                .lineLimit(5)
                .foregroundStyle(.white.opacity(0.9))
        case .image(let image):
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .files(let urls):
            VStack(alignment: .leading, spacing: 4) {
                if let first = urls.first {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: first.path))
                        .resizable()
                        .frame(width: 36, height: 36)
                    Text(urls.count == 1 ? first.lastPathComponent : "\(first.lastPathComponent) e mais \(urls.count - 1)")
                        .font(.system(size: 10, weight: .medium))
                        .lineLimit(3)
                }
            }
        }
    }
}
