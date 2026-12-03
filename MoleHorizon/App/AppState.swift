import Foundation
import Observation

/// Top-level observable application state for Mole Horizon.
@MainActor
@Observable
public final class AppState {
    public enum VerificationSection: String, CaseIterable, Identifiable, Equatable, Sendable {
        case status
        case cleanDryRun

        public var id: String { rawValue }
    }

    public var detectionResult: MoleLocator.DetectionResult?
    public var selectedSection: VerificationSection = .status
    public var isCheckingCLI: Bool = false

    private let locator: MoleLocator

    public init(locator: MoleLocator = MoleLocator()) {
        self.locator = locator
    }

    public var executableURL: URL? {
        if case .found(let url, _) = detectionResult {
            return url
        }
        return nil
    }

    public var cliVersion: String {
        if case .found(_, let version) = detectionResult {
            return version
        }
        return "--"
    }

    public func detectCLI() async {
        isCheckingCLI = true
        defer { isCheckingCLI = false }
        detectionResult = await locator.detect()
    }
}
