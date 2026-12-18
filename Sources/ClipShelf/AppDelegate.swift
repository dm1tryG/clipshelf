import AppKit
import Carbon.HIToolbox
import ClipKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var service: ClipboardService!
    private var watcher: PollingWatcher!
    private var panel: PanelController!
    private var hotKey: HotKey?
    private var statusItem: NSStatusItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        let support = ProcessInfo.processInfo.environment["CLIPSHELF_DATA"].map { URL(fileURLWithPath: $0) }
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("ClipShelf")
        try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)

        let repository: GRDBClipRepository
        do {
            repository = try GRDBClipRepository.open(at: support.appendingPathComponent("history.sqlite"))
        } catch {
            NSAlert(error: error).runModal()
            NSApp.terminate(nil)
            return
        }

        let imagesFolder = support.appendingPathComponent("images")
        let pasteboard = NSPasteboardAdapter(imagesFolder: imagesFolder)
        service = ClipboardService(
            repository: repository,
            writer: pasteboard,
            sourceApp: NSWorkspaceAdapter(),
            images: FileImageStore(folder: imagesFolder),
            paster: CGEventPaster()
        )
        try? service.cleanUp()
        let cache = DiskCache(folder: support.appendingPathComponent("cache"))
        Task.detached(priority: .background) { cache.trim(toBytes: 200 * 1024 * 1024) }

        watcher = PollingWatcher(pasteboard: pasteboard)
        watcher.start { [weak self] snapshot in
            try? self?.service.handle(snapshot)
        }

        let model = ShelfModel(service: service, media: MediaStore(cache: cache))
        panel = PanelController(model: model)
        model.onPaste = { [weak self] clips in self?.paste(clips) }
        model.onCopy = { [weak self] clips in
            self?.panel.hide()
            self?.service.copy(clips)
        }
        model.onClose = { [weak self] in self?.panel.hide() }

        hotKey = HotKey(keyCode: UInt32(kVK_ANSI_P), modifiers: UInt32(cmdKey | shiftKey)) { [weak self] in
            self?.panel.toggle()
        }
        setUpStatusItem()
        setUpEditMenu()

        DistributedNotificationCenter.default().addObserver(
            forName: .init("app.clipshelf.toggle"), object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.panel.toggle() }
        }

        if ProcessInfo.processInfo.environment["CLIPSHELF_DEMO"] != nil {
            DistributedNotificationCenter.default().addObserver(
                forName: .init("app.clipshelf.demo"), object: nil, queue: .main
            ) { [weak self] note in
                let command = note.object as? String ?? ""
                MainActor.assumeIsolated { self?.panel.runDemo(command) }
            }
        }

        _ = CGEventPaster.hasPermission(prompt: true)
    }

    private func paste(_ clips: [Clip]) {
        panel.hide()
        Task {
            try? await Task.sleep(for: .milliseconds(60))
            await service.paste(clips)
        }
    }

    /// Text fields get Cmd+A, Cmd+X, Cmd+Z and friends only through an Edit menu.
    /// The app has no menu bar of its own, so this menu is never seen, only used.
    private func setUpEditMenu() {
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        let redo = edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "z")
        redo.keyEquivalentModifierMask = [.command, .shift]
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        let editItem = NSMenuItem(title: "Edit", action: nil, keyEquivalent: "")
        editItem.submenu = edit
        let main = NSMenu()
        main.addItem(NSMenuItem(title: "ClipShelf", action: nil, keyEquivalent: ""))
        main.addItem(editItem)
        NSApp.mainMenu = main
    }

    private func setUpStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let icon = Lucide.image(.clipboard)
        icon.size = NSSize(width: 17, height: 17)
        statusItem.button?.image = icon

        let menu = NSMenu()
        menu.addItem(withTitle: "Show ClipShelf  ⇧⌘P", action: #selector(showPanel), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Clear History…", action: #selector(clearHistory), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit ClipShelf", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu
    }

    @objc private func showPanel() {
        panel.show()
    }

    @objc private func clearHistory() {
        let alert = NSAlert()
        alert.messageText = "Clear all clipboard history?"
        alert.informativeText = "This cannot be undone."
        alert.addButton(withTitle: "Clear")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate()
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        try? service.clearHistory()
    }
}
