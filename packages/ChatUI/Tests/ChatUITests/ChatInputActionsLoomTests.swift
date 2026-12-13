import AppKit
import XCTest
@testable import ChatUI

final class ChatInputActionsLoomTests: XCTestCase {
    func testFieldButtonsLayoutMatchesTheLegacyActionsView() {
        let size = NSMakeSize(300, 52)
        let result = ChatInputActionsShared.layout(size: size, entertainmentWidth: 28, extras: [(28, true), (24, false), (22, false), (20, true)])
        XCTAssertEqual(result.entertainment, NSMakeRect(272, 21, 28, 28))
        XCTAssertEqual(result.extras[0], NSMakeRect(244, 21, 28, 28))
        XCTAssertEqual(result.extras[1], NSMakeRect(244, 23, 28, 24))
        XCTAssertEqual(result.extras[2], NSMakeRect(216, 24, 28, 22))
        XCTAssertEqual(result.extras[3], NSMakeRect(188, 25, 28, 20))
    }

    func testAssistantTighteningPullsTheExtrasIntoTheEntertainmentSlot() {
        let result = ChatInputActionsShared.layout(size: NSMakeSize(200, 34), entertainmentWidth: -ChatInputActionsShared.assistantTightening, extras: [(28, false)])
        XCTAssertEqual(result.extras[0], NSMakeRect(180, 3, 28, 28))
        XCTAssertEqual(ChatInputActionsShared.visibleWidth(entertainmentWidth: -8, shown: 1), 20)
        XCTAssertEqual(ChatInputActionsShared.visibleWidth(entertainmentWidth: -8, shown: 0), 0)
        XCTAssertEqual(ChatInputActionsShared.visibleWidth(entertainmentWidth: 28, shown: 2), 84)
    }

    func testBotMenuPillAndContentMatchTheLegacyMenuView() {
        XCTAssertEqual(ChatInputBotMenuShared.desiredWidth(compact: false, title: nil), 52)
        XCTAssertEqual(ChatInputBotMenuShared.desiredWidth(compact: true, title: 70), 32)
        XCTAssertEqual(ChatInputBotMenuShared.desiredWidth(compact: false, title: 70), 129)

        XCTAssertEqual(ChatInputBotMenuShared.pill(size: NSMakeSize(52, 32), compact: false, title: nil), NSMakeRect(20, 0, 32, 32))
        XCTAssertEqual(ChatInputBotMenuShared.pill(size: NSMakeSize(129, 32), compact: false, title: 70), NSMakeRect(17, 0, 112, 32))
        XCTAssertEqual(ChatInputBotMenuShared.pill(size: NSMakeSize(129, 32), compact: true, title: nil), NSMakeRect(97, 0, 32, 32))

        let commands = ChatInputBotMenuShared.content(pill: NSMakeSize(32, 32), title: nil)
        XCTAssertEqual(commands.fill, NSMakeRect(3, 3, 26, 26))
        XCTAssertEqual(commands.lottie, NSMakeRect(5, 5, 22, 22))

        let web = ChatInputBotMenuShared.content(pill: NSMakeSize(112, 32), title: NSMakeSize(70, 17))
        XCTAssertEqual(web.fill, NSMakeRect(3, 3, 106, 26))
        XCTAssertEqual(web.lottie, NSMakeRect(5, 5, 22, 22))
        XCTAssertEqual(web.title, NSMakePoint(30, 7))
    }
}
