import XCTest
@testable import MoleHorizon

final class CleanDryRunParserTests: XCTestCase {
    func testStripANSISequences() {
        let raw = "\u{001B}[33m○\u{001B}[0m Chrome old versions · \u{001B}[33m748.4MB dry\u{001B}[0m"
        XCTAssertEqual(
            CleanDryRunParser.stripANSI(raw),
            "○ Chrome old versions · 748.4MB dry"
        )
    }

    func testParseBytesUnits() {
        XCTAssertEqual(CleanDryRunParser.parseBytes(from: "748.4MB dry"), 748_400_000)
        XCTAssertEqual(CleanDryRunParser.parseBytes(from: "4.33GB"), 4_330_000_000)
        XCTAssertEqual(CleanDryRunParser.parseBytes(from: "115KB dry"), 115_000)
        XCTAssertEqual(CleanDryRunParser.parseBytes(from: "would clean"), 0)
    }

    func testParseFullDryRunTranscript() {
        let lines = [
            "Dry Run Mode, Preview only, no deletions",
            "◎ System caches need sudo, run sudo -v && mo clean --dry-run for full preview",
            "⚙ Apple Silicon | Free space: 219.58GB",
            "⚙ Whitelist: 25 core patterns active",
            "➤ User essentials",
            "  ⠋ Scanning caches...\r  ⠙ Scanning User app cache...",
            "  ○ User app cache · 23 items, 1.2MB dry",
            "  ◎ Trash · skipped, grant Full Disk Access to your terminal",
            "➤ Browsers",
            "  ○ Chrome old versions · 1 dir, 748.4MB dry",
            "➤ Application Support",
            "  ○ Notion Service Worker, would clean 4.33GB, 0 protected",
            "➤ Large files",
            "  ⊙ Simulator data · 4.80GB · 13 simulators · ~/Library/Developer/CoreSimulator/Devices",
            "======================================================================",
            "Potential space: 6.64GB · 783 items",
            "Detailed file list: /Users/test/.config/mole/clean-list.txt",
        ]

        var parser = CleanDryRunParser()
        var items: [CleanDryRunItem] = []
        var progressCount = 0
        var finalSummary = CleanDryRunSummary()

        for line in lines {
            for event in parser.parseLine(line) {
                switch event {
                case .progress:
                    progressCount += 1
                case .item(let item):
                    items.append(item)
                case .summary(let summary):
                    finalSummary = summary
                default:
                    break
                }
            }
        }

        XCTAssertEqual(progressCount, 2)
        XCTAssertEqual(items.count, 5)

        XCTAssertEqual(items[0].section, "User essentials")
        XCTAssertEqual(items[0].title, "User app cache")
        XCTAssertEqual(items[0].itemCount, 23)
        XCTAssertEqual(items[0].sizeText, "1.2MB")
        XCTAssertEqual(items[0].kind, .reclaimable)
        XCTAssertTrue(items[0].isSelected)

        XCTAssertEqual(items[1].kind, .skipped)
        XCTAssertFalse(items[1].isSelected)

        XCTAssertEqual(items[2].section, "Browsers")
        XCTAssertEqual(items[2].estimatedBytes, 748_400_000)

        XCTAssertEqual(items[3].title, "Notion Service Worker")
        XCTAssertEqual(items[3].estimatedBytes, 4_330_000_000)

        XCTAssertEqual(items[4].kind, .largeFileInfo)
        XCTAssertEqual(items[4].itemCount, 13)
        XCTAssertFalse(items[4].isSelected)

        XCTAssertEqual(finalSummary.potentialSpaceText, "6.64GB")
        XCTAssertEqual(finalSummary.totalItemsCount, 783)
        XCTAssertEqual(finalSummary.detailedListPath, "/Users/test/.config/mole/clean-list.txt")
        XCTAssertEqual(finalSummary.freeSpaceText, "219.58GB")
        XCTAssertEqual(finalSummary.whitelistSummary, "Whitelist: 25 core patterns active")
        XCTAssertNotNil(finalSummary.sudoNotice)
    }
}
