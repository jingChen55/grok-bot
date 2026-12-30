import Foundation
import AVFoundation
import UserNotifications

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

public enum AppleClipboard {
    public static func copy(_ text: String) {
        #if canImport(UIKit)
        UIPasteboard.general.string = text
        #elseif canImport(AppKit)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        #endif
    }

    public static var deviceIdentifier: String {
        #if canImport(UIKit)
        return "iPhone-iOS"
        #else
        return Host.current().localizedName ?? "Mac-Apple"
        #endif
    }
}

/// Native Apple Notification Manager supporting direct one-tap Approve / Deny actions
/// on iOS Lock Screen & macOS Notification Center (zero biometric interruption).
public final class AppleApprovalNotificationManager: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    public static let shared = AppleApprovalNotificationManager()
    public static let categoryId = "GROK_PC_APPROVAL"
    public static let approveActionId = "APPROVE_ACTION"
    public static let denyActionId = "DENY_ACTION"

    public var onDecision: (@Sendable (String, Bool) -> Void)?
    public var onOpenApproval: (@Sendable (String) -> Void)?

    private var isBundledApp: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    public func configure() {
        guard isBundledApp else { return }
        let center = UNUserNotificationCenter.current()
        center.delegate = self

        let approve = UNNotificationAction(
            identifier: Self.approveActionId,
            title: "批准执行",
            options: []
        )
        let deny = UNNotificationAction(
            identifier: Self.denyActionId,
            title: "拒绝拦截",
            options: [.destructive]
        )
        let category = UNNotificationCategory(
            identifier: Self.categoryId,
            actions: [deny, approve],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([category])
        center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    public func postApprovalNotification(_ req: ApprovalRequest) {
        guard isBundledApp else { return }
        let content = UNMutableNotificationContent()
        content.title = "\(req.agentName) 请求授权 · \(req.riskLevel.rawValue)"
        content.subtitle = req.title
        content.body = "$ \(req.commandPreview)\n\(req.workspacePath)"
        content.sound = .default
        content.categoryIdentifier = Self.categoryId
        content.userInfo = ["approvalId": req.id]

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 0.2, repeats: false)
        let notif = UNNotificationRequest(identifier: "apr_\(req.id)", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(notif)
    }

    public func cancel(approvalId: String) {
        guard isBundledApp else { return }
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ["apr_\(approvalId)"])
    }

    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound, .list]
    }

    public func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        guard let id = response.notification.request.content.userInfo["approvalId"] as? String else { return }
        switch response.actionIdentifier {
        case Self.approveActionId:
            onDecision?(id, true)
        case Self.denyActionId:
            onDecision?(id, false)
        default:
            onOpenApproval?(id)
        }
    }
}

/// Native Apple AVSpeechSynthesizer (TTS) + AVAudioRecorder (AAC mic capture with VAD silence stop).
public final class AppleVoiceController: NSObject, AVSpeechSynthesizerDelegate, @unchecked Sendable {
    private let synthesizer = AVSpeechSynthesizer()
    private var recorder: AVAudioRecorder?
    private var recordingURL: URL?
    private var vadTimer: Timer?
    private var recordingStartedAt: Date = Date()
    private var lastLoudAt: Date = Date()
    private var speechDetected: Bool = false
    private var recordingGeneration: Int = 0
    #if os(iOS)
    private var interruptionObserver: NSObjectProtocol?
    #endif

    public private(set) var currentSpeakingId: String?
    public private(set) var isRecording: Bool = false
    public private(set) var currentRecordingExt: String = "m4a"
    public private(set) var lastCapturedRecordingExt: String = "m4a"

    public var onSpeakingChanged: ((String?) -> Void)?
    public var onListeningChanged: ((Bool) -> Void)?
    public var onAudioCaptured: ((Data) -> Void)?
    public var onError: ((String) -> Void)?

