import SwiftUI
import UniformTypeIdentifiers

struct ShelfView: View {
    @EnvironmentObject private var shelf: ShelfStore
    @EnvironmentObject private var vm: NotchViewModel
    @AppStorage(Prefs.converterFormat) private var quickFormat = "png"

    @State private var shelfTargeted = false
    @State private var convertTargeted = false

    private var format: ImageFormat { ImageFormat(rawValue: quickFormat) ?? .png }

    var body: some View {
        HStack(spacing: 12) {
            shelfArea
            convertZone
                .frame(width: 150)
        }
        .onChange(of: shelfTargeted || convertTargeted) { _, targeted in
            vm.isDropTargeted = targeted
        }
    }

    // MARK: - Prateleira

    private var shelfArea: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("Shelf")
                    .font(.system(size: 13, weight: .bold))
                if !shelf.items.isEmpty {
                    Text(shelf.selection.isEmpty ? "\(shelf.items.count) itens" : "\(shelf.selection.count) selecionado(s)")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.5))
                }
                if let message = shelf.statusMessage {
                    Text(message)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.green)
                        .transition(.opacity)
                }
                Spacer(minLength: 0)
                if !shelf.items.isEmpty {
                    Menu {
                        ForEach(ImageFormat.available) { f in
                            Button("Converter para \(f.label)") {
                                shelf.convert(shelf.targetItems.map(\.url), to: f)
                            }
                        }
                    } label: {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help("Converter imagens")

                    IconButton(systemName: "paperplane.fill", size: 11, help: "Enviar por AirDrop") {
                        shelf.airDrop(shelf.targetItems)
                    }
                    IconButton(systemName: "doc.on.doc", size: 11, help: "Copiar arquivos") {
                        shelf.copyToPasteboard(shelf.targetItems)
                    }
                    IconButton(systemName: "trash", size: 11, help: "Limpar a shelf") {
                        shelf.clear()
                    }
                }
            }
            .animation(.easeInOut(duration: 0.2), value: shelf.statusMessage)

            if shelf.items.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "tray.and.arrow.down")
                        .font(.system(size: 26))
                        .foregroundStyle(.white.opacity(0.4))
                    Text("Arraste arquivos até o notch para guardar aqui")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.55))
                    Text("Depois é só arrastar de volta para onde quiser")
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.35))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(shelf.items) { item in
                            ShelfItemView(item: item, selected: shelf.selection.contains(item.id))
                        }
                    }
                    .padding(.vertical, 2)
                }
                .frame(maxHeight: .infinity)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DropZoneBorder(active: shelfTargeted, tint: .teal))
        .onDrop(of: ShelfStore.dropTypes, isTargeted: $shelfTargeted) { providers in
            shelf.handleDrop(providers, convertTo: nil)
            return true
        }
    }

    // MARK: - Conversor rápido

    private var convertZone: some View {
        VStack(spacing: 8) {
            if shelf.isConverting {
                ProgressView()
                    .controlSize(.small)
                Text("Convertendo…")
                    .font(.system(size: 11, weight: .medium))
            } else {
                Image(systemName: "photo.on.rectangle.angled")
                    .font(.system(size: 24))
                    .foregroundStyle(convertTargeted ? Color.pink : Color.white.opacity(0.6))
                    .symbolEffect(.bounce, value: convertTargeted)
                Text("Solte imagens aqui para converter")
                    .font(.system(size: 10, weight: .medium))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.7))
            }

            Menu {
                ForEach(ImageFormat.available) { f in
                    Button(f.label) { quickFormat = f.rawValue }
                }
            } label: {
                Text("→ \(format.label)")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Capsule().fill(Color.pink.opacity(0.25)))
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DropZoneBorder(active: convertTargeted, tint: .pink))
        .onDrop(of: ShelfStore.dropTypes, isTargeted: $convertTargeted) { providers in
            shelf.handleDrop(providers, convertTo: format)
            return true
        }
    }
}

struct ShelfItemView: View {
    let item: ShelfItem
    let selected: Bool
    @EnvironmentObject private var shelf: ShelfStore
    @State private var hovering = false

    var body: some View {
        VStack(spacing: 4) {
            ZStack(alignment: .topTrailing) {
                Group {
                    if let thumb = item.thumbnail {
                        Image(nsImage: thumb)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    } else {
                        Image(nsImage: item.icon)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                    }
                }
                .frame(width: 54, height: 54)
                .overlay(alignment: .bottomLeading) {
                    if item.isImage {
                        Text(item.fileExtension)
                            .font(.system(size: 8, weight: .heavy))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(Color.black.opacity(0.7)))
                            .offset(x: -2, y: 2)
                    }
                }

                if hovering {
                    Button {
                        shelf.remove(item)
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 13))
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, Color.black.opacity(0.8))
                    }
                    .buttonStyle(.plain)
                    .offset(x: 6, y: -6)
                }
            }

            Text(item.name)
                .font(.system(size: 9, weight: .medium))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(width: 70)
                .foregroundStyle(.white.opacity(0.85))
        }
        .padding(6)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(selected ? Color.teal.opacity(0.3) : Color.white.opacity(hovering ? 0.08 : 0))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(selected ? Color.teal : Color.clear, lineWidth: 1.5)
        )
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture(count: 2) { shelf.open(item) }
        .onTapGesture { shelf.toggleSelection(item) }
        .onDrag {
            NSItemProvider(contentsOf: item.url) ?? NSItemProvider()
        }
        .contextMenu {
            Button("Abrir") { shelf.open(item) }
            Button("Mostrar no Finder") { shelf.reveal([item]) }
            Button("Enviar por AirDrop") { shelf.airDrop([item]) }
            Button("Copiar") { shelf.copyToPasteboard([item]) }
            if item.isImage {
                Divider()
                Menu("Converter para") {
                    ForEach(ImageFormat.available) { f in
                        Button(f.label) { shelf.convert([item.url], to: f) }
                    }
                }
            }
            Divider()
            Button("Remover da shelf", role: .destructive) { shelf.remove(item) }
        }
        .help(item.url.path)
    }
}
