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
    case installing(String, AppReleaseInfo)
    case failed(String)

    public var availableRelease: AppReleaseInfo? {
        switch self {
        case .available(let info): return info
        case .installing(_, let info): return info
        default: return nil
        }
    }

    public var isInstalling: Bool {
        if case .installing = self { return true }
        return false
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

    /// Strict SemVer 2.0 comparison (handles prerelease tags like 1.2.0-beta < 1.2.0).
    public static func isNewerVersion(remote: String, current: String) -> Bool {
        func parse(_ raw: String) -> (core: [Int], prerelease: [String]?) {
            var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if s.hasPrefix("v") || s.hasPrefix("V") { s.removeFirst() }
            if let plus = s.firstIndex(of: "+") { s = String(s[..<plus]) }
            let parts = s.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: false)
            let core = String(parts.first ?? "0").split(separator: ".").map { Int($0) ?? 0 }
            let pre: [String]? = parts.count > 1 ? String(parts[1]).split(separator: ".").map(String.init) : nil
            return (core, pre)
        }
        let r = parse(remote)
        let c = parse(current)
        let n = max(r.core.count, c.core.count)
        for i in 0..<n {
            let rv = i < r.core.count ? r.core[i] : 0
            let cv = i < c.core.count ? c.core[i] : 0
            if rv != cv { return rv > cv }
        }
        // Same core version: release without prerelease > prerelease
        switch (r.prerelease, c.prerelease) {
        case (nil, nil): return false
        case (nil, _): return true
        case (_, nil): return false
        case (let rp?, let cp?):
            let m = max(rp.count, cp.count)
            for i in 0..<m {
                if i >= rp.count { return false }
                if i >= cp.count { return true }
                let a = rp[i], b = cp[i]
                if a == b { continue }
                if let ai = Int(a), let bi = Int(b) { return ai > bi }
                if Int(a) != nil { return false }
                if Int(b) != nil { return true }
                return a > b
            }
            return false
        }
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
        i=0
        while kill -0 \(pid) 2>/dev/null && [ "$i" -lt 120 ]; do sleep 0.25; i=$((i+1)); done
        cp -R '\(targetPath)' '\(targetPath).bak' 2>/dev/null || true
        if mv '\(sourcePath)' '\(targetPath).new' 2>/dev/null; then
          rm -rf '\(targetPath)'
          if mv '\(targetPath).new' '\(targetPath)'; then
            xattr -dr com.apple.quarantine '\(targetPath)' 2>/dev/null || true
            open '\(targetPath)'
            rm -rf '\(targetPath).bak'
          else
            cp -R '\(targetPath).bak' '\(targetPath)' 2>/dev/null || true
            rm -rf '\(targetPath).bak'
          fi
        else
          rm -rf '\(targetPath)'
          mv '\(sourcePath)' '\(targetPath)' 2>/dev/null || cp -R '\(targetPath).bak' '\(targetPath)' 2>/dev/null || true
          xattr -dr com.apple.quarantine '\(targetPath)' 2>/dev/null || true
          open '\(targetPath)'
          rm -rf '\(targetPath).bak'
        fi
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
