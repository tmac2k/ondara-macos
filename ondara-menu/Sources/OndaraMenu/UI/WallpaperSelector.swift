import AppKit
import ImageIO
import OndaraMenuCore

/// A theme's wallpapers as large previews across the screen, one in the middle
/// and the rest in slices beside it, like Omarchy's. The arrow keys go through
/// them, ↩ uses the one in the middle, and esc goes back to the launcher. The
/// desktop is not touched until ↩.
final class WallpaperSelector {
    private let panel = LauncherPanel()
    private let view = WallpaperView()
    private var wallpapers: [Wallpaper] = []
    private var selected = 0
    private var themeName = ""
    private var onChoose: ((Wallpaper) -> Void)?
    private var onBack: (() -> Void)?

    /// Page Up and Page Down go this far.
    private static let page = 5
    /// Previews this far from the selected one are loaded; past `keep` they are dropped again.
    private static let radius = 9, keep = 14
    /// Previews decoded at the same time.
    private static let workers = 3

    private var images: [Int: CGImage] = [:]
    private var loading = Set<Int>()
    private var failed = Set<Int>()
    /// Bumped on every open and close, so a late preview never lands in another session.
    private var session = 0

    init() {
        panel.hasShadow = false
        panel.setAccessibilityTitle("Backgrounds")
        panel.contentView = view
        view.onClick = { [weak self] index in self?.clicked(index) }
    }

    var isOpen: Bool { panel.isVisible }

    func open(_ wallpapers: [Wallpaper], themeName: String, style: Style, keymap: KeyMap, on screen: NSScreen,
              onChoose: @escaping (Wallpaper) -> Void, onBack: @escaping () -> Void) {
        close()
        guard !wallpapers.isEmpty else { return }
        self.wallpapers = wallpapers
        self.themeName = themeName
        self.onChoose = onChoose
        self.onBack = onBack
        selected = wallpapers.firstIndex(where: \.isStart) ?? 0
        panel.keyHandler = { [weak self] event in self?.handleKey(event, keymap) ?? false }
        panel.onResignKey = { [weak self] in self?.close() }
        panel.setFrame(screen.frame, display: false)
        view.prepare(style: style, scale: screen.backingScaleFactor)
        update(animated: false)
        panel.orderFrontRegardless()
        panel.makeKey()
        panel.makeFirstResponder(view)
    }

    func close() {
        session += 1
        panel.onResignKey = nil
        panel.keyHandler = nil
        if panel.isVisible { panel.orderOut(nil) }
        view.clear()
        images = [:]
        loading = []
        failed = []
        wallpapers = []
        onChoose = nil
        onBack = nil
    }

    // MARK: Input

    /// The arrows, and whatever keys the launcher's own commands are bound to.
    private func handleKey(_ event: NSEvent, _ keymap: KeyMap) -> Bool {
        guard let chord = KeyChord(event: event) else { return true }
        let count = wallpapers.count
        switch chord {
        case KeyChord("left"), KeyChord("tab", .shift): select(Carousel.wrapping(count: count, at: selected, by: -1)); return true
        case KeyChord("right"), KeyChord("tab"): select(Carousel.wrapping(count: count, at: selected, by: 1)); return true
        case KeyChord("space"): choose(); return true
        case KeyChord("backspace"): back(); return true
        default: break
        }
        switch keymap.command(for: chord) {
        case .up, .back: select(Carousel.wrapping(count: count, at: selected, by: -1))
        case .down, .forward: select(Carousel.wrapping(count: count, at: selected, by: 1))
        case .pageUp: select(Carousel.clamped(count: count, at: selected, by: -Self.page))
        case .pageDown: select(Carousel.clamped(count: count, at: selected, by: Self.page))
        case .first: select(0)
        case .last: select(count - 1)
        case .enter: choose()
        case .close: back()
        default: break
        }
        return true
    }

    private func clicked(_ index: Int?) {
        guard let index else { close(); return }
        if index == selected { choose() } else { select(index) }
    }

    private func select(_ index: Int) {
        guard index != selected, wallpapers.indices.contains(index) else { return }
        selected = index
        update(animated: true)
    }

    private func choose() {
        guard wallpapers.indices.contains(selected) else { return }
        let wallpaper = wallpapers[selected], done = onChoose
        close()
        done?(wallpaper)
    }

    private func back() {
        let done = onBack
        close()
        done?()
    }

