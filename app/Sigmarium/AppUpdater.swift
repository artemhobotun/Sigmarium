import AppKit
import Foundation

@MainActor
final class AppUpdater: ObservableObject {
    private struct Release: Decodable {
        let tag_name: String
        let draft: Bool
        let prerelease: Bool
    }

    private struct Commit: Decodable {
        let sha: String
    }

    private enum UpdateError: LocalizedError {
        case invalidRelease
        case missingUpdater
        case buildFailed

        var errorDescription: String? {
            switch self {
            case .invalidRelease: return "GitHub не вернул данные о стабильном релизе."
            case .missingUpdater: return "Не удалось найти установщик Sigmarium."
            case .buildFailed: return "Не удалось собрать обновление. Текущая версия сохранена."
            }
        }
    }

    private static let endpoint = URL(string: "https://api.github.com/repos/artemhobotun/Sigmarium")!
    private var lastCheck: Date?
    private var releaseTag: String?
    private var messageExpiry: Task<Void, Never>?

    @Published private(set) var availableVersion: String?
    @Published private(set) var isChecking = false
    @Published private(set) var isInstalling = false
    @Published private(set) var message: String?

    func restoreInstallMessage() {
        let notice = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Sigmarium/update-failed")
        guard FileManager.default.fileExists(atPath: notice.path) else { return }
        try? FileManager.default.removeItem(at: notice)
        message = "Не удалось завершить обновление. Запущена установленная версия."
    }

    func checkIfDue() async {
        if let lastCheck, Date().timeIntervalSince(lastCheck) < 86_400 { return }
        await check(showResult: false)
    }

    func check(showResult: Bool) async {
        guard !isChecking, !isInstalling else { return }
        isChecking = true
        lastCheck = Date()
        if showResult {
            messageExpiry?.cancel()
            message = nil
        }
        defer { isChecking = false }
        do {
            let release: Release = try await request("releases/latest")
            let version = String(release.tag_name.dropFirst())
            guard !release.draft, !release.prerelease, release.tag_name.hasPrefix("v"),
                  let released = Self.versionParts(version),
                  let current = Self.versionParts(installedVersion) else {
                throw UpdateError.invalidRelease
            }
            if current.lexicographicallyPrecedes(released) {
                availableVersion = version
                releaseTag = release.tag_name
            } else {
                releaseTag = nil
                availableVersion = nil
                if showResult { showCurrentVersionMessage() }
            }
        } catch {
            if showResult { message = "Не удалось проверить обновления. Попробуйте ещё раз." }
        }
    }

    func install() async {
        guard !isInstalling, !isChecking, let tag = releaseTag, let version = availableVersion else { return }
        isInstalling = true
        messageExpiry?.cancel()
        message = "Скачиваю и собираю обновление…"
        let app = Bundle.main.bundleURL
        let stage = app.deletingLastPathComponent().appendingPathComponent(".ai-pulse-update-\(UUID())")
        var handedOff = false
        defer {
            if !handedOff {
                isInstalling = false
                try? FileManager.default.removeItem(at: stage)
            }
        }
        do {
            let commit: Commit = try await request("commits/" + tag)
            guard let helper = Bundle.main.url(forResource: "update", withExtension: nil, subdirectory: "bin") else {
                throw UpdateError.missingUpdater
            }
            let manager = FileManager.default
            try manager.createDirectory(at: stage, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
            let stagedHelper = stage.appendingPathComponent("update")
            try manager.copyItem(at: helper, to: stagedHelper)
            let log = stage.appendingPathComponent("update.log")
            try Data().write(to: log)
            let output = try FileHandle(forWritingTo: log)
            defer { try? output.close() }

            let build = Self.process(helper: stagedHelper, arguments: ["prepare", tag, commit.sha, stage.path], output: output)
            let result: Int32 = try await withCheckedThrowingContinuation { continuation in
                build.terminationHandler = { continuation.resume(returning: $0.terminationStatus) }
                do { try build.run() } catch { continuation.resume(throwing: error) }
            }
            guard result == 0 else {
                let directory = manager.urls(for: .libraryDirectory, in: .userDomainMask)[0]
                    .appendingPathComponent("Logs/Sigmarium", isDirectory: true)
                try? manager.createDirectory(at: directory, withIntermediateDirectories: true)
                let failureLog = directory.appendingPathComponent("update-\(UUID()).log")
                try? manager.copyItem(at: log, to: failureLog)
                throw UpdateError.buildFailed
            }
            let apply = Self.process(helper: stagedHelper, arguments: [
                "install", app.path, stage.path, String(ProcessInfo.processInfo.processIdentifier), installedVersion, version
            ], output: output)
            try apply.run()
            handedOff = true
            NSApplication.shared.terminate(nil)
        } catch {
            message = (error as? UpdateError)?.errorDescription
                ?? "Не удалось подготовить обновление. Текущая версия сохранена."
        }
    }

    private func showCurrentVersionMessage() {
        messageExpiry?.cancel()
        message = "Установлена последняя версия."
        messageExpiry = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(4)) } catch { return }
            self?.message = nil
        }
    }

    private var installedVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    private static func versionParts(_ value: String) -> [Int]? {
        let parts = value.split(separator: ".", omittingEmptySubsequences: false)
        let numbers = parts.compactMap { Int($0) }
        guard (3...4).contains(parts.count), numbers.count == parts.count, numbers.allSatisfy({ $0 >= 0 }),
              numbers.map({ String($0) }).joined(separator: ".") == value else { return nil }
        return numbers.count == 3 ? numbers + [0] : numbers
    }

    private func request<T: Decodable>(_ path: String) async throws -> T {
        let url = path.split(separator: "/").reduce(Self.endpoint) { $0.appendingPathComponent(String($1)) }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw UpdateError.invalidRelease }
        return try JSONDecoder().decode(T.self, from: data)
    }

    private static func process(helper: URL, arguments: [String], output: FileHandle) -> Process {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        process.arguments = [helper.path] + arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = output
        return process
    }
}
