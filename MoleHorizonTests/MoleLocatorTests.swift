import XCTest
@testable import MoleHorizon

final class MoleLocatorTests: XCTestCase {
    func testParseVersionFromStandardOutput() {
        let output = """

        Mole version 1.75.0
        macOS: 27.2.1
        Architecture: arm64
        """
        XCTAssertEqual(MoleLocator.parseVersion(from: output), "1.75.0")
    }

    func testParseVersionFallbackWhenMissing() {
        XCTAssertEqual(MoleLocator.parseVersion(from: "unexpected output"), "unknown")
    }

    func testDetectReturnsNotFoundWhenNoPathsExist() async {
        let locator = MoleLocator()
        let missingPaths = [
            "/tmp/mole_horizon_nonexistent_1/mo",
            "/tmp/mole_horizon_nonexistent_2/mo",
        ]
        let result = await locator.detect(
            preferredPaths: missingPaths,
            whichExecutablePath: "/tmp/mole_horizon_nonexistent_which"
        )
        XCTAssertEqual(result, .notFound(searchedPaths: missingPaths))
    }

    func testDetectFindsExecutableScriptAndReadsVersion() async throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("MoleLocatorTest-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let mockBinary = tempDir.appendingPathComponent("mo")
        let script = """
        #!/bin/sh
        echo "Mole version 1.99.0"
        """
        try script.write(to: mockBinary, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes(
            [.posixPermissions: 0o755],
            ofItemAtPath: mockBinary.path
        )

        let locator = MoleLocator()
        let result = await locator.detect(
            preferredPaths: [mockBinary.path],
            whichExecutablePath: "/tmp/mole_horizon_nonexistent_which"
        )
        XCTAssertEqual(result, .found(executableURL: mockBinary, version: "1.99.0"))
    }
}