    public override init() {
        super.init()
        synthesizer.delegate = self
        #if os(iOS)
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self else { return }
            guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
            if type == .began {
                self.stopRecording(submit: false)
            }
        }
        #endif
    }

    deinit {
        vadTimer?.invalidate()
        #if os(iOS)
        if let obs = interruptionObserver {
            NotificationCenter.default.removeObserver(obs)
        }
        #endif
    }

    private func deactivateAudioSessionIfIdle() {
        #if os(iOS)
        if !isRecording && !synthesizer.isSpeaking {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        #endif
    }

    public func toggleSpeak(messageId: String, rawMarkdown: String) -> Bool {
        if currentSpeakingId == messageId && synthesizer.isSpeaking {
            stopSpeaking()
            return false
        }
        return speak(utteranceId: messageId, text: rawMarkdown)
    }

    @discardableResult
    public func speak(utteranceId: String, text: String) -> Bool {
        let cleaned = sanitizeForSpeech(text)
        guard !cleaned.isEmpty else { return false }

        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        currentSpeakingId = nil

        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.playAndRecord, mode: .spokenAudio, options: [.defaultToSpeaker, .allowBluetoothA2DP])
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif

        let utterance = AVSpeechUtterance(string: cleaned)
        utterance.voice = AVSpeechSynthesisVoice(language: "zh-CN") ?? AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 1.04
        currentSpeakingId = utteranceId
        synthesizer.speak(utterance)
        onSpeakingChanged?(utteranceId)
        return true
    }

    public func stopSpeaking() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        let hadSpeaking = currentSpeakingId != nil
        currentSpeakingId = nil
        if hadSpeaking {
            onSpeakingChanged?(nil)
        }
        deactivateAudioSessionIfIdle()
    }

    public func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            if self.currentSpeakingId != nil {
                self.currentSpeakingId = nil
                self.onSpeakingChanged?(nil)
            }
            self.deactivateAudioSessionIfIdle()
        }
    }

    public func startRecording() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.recordingGeneration += 1
            let gen = self.recordingGeneration
            self.stopSpeaking()
            self.stopRecording(submit: false)

            #if os(iOS)
            switch AVAudioApplication.shared.recordPermission {
            case .granted:
                if gen == self.recordingGeneration { self.beginActualRecording() }
            case .denied:
                self.onError?("麦克风权限未开启，请到 iPhone 设置 → Grok Bot 中打开麦克风")
            case .undetermined:
                AVAudioApplication.requestRecordPermission { [weak self] granted in
                    DispatchQueue.main.async {
                        guard let self, gen == self.recordingGeneration else { return }
                        if granted {
                            self.beginActualRecording()
                        } else {
                            self.onError?("你拒绝了麦克风权限，请在 iPhone 设置 → Grok Bot 中重新开启")
                        }
                    }
                }
            @unknown default:
                if gen == self.recordingGeneration { self.beginActualRecording() }
            }
            #elseif os(macOS)
            switch AVCaptureDevice.authorizationStatus(for: .audio) {
            case .authorized:
                if gen == self.recordingGeneration { self.beginActualRecording() }
            case .denied, .restricted:
                self.onError?("麦克风权限未开启，请在系统设置 → 隐私与安全性 → 麦克风中允许 Grok Bot")
            case .notDetermined:
                AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
                    DispatchQueue.main.async {
                        guard let self, gen == self.recordingGeneration else { return }
                        if granted {
                            self.beginActualRecording()
                        } else {
                            self.onError?("未授予麦克风权限")
                        }
                    }
                }
            @unknown default:
                if gen == self.recordingGeneration { self.beginActualRecording() }
            }
            #else
            self.beginActualRecording()
            #endif
        }
    }

    private func beginActualRecording() {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(
                .playAndRecord,
                mode: .default,
                options: [.defaultToSpeaker, .allowBluetoothA2DP]
            )
            try session.setActive(true)
        } catch {
            do {
                try session.setCategory(.record, mode: .default)
                try session.setActive(true)
            } catch {
                self.onError?("无法配置 iOS 音频会话: \(error.localizedDescription)")
                return
            }
        }
        #endif

        let ts = Int(Date().timeIntervalSince1970 * 1000)
        let aacURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("grok_voice_\(ts).m4a")
        let aacSettings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 44100.0,
            AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 64000,
            AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
        ]

        if startRecorder(url: aacURL, settings: aacSettings) {
            currentRecordingExt = "m4a"
            return
        }

        // Hardware fallback: Linear PCM WAV (16kHz 16-bit mono — universally supported on all iOS devices)
        let wavURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("grok_voice_\(ts).wav")
        let wavSettings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatLinearPCM),
            AVSampleRateKey: 16000.0,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false
        ]

        if startRecorder(url: wavURL, settings: wavSettings) {
            currentRecordingExt = "wav"
            return
        }
        currentRecordingExt = "m4a"
        self.onError?("无法启动麦克风录音，请确认未被其他应用占用后重试")
    }

    private func startRecorder(url: URL, settings: [String: Any]) -> Bool {
        do {
            let rec = try AVAudioRecorder(url: url, settings: settings)
            rec.isMeteringEnabled = true
            guard rec.prepareToRecord(), rec.record() else {
                try? FileManager.default.removeItem(at: url)
                return false
            }
            self.recorder = rec
            self.recordingURL = url
            self.isRecording = true
            self.recordingStartedAt = Date()
            self.lastLoudAt = Date()
            self.speechDetected = false
            self.onListeningChanged?(true)

            self.vadTimer?.invalidate()
            self.vadTimer = Timer.scheduledTimer(withTimeInterval: 0.16, repeats: true) { [weak self] _ in
                self?.pollVoiceActivity()
            }
            return true
        } catch {
            try? FileManager.default.removeItem(at: url)
            return false
        }
    }

    private func pollVoiceActivity() {
        guard isRecording, let rec = recorder else { return }
        rec.updateMeters()
        let power = rec.averagePower(forChannel: 0) // dBFS (-160..0)
        let now = Date()
        if power > -36 {
            speechDetected = true
            lastLoudAt = now
        }
        let elapsed = now.timeIntervalSince(recordingStartedAt)
        let silence = now.timeIntervalSince(lastLoudAt)
        if (speechDetected && silence >= 1.5 && elapsed >= 1.2) || elapsed >= 15.0 {
            stopRecording(submit: true)
        }
    }

    public func stopRecording(submit: Bool) {
        vadTimer?.invalidate()
        vadTimer = nil
        let wasRecording = isRecording
        isRecording = false
        let rec = recorder
        recorder = nil
        let url = recordingURL
        recordingURL = nil

        if wasRecording {
            rec?.stop()
            onListeningChanged?(false)
            deactivateAudioSessionIfIdle()
        }

        if submit, let url, let data = try? Data(contentsOf: url), data.count > 1024 {
            lastCapturedRecordingExt = currentRecordingExt
            try? FileManager.default.removeItem(at: url)
            onAudioCaptured?(data)
        } else if let url {
            try? FileManager.default.removeItem(at: url)
        }
    }

    private func sanitizeForSpeech(_ text: String) -> String {
        var s = text
        if let codeRe = try? NSRegularExpression(pattern: "```[\\s\\S]*?```") {
            s = codeRe.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "，代码片段已略过，")
        }
        s = s.replacingOccurrences(of: "`", with: "")
            .replacingOccurrences(of: "**", with: "")
            .replacingOccurrences(of: "#", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return String(s.prefix(1400))
    }
}