    // MARK: Previews

    private func update(animated: Bool) {
        let wallpaper = wallpapers[selected]
        view.show(count: wallpapers.count, selected: selected, images: images, title: wallpaper.title,
                  hint: "\(themeName) · \(selected + 1)/\(wallpapers.count)   ←→ browse   ↩ use   esc back", animated: animated)
        load()
    }

    /// Decodes the previews that are missing in the background, nearest to the selected one first.
    private func load() {
        images = images.filter { abs($0.key - selected) <= Self.keep }
        let session = self.session, pixels = view.previewPixels
        for index in Carousel.loadOrder(count: wallpapers.count, selected: selected, radius: Self.radius) {
            guard loading.count < Self.workers else { return }
            guard images[index] == nil, !loading.contains(index), !failed.contains(index) else { continue }
            loading.insert(index)
            let path = wallpapers[index].path
            Task.detached(priority: .userInitiated) { [weak self] in
                let preview = Preview.decode(path, maxPixels: pixels)
                await self?.loaded(index, preview, session: session)
            }
        }
    }

    private func loaded(_ index: Int, _ preview: Preview?, session: Int) {
        guard session == self.session else { return }
        loading.remove(index)
        if let preview {
            images[index] = preview.image
            view.setImage(preview.image, at: index)
        } else {
            failed.insert(index)
            Log.error("no preview of \(wallpapers[index].path)")
        }
        load()
    }

    nonisolated struct Preview: @unchecked Sendable {
        let image: CGImage

        /// A decoded copy no larger than `maxPixels` on its long side.
        static func decode(_ path: String, maxPixels: Int) -> Preview? {
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixels,
            ]
            guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
                  let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
            return Preview(image: image)
        }
    }
}

/// Draws the previews with one layer tree each, so moving between them animates.
final class WallpaperView: NSView {
    var onClick: ((Int?) -> Void)?
    private var style: Style?
    private var scale: CGFloat = 2
    private var tiles: [Int: WallpaperTile] = [:]
    private var slots: [Carousel.Slot] = []
    private let caption = ChromeView()
    private let title = NSTextField(labelWithString: "")
    private let hint = NSTextField(labelWithString: "")

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        for part in [caption, title, hint] as [NSView] { addSubview(part) }
        // The previews are sublayers of this view's own layer; the caption goes over them.
        caption.layer?.zPosition = 10
        title.wantsLayer = true
        title.layer?.zPosition = 11
        hint.wantsLayer = true
        hint.layer?.zPosition = 11
    }

    required init?(coder: NSCoder) { fatalError() }

    override var acceptsFirstResponder: Bool { true }

    private var center: (width: Double, height: Double) {
        Carousel.centerSize(width: Double(bounds.width), height: Double(bounds.height))
    }

    /// How large to decode previews: sharp in the middle of the screen, within reason.
    var previewPixels: Int { min(Int(center.width * Double(scale)), 1920) }

    func prepare(style: Style, scale: CGFloat) {
        self.style = style
        self.scale = scale
        caption.style = style
        caption.needsDisplay = true
        title.font = style.titleFont
        title.textColor = style.foreground
        hint.font = style.hintFont
        hint.textColor = style.hint
    }

    func clear() {
        for tile in tiles.values { tile.root.removeFromSuperlayer() }
        tiles = [:]
        slots = []
    }

    func show(count: Int, selected: Int, images: [Int: CGImage], title text: String, hint hintText: String, animated: Bool) {
        guard let style, let layer else { return }
        slots = Carousel.slots(count: count, selected: selected, width: Double(bounds.width), height: Double(bounds.height))
        let size = center
        let duration = animated ? style.animationDuration : 0
        CATransaction.begin()
        CATransaction.setAnimationDuration(duration)
        CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeOut))
        if duration == 0 { CATransaction.setDisableActions(true) }

        let shown = Set(slots.map(\.index))
        for (index, tile) in tiles where !shown.contains(index) {
            tile.root.removeFromSuperlayer()
            tiles[index] = nil
        }
        for slot in slots {
            let active = slot.index == selected
            if let tile = tiles[slot.index] {
                tile.place(slot, active: active, image: size, style: style, duration: duration)
            } else {
                // A preview that comes in at the edge appears in place.
                let tile = WallpaperTile(scale: scale, color: style.background)
                tile.setImage(images[slot.index])
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                tile.place(slot, active: active, image: size, style: style, duration: 0)
                layer.addSublayer(tile.root)
                CATransaction.commit()
                tiles[slot.index] = tile
            }
        }
        CATransaction.commit()

        title.stringValue = text
        hint.stringValue = hintText
        title.sizeToFit()
        hint.sizeToFit()
        let gap: CGFloat = 24, inset: CGFloat = 20
        let height = max(title.frame.height, hint.frame.height) + 22
        let width = title.frame.width + gap + hint.frame.width + 2 * inset
        let x = round(bounds.midX - width / 2)
        let y = round(bounds.midY - CGFloat(size.height) / 2 - 20 - height)
        caption.frame = NSRect(x: x, y: y, width: width, height: height)
        title.setFrameOrigin(NSPoint(x: x + inset, y: round(y + (height - title.frame.height) / 2)))
        hint.setFrameOrigin(NSPoint(x: title.frame.maxX + gap, y: round(y + (height - hint.frame.height) / 2)))
        setAccessibilityLabel("\(text), \(hintText)")
    }

    func setImage(_ image: CGImage, at index: Int) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        tiles[index]?.setImage(image)
        CATransaction.commit()
    }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        onClick?(Carousel.slot(in: slots, x: Double(p.x), y: Double(p.y))?.index)
    }

    /// Clicks on the caption's labels count as clicks on the view.
    override func hitTest(_ point: NSPoint) -> NSView? { super.hitTest(point) == nil ? nil : self }
}

