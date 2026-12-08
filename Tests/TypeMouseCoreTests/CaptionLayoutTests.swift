import CoreGraphics
import XCTest

@testable import TypeMouseCore

final class CaptionLayoutTests: XCTestCase {
    func testLongCaptionStaysInsidePreviewAtDisplayEdge() throws {
        let preview = CGRect(x: 840, y: 0, width: 171, height: 102)
        let display = CGRect(x: 0, y: 0, width: 960, height: 540)
        let visible = preview.intersection(display).insetBy(dx: 6, dy: 6)
        let layout = try XCTUnwrap(
            Geometry.captionedBadge(
                badge: CGSize(width: 42, height: 36), caption: CGSize(width: 108, height: 44), in: visible))

        XCTAssertEqual(layout.badge, CGRect(x: 879, y: 8, width: 42, height: 36))
        XCTAssertEqual(layout.caption, CGRect(x: 846, y: 50, width: 108, height: 44))
    }

    func testPreviewTooShortForCaptionLeavesRoomForBadge() {
        XCTAssertNil(
            Geometry.captionedBadge(
                badge: CGSize(width: 42, height: 36), caption: CGSize(width: 108, height: 44),
                in: CGRect(x: 0, y: 0, width: 120, height: 80)))
    }
}
