import AppKit

/// A box in the top-right corner of the screen that says what background work
/// is doing while it runs (installs, wallpaper downloads, theme changes), like
/// Omarchy's notifications. Each piece of work has a line, keyed by id: a
/// spinner and a title, then its latest status. A finished line shows ✓ or ✕
/// for a few seconds; the box fades out once every line has gone. It never
/// takes focus or clicks.
final class StatusHUD {
    enum State { case running, done, failed }

    private struct Entry {
        let id: String
        var title: String
        var message: String
        var state: State
    }

    private let panel: NSPanel
    private let label = NSTextField(wrappingLabelWithString: "")
    private let chrome = ChromeView()
    private var entries: [Entry] = []
    private var expiry: [String: DispatchWorkItem] = [:]
    private var spinner: Timer?
    private var frame = 0
    private var style: Style?
    private static let frames = ["⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏"]

    init() {
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 380, height: 60), styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: true)
        panel.isFloatingPanel = true
        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        let content = NSView(frame: panel.contentRect(forFrameRect: panel.frame))
        chrome.frame = content.bounds
        chrome.autoresizingMask = [.width, .height]
        content.addSubview(chrome)
        label.maximumNumberOfLines = 0
        content.addSubview(label)
        panel.contentView = content
    }

    /// The box's content, for snapshots.
    var contentView: NSView? { panel.contentView }

    /// Whether work with this id is running now.
    func isRunning(_ id: String) -> Bool { entries.contains { $0.id == id && $0.state == .running } }

    /// Starts or updates a line.
    func update(_ id: String, title: String, message: String, style: Style) {
        expiry.removeValue(forKey: id)?.cancel()
        if let i = entries.firstIndex(where: { $0.id == id }) {
            let unchanged = entries[i].title == title && entries[i].message == message && entries[i].state == .running
            entries[i] = Entry(id: id, title: title, message: message, state: .running)
            if unchanged, panel.isVisible { return }
        } else {
            entries.append(Entry(id: id, title: title, message: message, state: .running))
        }
        redraw(style: style, announce: message)
    }

    /// Shows how a line's work ended, then lets it go after a few seconds.
    func finish(_ id: String, title: String? = nil, message: String, error: Bool, style: Style) {
        let entry = Entry(id: id, title: title ?? entries.first { $0.id == id }?.title ?? "", message: message, state: error ? .failed : .done)
        if let i = entries.firstIndex(where: { $0.id == id }) { entries[i] = entry } else { entries.append(entry) }
        expiry.removeValue(forKey: id)?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.remove(id) }
        expiry[id] = work
        DispatchQueue.main.asyncAfter(deadline: .now() + style.hudLinger * (error ? 1.5 : 1), execute: work)
        redraw(style: style, announce: message)
    }

    /// Drawn again in a new theme's colors, if it is showing.
    func restyle(_ style: Style) {
        guard panel.isVisible else { return }
        redraw(style: style, announce: nil)
    }

    private func remove(_ id: String) {
        expiry.removeValue(forKey: id)
        entries.removeAll { $0.id == id }
        guard let style else { return }
        if entries.isEmpty { hide(style: style) } else { redraw(style: style, announce: nil) }
    }

    private func redraw(style: Style, announce: String?) {
        self.style = style
        chrome.style = style
        chrome.needsDisplay = true
        label.attributedStringValue = text(style)
        let width = style.hudWidth, pad = style.hudPadding
        label.preferredMaxLayoutWidth = width - 2 * pad
        let size = label.fittingSize
        let height = ceil(size.height) + 2 * pad
        label.frame = NSRect(x: pad, y: pad, width: width - 2 * pad, height: ceil(size.height))
        let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        let visible = screen?.visibleFrame ?? .zero
        panel.setFrame(NSRect(x: visible.maxX - width - style.hudMargin, y: visible.maxY - height - style.hudTopMargin,
                              width: width, height: height), display: true)
        panel.alphaValue = 1
        panel.orderFrontRegardless()
        if let announce {
            NSAccessibility.post(element: label, notification: .announcementRequested,
                                 userInfo: [.announcement: announce, .priority: NSAccessibilityPriorityLevel.medium.rawValue])
        }
        let spinning = entries.contains { $0.state == .running } && !style.reduceMotion
        if spinning, spinner == nil {
            let timer = Timer(timeInterval: 0.08, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self, let style = self.style else { return }
                    self.frame = (self.frame + 1) % Self.frames.count
                    self.label.attributedStringValue = self.text(style)
                }
            }
            RunLoop.main.add(timer, forMode: .common)
            spinner = timer
        } else if !spinning {
            spinner?.invalidate()
            spinner = nil
        }
    }

    private func text(_ style: Style) -> NSAttributedString {
        let out = NSMutableAttributedString()
        let para = NSMutableParagraphStyle()
        para.lineBreakMode = .byWordWrapping
        para.paragraphSpacingBefore = 0
        let gap = NSMutableParagraphStyle()
        gap.setParagraphStyle(para)
        gap.paragraphSpacingBefore = style.hudLineGap
        for (n, entry) in entries.enumerated() {
            let (mark, color): (String, NSColor) = switch entry.state {
            case .running: (style.reduceMotion ? "…" : Self.frames[frame], style.accent)
            case .done: ("✓", style.accent)
            case .failed: ("✕", style.error)
            }
            if n > 0 { out.append(NSAttributedString(string: "\n")) }
            let head = n > 0 ? gap : para
            out.append(NSAttributedString(string: mark + "  ", attributes: [.font: style.hudTitleFont, .foregroundColor: color, .paragraphStyle: head]))
            out.append(NSAttributedString(string: entry.title, attributes: [.font: style.hudTitleFont, .foregroundColor: style.foreground, .paragraphStyle: head]))
            out.append(NSAttributedString(string: "\n" + entry.message, attributes: [
                .font: style.hudBodyFont, .foregroundColor: entry.state == .failed ? style.error : style.muted, .paragraphStyle: para,
            ]))
        }
        return out
    }

    private func hide(style: Style) {
        spinner?.invalidate()
        spinner = nil
        if style.reduceMotion {
            panel.orderOut(nil)
            return
        }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.25
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                // Something new may have started while it faded.
                guard let self, self.entries.isEmpty else { return }
                self.panel.orderOut(nil)
            }
        })
    }
}
