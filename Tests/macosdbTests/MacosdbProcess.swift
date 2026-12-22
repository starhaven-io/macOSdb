import Foundation

/// Runs the built `macosdb` binary for CLI subprocess tests.
enum MacosdbProcess {
    struct ProcessResult {
        let exitCode: Int32
        let stdout: String
        let stderr: String
    }

    static func run(_ arguments: [String], file: String = #filePath) throws -> ProcessResult {
        let process = Process()
        process.executableURL = try findBinary(testSourcePath: file)
        process.arguments = arguments

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        try process.run()
        process.waitUntilExit()

        let stdout = String(data: stdoutPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        let stderr = String(data: stderrPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        return ProcessResult(exitCode: process.terminationStatus, stdout: stdout, stderr: stderr)
    }

    /// Locate the built `macosdb` binary by walking up from the test source file
    /// to the package root, then searching the build output directories for the
    /// most recently built copy under `.build/`.
    /// Swift Testing's runner loads the .xctest dynamically, so `Bundle.allBundles`
    /// doesn't reliably contain it the way it does under XCTest.
    private static func findBinary(testSourcePath: String) throws -> URL {
        var dir = URL(fileURLWithPath: testSourcePath).deletingLastPathComponent()
        while dir.path != "/" {
            let packageSwift = dir.appendingPathComponent("Package.swift")
            if FileManager.default.fileExists(atPath: packageSwift.path) {
                return try locateBinary(under: dir)
            }
            dir.deleteLastPathComponent()
        }
        fatalError("Could not find Package.swift walking up from \(testSourcePath)")
    }

    private static func locateBinary(under packageRoot: URL) throws -> URL {
        let searchRoots = [".build"]
            .map { packageRoot.appendingPathComponent($0) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }

        let candidates = searchRoots.flatMap { root -> [URL] in
            let subpaths = (try? FileManager.default.subpathsOfDirectory(atPath: root.path)) ?? []
            return subpaths
                .filter { $0.hasSuffix("/macosdb") || $0 == "macosdb" }
                .map { root.appendingPathComponent($0) }
                .filter { FileManager.default.isExecutableFile(atPath: $0.path) }
        }

        guard let binary = candidates.max(by: { lhs, rhs in
            let lhsDate = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let rhsDate = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            return lhsDate < rhsDate
        }) else {
            fatalError("Could not find a built macosdb binary under \(packageRoot.path) — build the package first")
        }
        return binary
    }
}

func runMacosdb(_ arguments: [String]) throws -> MacosdbProcess.ProcessResult {
    try MacosdbProcess.run(arguments)
}