/// One preview: the image cut to a slanted outline, and the outline's border.
private final class WallpaperTile {
    let root = CALayer()
    private let clip = CALayer()
    private let picture = CALayer()
    private let shade = CALayer()
    private let outline = CAShapeLayer()
    private let border = CAShapeLayer()

    init(scale: CGFloat, color: NSColor) {
        clip.backgroundColor = color.cgColor
        clip.mask = outline
        picture.contentsGravity = .resizeAspectFill
        picture.masksToBounds = true
        shade.backgroundColor = NSColor.black.cgColor
        clip.addSublayer(picture)
        clip.addSublayer(shade)
        root.addSublayer(clip)
        root.addSublayer(border)
        outline.fillColor = NSColor.black.cgColor
        border.fillColor = nil
        for layer in [root, clip, picture, shade, outline, border] { layer.contentsScale = scale }
    }

    func setImage(_ image: CGImage?) { picture.contents = image }

    /// Moves to a slot, within the caller's transaction.
    func place(_ slot: Carousel.Slot, active: Bool, image: (width: Double, height: Double), style: Style, duration: TimeInterval) {
        let box = CGRect(x: slot.x - slot.skew / 2, y: slot.y, width: slot.width + slot.skew, height: slot.height)
        let local = CGRect(origin: .zero, size: box.size)
        root.frame = box
        root.zPosition = active ? 1 : 0
        for layer in [clip, shade, outline, border] as [CALayer] { layer.frame = local }
        // Every slot shows the middle of the same picture; the slant's corners
        // reach past its sides, so the picture is a little larger than the slot.
        let zoom = (image.width + slot.skew) / image.width
        picture.bounds = CGRect(x: 0, y: 0, width: image.width * zoom, height: image.height * zoom)
        picture.position = CGPoint(x: local.midX, y: local.midY)
        shade.opacity = active ? 0 : 0.35

        // Same points in the same order for every slot, so one path turns into another.
        let path = CGMutablePath()
        path.addLines(between: [
            CGPoint(x: 0, y: 0), CGPoint(x: slot.width, y: 0),
            CGPoint(x: slot.width + slot.skew, y: slot.height), CGPoint(x: slot.skew, y: slot.height),
        ])
        path.closeSubpath()
        for layer in [outline, border] {
            // Unlike the frames, a shape's path only animates when asked to.
            if duration > 0 {
                let move = CABasicAnimation(keyPath: "path")
                move.fromValue = layer.presentation()?.path ?? layer.path
                move.toValue = path
                move.duration = duration
                move.timingFunction = CAMediaTimingFunction(name: .easeOut)
                layer.add(move, forKey: "path")
            }
            layer.path = path
        }
        border.strokeColor = (active ? style.border.first ?? style.accent : style.muted.withAlphaComponent(0.6)).cgColor
        border.lineWidth = active ? 4 : 1
    }
}
