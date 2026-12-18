import AppKit
import ClipKit
import SwiftUI

struct ShelfView: View {
    enum Field: Hashable { case search, name }

    @Bindable var model: ShelfModel
    @FocusState private var focus: Field?
    @State private var name = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            tabs
            if model.visible.isEmpty {
                emptyState
            } else {
                strip
            }
        }
        .padding(.top, 12)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onChange(of: model.focusRequest) { focus = .search }
        .onChange(of: model.naming) { _, naming in
            if case .rename(let board) = naming { name = board.name } else { name = "" }
            if naming != nil { focus = .name }
        }
        .onAppear { focus = .search }
    }

    private var tabs: some View {
        HStack(spacing: 6) {
            HStack(spacing: 6) {
                LucideIcon(icon: .search, size: 15).foregroundStyle(.secondary)
                TextField("Search", text: $model.query)
                    .textFieldStyle(.plain)
                    .focused($focus, equals: .search)
                    .frame(width: model.query.isEmpty ? 60 : 160)
            }
            .padding(.horizontal, 10)
            .frame(height: 30)
            .animation(.easeOut(duration: 0.15), value: model.query.isEmpty)

            TabChip(title: "Clipboard", isActive: model.currentBoard == nil) {
                LucideIcon(icon: .history, size: 13)
            }
            .onTapGesture { model.showBoard(nil) }

            ForEach(model.service.boards) { board in
                if model.naming == .rename(board) {
                    nameField(dot: BoardStyle.color(board)) { model.renameBoard(board, to: name) }
                } else {
                    BoardTab(board: board, model: model)
                }
            }

            if model.naming == .new {
                nameField(dot: BoardStyle.colors[model.service.boards.count % BoardStyle.colors.count]) {
                    model.createBoard(named: name)
                }
            } else {
                LucideIcon(icon: .plus, size: 15)
                    .frame(width: 30, height: 30)
                    .contentShape(Rectangle())
                    .onTapGesture { model.naming = .new }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 18)
    }

    private func nameField(dot: Color, submit: @escaping () -> Void) -> some View {
        HStack(spacing: 7) {
            Circle().fill(dot).frame(width: 10, height: 10)
            TextField("Board name", text: $name)
                .textFieldStyle(.plain)
                .focused($focus, equals: .name)
                .frame(width: 120)
                .onSubmit {
                    submit()
                    focus = .search
                }
        }
        .padding(.horizontal, 12)
        .frame(height: 30)
        .background(Color.primary.opacity(0.1), in: Capsule())
    }

    private var strip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 16) {
                    ForEach(Array(model.visible.enumerated()), id: \.element.id) { index, clip in
                        CardView(
                            clip: clip, index: index, isSelected: model.isSelected(index), media: model.media, now: model.shownAt,
                            accent: model.currentBoard.map(BoardStyle.color)
                        )
                            .id(clip.id)
                            .draggable(CardDrag(id: clip.id)) {
                                dragPreview(for: clip)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                let event = NSApp.currentEvent
                                let flags = event?.modifierFlags ?? []
                                if (event?.clickCount ?? 1) >= 2, !flags.contains(.command), !flags.contains(.shift) {
                                    model.paste(at: index)
                                } else {
                                    model.click(index, command: flags.contains(.command), shift: flags.contains(.shift))
                                }
                            }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
            }
            .onChange(of: model.selected) { _, index in
                guard model.visible.indices.contains(index) else { return }
                withAnimation(.easeOut(duration: 0.15)) {
                    proxy.scrollTo(model.visible[index].id, anchor: .center)
                }
            }
        }
    }

    private func dragPreview(for clip: Clip) -> some View {
        let count = model.selectedClips.contains { $0.id == clip.id } ? model.selectedClips.count : 1
        return Text(count == 1 ? "1 card" : "\(count) cards")
            .font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Color.accentColor, in: Capsule())
            .foregroundStyle(.white)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            LucideIcon(icon: .clipboard, size: 34).foregroundStyle(.secondary)
            Text(emptyText).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyText: String {
        if !model.query.isEmpty { return "Nothing found" }
        if model.currentBoard != nil { return "Drag cards here from Clipboard" }
        return "Copy something — it will show up here"
    }
}

/// One tab at the top: icon or color dot, then the name. Lights up when a card hovers over it.
struct TabChip<Leading: View>: View {
    let title: String
    let isActive: Bool
    var isTargeted = false
    @ViewBuilder let leading: () -> Leading
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 7) {
            leading()
            Text(title).font(.system(size: 14, weight: .medium))
        }
        .padding(.horizontal, 12)
        .frame(height: 30)
        .background(isTargeted ? AnyShapeStyle(Color.accentColor.opacity(0.55)) : AnyShapeStyle(Color.primary.opacity(isActive ? 0.1 : (isHovered ? 0.05 : 0))), in: Capsule())
        .scaleEffect(isTargeted ? 1.08 : 1)
        .animation(.easeOut(duration: 0.12), value: isTargeted)
        .contentShape(Capsule())
        .onHover { isHovered = $0 }
    }
}

/// A board tab: click to open, drop cards on it, right-click to rename or delete.
struct BoardTab: View {
    let board: Board
    let model: ShelfModel
    @State private var isTargeted = false

    var body: some View {
        TabChip(title: board.name, isActive: model.currentBoard?.id == board.id, isTargeted: isTargeted) {
            Circle().fill(BoardStyle.color(board)).frame(width: 10, height: 10)
        }
        .onTapGesture { model.showBoard(board) }
        .dropDestination(for: CardDrag.self) { cards, _ in
            for card in cards { model.drop(clipID: card.id, on: board) }
            return !cards.isEmpty
        } isTargeted: { isTargeted = $0 }
        .contextMenu {
            Button("Rename") { model.naming = .rename(board) }
            Button("Delete Board", role: .destructive) { model.deleteBoard(board) }
        }
    }
}
