import Foundation
#if os(macOS)
import AppKit
#elseif os(iOS)
import UIKit
#endif

public enum AppVersion {
    public static let githubRepo = "jingChen55/grok-bot"
    public static let releasesPageUrl = "https://github.com/\(githubRepo)/releases"
    public static let latestApiUrl = "https://api.github.com/repos/\(githubRepo)/releases/latest"
    public static let sideStoreSourceUrl = "https://raw.githubusercontent.com/\(githubRepo)/main/altstore-source.json"

    public static var current: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String)
            .flatMap { $0.isEmpty ? nil : $0 } ?? "1.0.0"
    }
}

public struct AppReleaseInfo: Equatable, Sendable {
    public let tag: String
    public let version: String
    public let title: String
    public let notes: String
    public let htmlUrl: String
    public let publishedAt: String
    public let macOSZipUrl: String?
    public let iOSIpaUrl: String?
    public let androidApkUrl: String?

    public init(
        tag: String,
        version: String,
        title: String,
        notes: String,
        htmlUrl: String,
        publishedAt: String,
        macOSZipUrl: String?,
        iOSIpaUrl: String? = nil,
        androidApkUrl: String?
    ) {
        self.tag = tag
        self.version = version
        self.title = title
        self.notes = notes
        self.htmlUrl = htmlUrl
        self.publishedAt = publishedAt
        self.macOSZipUrl = macOSZipUrl
        self.iOSIpaUrl = iOSIpaUrl
        self.androidApkUrl = androidApkUrl
    }
}

public enum AppUpdateState: Equatable, Sendable {
    case idle
    case checking
    case upToDate(current: String, latestTag: String)
    case available(AppReleaseInfo)
    case installing(String)
    case failed(String)

    public var availableRelease: AppReleaseInfo? {
        if case .available(let info) = self { return info }
        return nil
    }
}

private struct GHAssetDTO: Decodable {
    let name: String
    let browser_download_url: String
}

private struct GHReleaseDTO: Decodable {
    let tag_name: String
    let name: String?
    let body: String?
    let html_url: String
    let published_at: String?
    let assets: [GHAssetDTO]?
}

public enum AppUpdateManager {

