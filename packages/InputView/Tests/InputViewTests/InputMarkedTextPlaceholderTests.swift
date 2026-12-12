import XCTest
import AppKit
@testable import InputView

final class InputMarkedTextPlaceholderTests: XCTestCase {
    private let unspecified = NSMakeRange(NSNotFound, 0)

    private func makeInput() -> (ChatInputTextView, NSWindow) {
        let window = NSWindow(contentRect: NSMakeRect(0, 0, 300, 80), styleMask: [.titled], backing: .buffered, defer: false)
        let input = ChatInputTextView(frame: NSMakeRect(0, 0, 300, 80))
        window.contentView?.addSubview(input)
        input.placeholderString = NSAttributedString(string: "Write a message...")
        return (input, window)
    }

    func testComposingHidesThePlaceholder() {
        let (input, window) = makeInput()
        XCTAssertNotNil(input.placeholder)

        input.textView.setMarkedText("c", selectedRange: NSMakeRange(1, 0), replacementRange: unspecified)
        XCTAssertNil(input.placeholder)

        input.textView.setMarkedText("ce shi", selectedRange: NSMakeRange(6, 0), replacementRange: unspecified)
        XCTAssertNil(input.placeholder)
        withExtendedLifetime(window) {}
    }

    func testCancellingCompositionShowsThePlaceholderAgain() {
        let (input, window) = makeInput()

        input.textView.setMarkedText("ce", selectedRange: NSMakeRange(2, 0), replacementRange: unspecified)
        input.textView.setMarkedText("", selectedRange: NSMakeRange(0, 0), replacementRange: unspecified)
        XCTAssertEqual(input.textView.string, "")
        XCTAssertNotNil(input.placeholder)
        withExtendedLifetime(window) {}
    }

    func testCommittingCompositionKeepsThePlaceholderHidden() {
        let (input, window) = makeInput()

        input.textView.setMarkedText("ce shi", selectedRange: NSMakeRange(6, 0), replacementRange: unspecified)
        input.textView.insertText("测试", replacementRange: unspecified)
        XCTAssertEqual(input.textView.string, "测试")
        XCTAssertNil(input.placeholder)
        withExtendedLifetime(window) {}
    }
}
