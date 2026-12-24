// SPDX-FileCopyrightText: 2026 Luogu-Gavinzhou
// SPDX-License-Identifier: MIT

import AppKit
import XCTest
@testable import ChatFloat

final class GestureTests: XCTestCase {
    func testClickToleratesThreePointsOfMovement() {
        var drag = WindowDrag(startPointer: NSPoint(x: 30, y: 30), startOrigin: .zero)
        XCTAssertNil(drag.origin(at: NSPoint(x: 32, y: 31)))
        XCTAssertNil(drag.origin(at: NSPoint(x: 30, y: 27)))
        XCTAssertFalse(drag.didDrag)
    }

    func testReturningToClickPositionStillCountsAsDragging() {
        var drag = WindowDrag(startPointer: .zero, startOrigin: NSPoint(x: 12, y: 10))
        XCTAssertEqual(drag.origin(at: NSPoint(x: -4, y: 5)), NSPoint(x: 8, y: 15))
        XCTAssertEqual(drag.origin(at: .zero), NSPoint(x: 12, y: 10))
        XCTAssertTrue(drag.didDrag)
    }

    func testScreenMovementPreservesGrabOffsetAcrossDisplays() {
        var drag = WindowDrag(startPointer: NSPoint(x: 50, y: 20), startOrigin: NSPoint(x: 40, y: 8))
        XCTAssertEqual(drag.origin(at: NSPoint(x: 20, y: 50)), NSPoint(x: 10, y: 38))
        XCTAssertEqual(drag.origin(at: NSPoint(x: -20, y: -10)), NSPoint(x: -30, y: -22))
    }
}
