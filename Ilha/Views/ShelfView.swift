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
        HStack(spacing: 14) {
            shelfArea
            convertTile
                .frame(width: 132)
        }
        .onChange(of: shelfTargeted || convertTargeted) { _, targeted in
            vm.isDropTargeted = targeted
        }
    }

    // MARK: - Prateleira

    private var shelfArea: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                SectionLabel(text: shelf.selection.isEmpty
                             ? (shelf.items.isEmpty ? "Shelf" : "Shelf · \(shelf.items.count)")
                             : "\(shelf.selection.count) selecionado(s)")
                if let message = shelf.statusMessage {
                    Text(message)
                        .font(Theme.Typo.caption)
                        .foregroundStyle(Color.green)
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
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .foregroundStyle(Theme.secondary)
                    .help("Converter imagens")

                    SmallAction(systemName: "paperplane.fill", help: "AirDrop") { shelf.airDrop(shelf.targetItems) }
                    SmallAction(systemName: "doc.on.doc", help: "Copiar") { shelf.copyToPasteboard(shelf.targetItems) }
                    SmallAction(systemName: "trash", help: "Limpar") { shelf.clear() }
                }
            }
            .font(.system(size: 11, weight: .semibold))
            .animation(Theme.quick, value: shelf.statusMessage)

            if shelf.items.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "tray.and.arrow.down")
                        .font(.system(size: 22, weight: .regular))
                        .foregroundStyle(Theme.tertiary)
                    Text("Arraste arquivos até o notch")
                        .font(Theme.Typo.headline)
                    Text("Eles ficam guardados aqui até você precisar.")
                        .font(Theme.Typo.caption)
                        .foregroundStyle(Theme.tertiary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(shelf.items) { item in
                            ShelfItemView(item: item, selected: shelf.selection.contains(item.id))
                        }
                    }
                }
                .frame(maxHeight: .infinity)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DropSurface(active: shelfTargeted, tint: Color(red: 0.35, green: 0.8, blue: 1)))
        .onDrop(of: ShelfStore.dropTypes, isTargeted: $shelfTargeted) { providers in
            shelf.handleDrop(providers, convertTo: nil)
            return true
        }
    }

    // MARK: - Conversor

    private var convertTile: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(convertTargeted ? Color.pink.opacity(0.25) : Theme.fill)
                    .frame(width: 42, height: 42)
                if shelf.isConverting {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "wand.and.sparkles")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(convertTargeted ? Color.pink : Theme.secondary)
                        .symbolEffect(.bounce, value: convertTargeted)
                }
            }

            VStack(spacing: 2) {
                Text(shelf.isConverting ? "Convertendo…" : "Converter")
                    .font(Theme.Typo.headline)
                Text("Solte imagens aqui")
                    .font(Theme.Typo.caption)
                    .foregroundStyle(Theme.tertiary)
            }

            Menu {
                ForEach(ImageFormat.available) { f in
                    Button(f.label) { quickFormat = f.rawValue }
                }
            } label: {
                HStack(spacing: 3) {
                    Text("para \(format.label)")
                    Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold))
                }
                .font(Theme.Typo.caption)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .islandGlass(in: Capsule(), tint: Color.pink.opacity(0.35))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DropSurface(active: convertTargeted, tint: .pink))
        .onDrop(of: ShelfStore.dropTypes, isTargeted: $convertTargeted) { providers in
            shelf.handleDrop(providers, convertTo: format)
            return true
        }
    }
}

/// Superfície discreta; só mostra a borda quando algo está sendo arrastado por cima.
struct DropSurface: View {
    var active: Bool
    var tint: Color

    var body: some View {
        RoundedRectangle(cornerRadius: Theme.radiusLarge, style: .continuous)
            .fill(active ? tint.opacity(0.12) : Theme.fill.opacity(0.6))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radiusLarge, style: .continuous)
                    .strokeBorder(active ? tint.opacity(0.9) : Color.clear,
                                  style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            )
            .animation(Theme.quick, value: active)
    }
}

private struct SmallAction: View {
    let systemName: String
    let help: String
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(hovering ? Theme.primary : Theme.secondary)
                .frame(width: 24, height: 24)
                .background(Circle().fill(hovering ? Theme.fill : .clear))
                .contentShape(Circle())
        }
        .buttonStyle(PressableStyle())
        .onHover { hovering = $0 }
        .help(help)
    }
}

struct ShelfItemView: View {
    let item: ShelfItem
    let selected: Bool
    @EnvironmentObject private var shelf: ShelfStore
    @State private var hovering = false

    var body: some View {
        VStack(spacing: 6) {
            ZStack(alignment: .topTrailing) {
                Group {
                    if let thumb = item.thumbnail {
                        Image(nsImage: thumb)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 50, height: 50)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5)
                            )
                    } else {
                        Image(nsImage: item.icon)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 50, height: 50)
                    }
                }
                .shadow(color: .black.opacity(0.4), radius: 4, y: 2)

                if hovering {
                    Button {
                        shelf.remove(item)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 7, weight: .black))
                            .foregroundStyle(Color.black)
                            .frame(width: 15, height: 15)
                            .background(Circle().fill(Color.white))
                    }
                    .buttonStyle(PressableStyle())
                    .offset(x: 5, y: -5)
                    .transition(.scale.combined(with: .opacity))
                }
            }

            Text(item.name)
                .font(.system(size: 10, weight: .medium))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .truncationMode(.middle)
                .frame(width: 68, height: 26, alignment: .top)
                .foregroundStyle(selected ? Theme.primary : Theme.secondary)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                .fill(selected ? Color.accentColor.opacity(0.35) : (hovering ? Theme.fill : .clear))
        )
        .contentShape(Rectangle())
        .animation(Theme.quick, value: hovering)
        .animation(Theme.quick, value: selected)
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