    /// Compare semantic versions (e.g. "v1.2.0" > "1.0.0").
    public static func isNewerVersion(remote: String, current: String) -> Bool {
        func parts(_ raw: String) -> [Int] {
            let clean = raw
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "^[vV]", with: "", options: .regularExpression)
                .components(separatedBy: "-").first ?? "0"
            return clean.split(separator: ".").map { Int($0) ?? 0 }
        }
        let r = parts(remote)
        let c = parts(current)
        let n = max(r.count, c.count)
        for i in 0..<n {
            let rv = i < r.count ? r[i] : 0
            let cv = i < c.count ? c[i] : 0
            if rv != cv { return rv > cv }
        }
        return false
    }

    public static func fetchLatestRelease(repo: String = AppVersion.githubRepo) async throws -> AppReleaseInfo? {
        guard let url = URL(string: "https://api.github.com/repos/\(repo)/releases/latest") else {
            throw URLError(.badURL)
        }
        var req = URLRequest(url: url, timeoutInterval: 12)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("GrokBot-Apple/\(AppVersion.current)", forHTTPHeaderField: "User-Agent")

        let (data, resp) = try await URLSession.shared.data(for: req)
        let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if status == 404 {
            return nil
        }
        guard (200...299).contains(status) else {
            throw NSError(domain: "AppUpdate", code: status, userInfo: [NSLocalizedDescriptionKey: "GitHub API HTTP \(status)"])
        }
        let dto = try JSONDecoder().decode(GHReleaseDTO.self, from: data)
        let version = dto.tag_name.replacingOccurrences(of: "^[vV]", with: "", options: .regularExpression)
        let assets = dto.assets ?? []
        let macZip = assets.first { $0.name.lowercased().contains("macos") && $0.name.lowercased().hasSuffix(".zip") }?.browser_download_url
        let iosIpa = assets.first { $0.name.lowercased().hasSuffix(".ipa") }?.browser_download_url
        let apk = assets.first { $0.name.lowercased().hasSuffix(".apk") }?.browser_download_url

        return AppReleaseInfo(
            tag: dto.tag_name,
            version: version,
            title: (dto.name?.isEmpty == false ? dto.name! : dto.tag_name),
            notes: dto.body ?? "",
            htmlUrl: dto.html_url,
            publishedAt: String((dto.published_at ?? "").prefix(10)),
            macOSZipUrl: macZip,
            iOSIpaUrl: iosIpa,
            androidApkUrl: apk
        )
    }

    @MainActor
    public static func openURL(_ urlString: String) {
        guard let url = URL(string: urlString) else { return }
        #if os(macOS)
        NSWorkspace.shared.open(url)
        #elseif os(iOS)
        UIApplication.shared.open(url)
        #endif
    }

    #if os(iOS)
    /// Opens SideStore / AltStore directly to install/update IPA, or falls back to GitHub Releases.
    @MainActor
    public static func openInSideStore(ipaUrl: String?, fallbackUrl: String) {
        if let ipa = ipaUrl,
           let encoded = ipa.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
            if let sideUrl = URL(string: "sidestore://install?url=\(encoded)"),
               UIApplication.shared.canOpenURL(sideUrl) {
                UIApplication.shared.open(sideUrl)
                return
            }
            if let altUrl = URL(string: "altstore://install?url=\(encoded)"),
               UIApplication.shared.canOpenURL(altUrl) {
                UIApplication.shared.open(altUrl)
                return
            }
        }
        openURL(fallbackUrl)
    }

    /// Deep-links directly into SideStore / AltStore to subscribe to the auto-updating Grok Bot source.
    @MainActor
    public static func addSideStoreSource() {
        let encoded = AppVersion.sideStoreSourceUrl.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed)
            ?? AppVersion.sideStoreSourceUrl
        if let sideUrl = URL(string: "sidestore://source?url=\(encoded)"),
           UIApplication.shared.canOpenURL(sideUrl) {
            UIApplication.shared.open(sideUrl)
            return
        }
        if let altUrl = URL(string: "altstore://source?url=\(encoded)"),
           UIApplication.shared.canOpenURL(altUrl) {
            UIApplication.shared.open(altUrl)
            return
        }
        openURL(AppVersion.sideStoreSourceUrl)
    }
    #endif

    #if os(macOS)
    /// Downloads macOS release zip, extracts Grok Bot.app, swaps current .app bundle, and relaunches.
    public static func downloadAndInstallMacOSUpdate(zipUrlString: String) async throws -> String {
        guard let url = URL(string: zipUrlString) else { throw URLError(.badURL) }
        var req = URLRequest(url: url, timeoutInterval: 120)
        req.setValue("GrokBot-Apple/\(AppVersion.current)", forHTTPHeaderField: "User-Agent")

        let (tempZip, resp) = try await URLSession.shared.download(for: req)
        let status = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard (200...299).contains(status) else {
            throw NSError(domain: "AppUpdate", code: status, userInfo: [NSLocalizedDescriptionKey: "下载失败 (HTTP \(status))"])
        }

        let fm = FileManager.default
        let workDir = fm.temporaryDirectory.appendingPathComponent("grokbot-update-\(UUID().uuidString)")
        try fm.createDirectory(at: workDir, withIntermediateDirectories: true)
        let zipDest = workDir.appendingPathComponent("update.zip")
        try fm.moveItem(at: tempZip, to: zipDest)

        let unzip = Process()
        unzip.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        unzip.arguments = ["-x", "-k", zipDest.path, workDir.path]
        try unzip.run()
        unzip.waitUntilExit()
        guard unzip.terminationStatus == 0 else {
            throw NSError(domain: "AppUpdate", code: Int(unzip.terminationStatus), userInfo: [NSLocalizedDescriptionKey: "解压安装包失败"])
        }

        let extractedApp = workDir.appendingPathComponent("Grok Bot.app")
        guard fm.fileExists(atPath: extractedApp.path) else {
            throw NSError(domain: "AppUpdate", code: -2, userInfo: [NSLocalizedDescriptionKey: "压缩包中未找到 Grok Bot.app"])
        }

        let currentBundle = Bundle.main.bundleURL
        let canSelfReplace = currentBundle.pathExtension == "app" && fm.isWritableFile(atPath: currentBundle.deletingLastPathComponent().path)
        if !canSelfReplace {
            await MainActor.run {
                NSWorkspace.shared.activateFileViewerSelecting([extractedApp])
            }
            return "新版已下载并解压，请在访达中打开替换"
        }

        let pid = ProcessInfo.processInfo.processIdentifier
        let targetPath = currentBundle.path.replacingOccurrences(of: "'", with: "'\\''")
        let sourcePath = extractedApp.path.replacingOccurrences(of: "'", with: "'\\''")
        let cleanupPath = workDir.path.replacingOccurrences(of: "'", with: "'\\''")
        let script = """
        while kill -0 \(pid) 2>/dev/null; do sleep 0.25; done
        rm -rf '\(targetPath)'
        mv '\(sourcePath)' '\(targetPath)'
        xattr -dr com.apple.quarantine '\(targetPath)' 2>/dev/null || true
        open '\(targetPath)'
        rm -rf '\(cleanupPath)'
        """

        let updater = Process()
        updater.executableURL = URL(fileURLWithPath: "/bin/sh")
        updater.arguments = ["-c", script]
        try updater.run()

        await MainActor.run {
            NSApplication.shared.terminate(nil)
        }
        return "正在替换并重启 Grok Bot..."
    }
    #endif
}
