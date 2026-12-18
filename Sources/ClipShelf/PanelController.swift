import AppKit
import SwiftUI

/// A panel that can take keyboard input without making our app active,
/// so the app the user works in stays in front and gets the Cmd+V.
final class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class PanelController: NSObject, NSWindowDelegate {
    private let panel: KeyPanel
    private let model: ShelfModel
    private var keyMonitor: Any?
    private let height: CGFloat = 336
    private let margin: CGFloat = 10
    private let cornerRadius: CGFloat = 26

    init(model: ShelfModel) {
        self.model = model
        panel = KeyPanel(
            contentRect: .zero,
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )
        super.init()
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.delegate = self

        let host = NSHostingView(rootView: ShelfView(model: model))
        panel.contentView = Self.makeBackground(content: host, radius: cornerRadius)
    }

    /// Liquid Glass on macOS 26+, a rounded blur before that.
    private static func makeBackground(content: NSView, radius: CGFloat) -> NSView {
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.cornerRadius = radius
            glass.contentView = content
            return clipped(glass, radius: radius)
        }
        let blur = NSVisualEffectView()
        blur.material = .hudWindow
        blur.blendingMode = .behindWindow
        blur.state = .active
        blur.maskImage = roundedMask(radius: radius)
        content.translatesAutoresizingMaskIntoConstraints = false
        blur.addSubview(content)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: blur.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: blur.trailingAnchor),
            content.topAnchor.constraint(equalTo: blur.topAnchor),
            content.bottomAnchor.constraint(equalTo: blur.bottomAnchor),
        ])
        return blur
    }

    /// Cuts everything inside to the rounded shape, so no square corner shows behind the glass.
    private static func clipped(_ view: NSView, radius: CGFloat) -> NSView {
        let container = NSView()
        container.wantsLayer = true
        container.layer?.cornerRadius = radius
        container.layer?.cornerCurve = .continuous
        container.layer?.masksToBounds = true
        container.layer?.backgroundColor = .clear
        view.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(view)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            view.topAnchor.constraint(equalTo: container.topAnchor),
            view.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        return container
    }

    /// A stretchable rounded rectangle; the blur is cut to this shape.
    private static func roundedMask(radius: CGFloat) -> NSImage {
        let side = radius * 2 + 1
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }

    func toggle() {
        panel.isVisible ? hide() : show()
    }

    func show() {
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main else { return }
        let area = screen.frame
        let target = NSRect(x: area.minX + margin, y: area.minY + margin, width: area.width - margin * 2, height: height)

        model.prepareForShow()
        panel.setFrame(target.offsetBy(dx: 0, dy: -height - margin), display: false)
        panel.makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.18
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(target, display: true)
        }
        installKeyMonitor()
    }

    func hide() {
        removeKeyMonitor()
        panel.orderOut(nil)
        model.media.trimMemory()
    }

    /// Scripted steps for recording demos. Only on when the app starts with CLIPSHELF_DEMO set.
    func runDemo(_ command: String) {
        switch command {
        case "show": show()
        case "hide": hide()
        case "right": model.move(1)
        case "left": model.move(-1)
        case "extend": model.move(1, extend: true)
        case "paste": model.pasteSelected()
        case "clipboard": model.showBoard(nil)
        case "reload": try? model.service.reload()
        default:
            if command.hasPrefix("query:") {
                model.query = String(command.dropFirst(6))
            } else if command.hasPrefix("board:") {
                let name = command.dropFirst(6)
                model.showBoard(model.service.boards.first { $0.name == name })
            } else if command.hasPrefix("add:") {
                let name = command.dropFirst(4)
                if let board = model.service.boards.first(where: { $0.name == name }), let clip = model.selectedClips.first {
                    model.drop(clipID: clip.id, on: board)
                }
            }
        }
    }

    func windowDidResignKey(_ notification: Notification) {
        hide()
    }

    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let keyCode = event.keyCode
            let command = event.modifierFlags.contains(.command)
            let shift = event.modifierFlags.contains(.shift)
            let characters = event.charactersIgnoringModifiers
            let handled = MainActor.assumeIsolated {
                self?.handle(keyCode: keyCode, command: command, shift: shift, characters: characters) ?? false
            }
            return handled ? nil : event
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
    }

    /// Returns true when the key was ours; other keys go to the search field.
    private func handle(keyCode: UInt16, command: Bool, shift: Bool, characters: String?) -> Bool {
        if model.naming != nil {
            guard keyCode == 53 else { return false }
            model.naming = nil
            model.focusRequest += 1
            return true
        }
        switch Int(keyCode) {
        case 123 where command: model.switchTab(-1); return true
        case 124 where command: model.switchTab(1); return true
        case 53: model.onClose(); return true
        case 123: model.move(-1, extend: shift); return true
        case 124: model.move(1, extend: shift); return true
        case 36, 76: model.pasteSelected(); return true
        case 9 where command: model.pasteSelected(); return true
        case 8 where command: model.copySelected(); return true
        case 51 where command: model.deleteSelected(); return true
        default: break
        }
        if command, let digit = characters.flatMap(Int.init), (1...9).contains(digit) {
            model.paste(at: digit - 1)
            return true
        }
        return false
    }
}
