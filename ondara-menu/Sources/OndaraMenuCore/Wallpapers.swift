import Foundation

/// One of a theme's wallpapers, as `theme-bg-list` prints it.
public struct Wallpaper: Equatable, Sendable {
    public var path: String
    public var title: String
    /// The one showing now, or the one another theme starts on.
    public var isStart: Bool

    public init(path: String, title: String, isStart: Bool = false) {
        self.path = path; self.title = title; self.isStart = isStart
    }

    /// Reads `path<TAB>title<TAB>start` lines. Lines without an absolute path are left out.
    public static func parse(_ text: String) -> [Wallpaper] {
        text.split(separator: "\n").compactMap { line in
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard let path = fields.first, path.hasPrefix("/") else { return nil }
            let title = fields.count > 1 && !fields[1].isEmpty ? fields[1] : (path as NSString).lastPathComponent
            return Wallpaper(path: path, title: title, isStart: fields.count > 2 && fields[2] == "start")
        }
    }
}

/// Where the wallpaper selector's previews go: one large preview in the middle
/// of the screen, and the others as slanted slices on both sides of it.
/// Ondara for GNOME lays its selector out the same way (`carousel.ts`).
public enum Carousel {
    /// A parallelogram whose top edge leans right of its bottom edge.
    public struct Slot: Equatable, Sendable {
        public var index: Int
        /// The left edge at mid-height.
        public var x: Double
        public var y: Double
        public var width: Double
        public var height: Double
        /// How far the top edge sits to the right of the bottom one.
        public var skew: Double
    }

    /// The selected preview is at most this much of the screen.
    static let maxHeight = 0.62, maxWidth = 0.6, aspect = 16.0 / 9
    /// Of the selected preview's height: a slice's height and width, the gap, the slant.
    static let sliceHeight = 0.91, sliceWidth = 0.17, gap = 0.008, slant = 0.06

    public static func centerSize(width: Double, height: Double) -> (width: Double, height: Double) {
        let w = min(width * maxWidth, height * maxHeight * aspect).rounded()
        return (w, (w / aspect).rounded())
    }

    /// The previews that show on a screen, the selected one last.
    public static func slots(count: Int, selected: Int, width: Double, height: Double) -> [Slot] {
        guard selected >= 0, selected < count else { return [] }
        let center = centerSize(width: width, height: height)
        let gap = max(2, (center.height * Self.gap).rounded())
        let sliceH = (center.height * sliceHeight).rounded(), sliceW = (center.height * sliceWidth).rounded()
        let skew = (sliceH * slant).rounded()
        let left = ((width - center.width) / 2).rounded()
        let y = ((height - sliceH) / 2).rounded()

        var out: [Slot] = []
        var x = left - gap - sliceW
        var i = selected - 1
        while i >= 0, x + sliceW + skew / 2 > 0 {
            out.append(Slot(index: i, x: x, y: y, width: sliceW, height: sliceH, skew: skew))
            x -= sliceW + gap
            i -= 1
        }
        x = left + center.width + gap
        i = selected + 1
        while i < count, x - skew / 2 < width {
            out.append(Slot(index: i, x: x, y: y, width: sliceW, height: sliceH, skew: skew))
            x += sliceW + gap
            i += 1
        }
        out.append(Slot(index: selected, x: left, y: ((height - center.height) / 2).rounded(),
                        width: center.width, height: center.height, skew: (center.height * slant).rounded()))
        return out
    }

    /// The preview under a point, with y going up from the bottom of the screen.
    public static func slot(in slots: [Slot], x: Double, y: Double) -> Slot? {
        slots.last { s in
            guard y >= s.y, y <= s.y + s.height else { return false }
            let left = s.x + s.skew * ((y - s.y) / s.height - 0.5)
            return x >= left && x <= left + s.width
        }
    }

    /// One preview left or right, wrapping around at the ends.
    public static func wrapping(count: Int, at: Int, by delta: Int) -> Int {
        count > 0 ? (((at + delta) % count) + count) % count : 0
    }

    /// Several previews left or right, stopping at the ends.
    public static func clamped(count: Int, at: Int, by delta: Int) -> Int { max(0, min(count - 1, at + delta)) }

    /// Previews to load, nearest to the selected one first, at most `radius` away.
    public static func loadOrder(count: Int, selected: Int, radius: Int) -> [Int] {
        guard selected >= 0, selected < count else { return [] }
        var order = [selected]
        for d in 1...max(1, radius) {
            if selected + d < count { order.append(selected + d) }
            if selected - d >= 0 { order.append(selected - d) }
        }
        return order
    }
}
