import Testing
@testable import OndaraMenuCore

/// The wallpaper selector's list, layout, and movement.
@Suite struct WallpaperTests {
    @Test func readsThemeBgList() {
        let list = Wallpaper.parse("/a/1-sea.jpg\tSea\t\n/a/2 b.png\tTwo B\tstart\nnot a path\tX\t\n/a/plain.png\n")
        #expect(list == [
            Wallpaper(path: "/a/1-sea.jpg", title: "Sea"),
            Wallpaper(path: "/a/2 b.png", title: "Two B", isStart: true),
            Wallpaper(path: "/a/plain.png", title: "plain.png"),
        ])
        #expect(Wallpaper.parse("").isEmpty)
    }

    @Test func centersTheSelectedPreviewAndDrawsItLast() {
        for (w, h) in [(1920.0, 1080.0), (2560.0, 1080.0), (1470.0, 956.0), (1080.0, 1920.0)] {
            let slots = Carousel.slots(count: 12, selected: 5, width: w, height: h)
            let center = slots.last!
            #expect(center.index == 5)
            #expect(abs(center.x * 2 + center.width - w) <= 1)
            #expect(center.width < w * 0.65 && center.height < h * 0.65)
        }
    }

    @Test func slicesStayInOrderWithoutOverlap() {
        let slots = Carousel.slots(count: 40, selected: 20, width: 1920, height: 1080).sorted { $0.index < $1.index }
        #expect(slots.count > 5)
        for (a, b) in zip(slots, slots.dropFirst()) {
            #expect(b.index == a.index + 1)
            #expect(b.x > a.x + a.width)
        }
    }

    @Test func endsHaveNothingBeyondThem() {
        #expect(Carousel.slots(count: 3, selected: 0, width: 1920, height: 1080).map(\.index) == [1, 2, 0])
        #expect(Carousel.slots(count: 0, selected: 0, width: 1920, height: 1080).isEmpty)
    }

    @Test func findsThePreviewUnderThePointer() {
        let slots = Carousel.slots(count: 5, selected: 2, width: 1920, height: 1080)
        let center = slots.last!
        #expect(Carousel.slot(in: slots, x: 960, y: 540)?.index == 2)
        // The slant: just inside the left edge is inside at the bottom, outside at the top.
        #expect(Carousel.slot(in: [center], x: center.x + 2, y: center.y + 1)?.index == 2)
        #expect(Carousel.slot(in: [center], x: center.x + 2, y: center.y + center.height - 1) == nil)
        #expect(Carousel.slot(in: slots, x: 960, y: 5) == nil)
    }

    @Test func movesAndLoadsNearestFirst() {
        #expect(Carousel.wrapping(count: 4, at: 3, by: 1) == 0)
        #expect(Carousel.wrapping(count: 4, at: 0, by: -1) == 3)
        #expect(Carousel.clamped(count: 4, at: 1, by: 5) == 3)
        #expect(Carousel.clamped(count: 4, at: 1, by: -5) == 0)
        #expect(Carousel.loadOrder(count: 10, selected: 4, radius: 2) == [4, 5, 3, 6, 2])
        #expect(Carousel.loadOrder(count: 0, selected: 0, radius: 9).isEmpty)
    }
}
