import Foundation

/// Locates the locally installed `mo` (Mole CLI) executable without modifying the system.
public struct MoleLocator: Sendable {
    public static let defaultPreferredPaths: [String] = [
        "/opt/homebrew/bin/mo",
        "/usr/local/bin/mo",
    ]

    public enum DetectionResult: Equatable, Sendable {
        case found(executableURL: URL, version: String)
        case notFound(searchedPaths: [String])
    }

    public init() {}

    /// Detects `mo` in preferred Homebrew/local locations, falling back to `which mo`.
    public func detect(
        preferredPaths: [String] = MoleLocator.defaultPreferredPaths,
        whichExecutablePath: String = "/usr/bin/which"
    ) async -> DetectionResult {
        var searched = preferredPaths
        let fileManager = FileManager.default

        for path in preferredPaths where fileManager.isExecutableFile(atPath: path) {
            let url = URL(fileURLWithPath: path)
            let version = await readVersion(at: url)
            return .found(executableURL: url, version: version)
        }

        if let whichPath = await resolveViaWhich(whichExecutablePath: whichExecutablePath) {
            if !searched.contains(whichPath) {
                searched.append(whichPath)
            }
            if fileManager.isExecutableFile(atPath: whichPath) {
                let url = URL(fileURLWithPath: whichPath)
                let version = await readVersion(at: url)
                return .found(executableURL: url, version: version)
            }
        }

        return .notFound(searchedPaths: searched)
    }

    /// Extracts semantic version string from `mo --version` output.
    public static func parseVersion(from output: String) -> String {
        for rawLine in output.components(separatedBy: .newlines) {
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.lowercased().hasPrefix("mole version ") {
                let versionPart = trimmed.dropFirst("mole version ".count)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !versionPart.isEmpty {
                    return versionPart
                }
            }
        }
        return "unknown"
    }

    private func resolveViaWhich(whichExecutablePath: String) async -> String? {
        guard FileManager.default.isExecutableFile(atPath: whichExecutablePath) else {
            return nil
        }
        return await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: whichExecutablePath)
            process.arguments = ["mo"]
            var env = ProcessInfo.processInfo.environment
            let defaultPath = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
            if let existing = env["PATH"], !existing.isEmpty {
                env["PATH"] = "\(defaultPath):\(existing)"
            } else {
                env["PATH"] = defaultPath
            }
            process.environment = env
            process.standardInput = FileHandle.nullDevice

            let outPipe = Pipe()
            process.standardOutput = outPipe
            process.standardError = Pipe()

            process.terminationHandler = { finished in
                let data = outPipe.fileHandleForReading.readDataToEndOfFile()
                guard finished.terminationStatus == 0,
                      let text = String(data: data, encoding: .utf8)?
                        .trimmingCharacters(in: .whitespacesAndNewlines),
                      !text.isEmpty else {
                    continuation.resume(returning: nil)
                    return
                }
                let firstLine = text.components(separatedBy: .newlines).first?
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                continuation.resume(returning: firstLine?.isEmpty == false ? firstLine : nil)
            }

            do {
                try process.run()
            } catch {
                continuation.resume(returning: nil)
            }
        }
    }

    private func readVersion(at executableURL: URL) async -> String {
        await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = executableURL
            process.arguments = ["--version"]
            var env = ProcessInfo.processInfo.environment
            let defaultPath = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
            env["PATH"] = env["PATH"].map { "\(defaultPath):\($0)" } ?? defaultPath
            env["NO_COLOR"] = "1"
            process.environment = env
            process.standardInput = FileHandle.nullDevice

            let outPipe = Pipe()
            process.standardOutput = outPipe
            process.standardError = Pipe()

            process.terminationHandler = { _ in
                let data = outPipe.fileHandleForReading.readDataToEndOfFile()
                let output = String(data: data, encoding: .utf8) ?? ""
                continuation.resume(returning: Self.parseVersion(from: output))
            }

            do {
                try process.run()
            } catch {
                continuation.resume(returning: "unknown")
            }
        }
    }
}
