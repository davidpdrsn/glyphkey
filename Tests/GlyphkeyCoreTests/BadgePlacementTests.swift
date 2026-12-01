import CoreGraphics
import GlyphkeyCore
import Testing

private let size = CGSize(width: 30, height: 24)
private let screen = CGRect(x: 0, y: 0, width: 1512, height: 949)

@Suite struct BadgePlacementTests {
    @Test func goesUnderTheCaretLine() {
        let line = CGRect(x: 200, y: 500, width: 0, height: 28)
        #expect(BadgePlacement.origin(for: .below(line), size: size, screen: screen) == CGPoint(x: 200, y: 472))
    }

    @Test func goesAboveTheLineAtTheBottomOfTheScreen() {
        let line = CGRect(x: 200, y: 10, width: 0, height: 28)
        #expect(BadgePlacement.origin(for: .below(line), size: size, screen: screen) == CGPoint(x: 200, y: 42))
    }

    /// An app without text accessibility reports only its window, here one that fills the
    /// screen. The badge used to go under the window, off the screen.
    @Test func goesInsideTheBottomOfAWindow() {
        let window = CGRect(x: 0, y: 0, width: 1512, height: 949)
        #expect(BadgePlacement.origin(for: .window(window), size: size, screen: screen) == CGPoint(x: 741, y: 16))
    }

    @Test func staysOnTheScreen() {
        let line = CGRect(x: 1500, y: 500, width: 0, height: 28)
        #expect(BadgePlacement.origin(for: .below(line), size: size, screen: screen).x == 1482)
        #expect(BadgePlacement.origin(for: .mouse(CGPoint(x: 5, y: 5)), size: size, screen: screen) == CGPoint(x: 17, y: 0))
    }
}
