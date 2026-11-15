import Foundation

/// Loads API keys from the project's `.env` file (or process environment).
enum EnvLoader {
    private static let cachedValues: [String: String] = loadEnv()

    static var openAIKey: String? {
        value(for: "OPENAI_API_KEY")
    }

    static var googleAPIKey: String? {
        value(for: "GOOGLE_API_KEY") ?? value(for: "GEMINI_API_KEY")
    }

    static func value(for key: String) -> String? {
        if let envValue = ProcessInfo.processInfo.environment[key], !envValue.isEmpty {
            return envValue
        }
        return cachedValues[key]
    }

    private static func loadEnv() -> [String: String] {
        var result: [String: String] = [:]
        guard let contents = readEnvFileContents() else {
            return result
        }

        for rawLine in contents.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if line.isEmpty || line.hasPrefix("#") { continue }
            guard let equalsIndex = line.firstIndex(of: "=") else { continue }

            let key = line[..<equalsIndex].trimmingCharacters(in: .whitespacesAndNewlines)
            var value = line[line.index(after: equalsIndex)...].trimmingCharacters(in: .whitespacesAndNewlines)

            if (value.hasPrefix("\"") && value.hasSuffix("\"")) ||
               (value.hasPrefix("'") && value.hasSuffix("'")) {
                value = String(value.dropFirst().dropLast())
            }

            if !key.isEmpty && !value.isEmpty {
                result[key] = value
            }
        }
        return result
    }

    private static func readEnvFileContents() -> String? {
        // 1. Check main app bundle (.env copied as resource)
        if let bundleURL = Bundle.main.url(forResource: ".env", withExtension: nil),
           let content = try? String(contentsOf: bundleURL, encoding: .utf8) {
            return content
        }
        if let bundleURL = Bundle.main.url(forResource: "env", withExtension: nil),
           let content = try? String(contentsOf: bundleURL, encoding: .utf8) {
            return content
        }

        // 2. Fallback for Xcode Previews / Simulator reading directly from source tree
        #if DEBUG
        let currentFileURL = URL(fileURLWithPath: #filePath)
        let sproutDir = currentFileURL.deletingLastPathComponent().deletingLastPathComponent()
        let localEnvURL = sproutDir.appendingPathComponent(".env")
        if let content = try? String(contentsOf: localEnvURL, encoding: .utf8) {
            return content
        }
        #endif

        return nil
    }
}
