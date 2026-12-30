package com.grokbot.android

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.OpenableColumns
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.activity.viewModels
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity
import com.grokbot.android.data.local.GrokLocalStorage
import com.grokbot.android.system.ApprovalNotificationManager
import com.grokbot.android.system.VoiceAndTtsController
import com.grokbot.android.ui.GrokBotApp
import com.grokbot.android.ui.state.AppTab
import com.grokbot.android.ui.state.AppThemeMode
import com.grokbot.android.ui.state.GrokBotViewModel
import com.grokbot.android.ui.state.VoiceStage

class MainActivity : FragmentActivity() {

    private val viewModel: GrokBotViewModel by viewModels()
    private lateinit var voiceTts: VoiceAndTtsController
    private var pendingStartVoiceListening = false

    private val requestNotifPermission = registerForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { granted ->
        if (!granted) {
            viewModel.showToast("未开启通知权限，锁屏授权提醒将被系统拦截")
        }
    }

    private val requestAudioPermission = registerForActivityResult(
        ActivityResultContracts.RequestPermission()
    ) { granted ->
        if (granted && pendingStartVoiceListening) {
            pendingStartVoiceListening = false
            voiceTts.startListening()
        } else {
            pendingStartVoiceListening = false
            viewModel.setVoiceStage(VoiceStage.MUTED)
            viewModel.showToast("未授予麦克风权限，无法实时语音识别")
        }
    }

    private val openDocumentLauncher = registerForActivityResult(
        ActivityResultContracts.OpenDocument()
    ) { uri: Uri? ->
        if (uri != null) {
            val summary = summarizePickedUri(uri)
            viewModel.addAttachment(summary)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        ApprovalNotificationManager.ensureChannel(this)

        // Restore persisted user color scheme
        val prefs = getSharedPreferences("grok_bot_prefs", MODE_PRIVATE)
        prefs.getString("theme_mode", null)?.let { savedName ->
            runCatching { AppThemeMode.valueOf(savedName) }.getOrNull()?.let { savedMode ->
                viewModel.setThemeMode(savedMode)
            }
        }

        // Initialize native Android TextToSpeech + SpeechRecognizer/MediaRecorder controller
        voiceTts = VoiceAndTtsController(
            context = this,
            onSpeakingMessageChanged = { msgId ->
                viewModel.setSpeakingMessageId(msgId)
                if (msgId == null && viewModel.uiState.value.voiceStage == VoiceStage.SPEAKING) {
                    viewModel.setVoiceStage(VoiceStage.MUTED)
                }
            },
            onVoiceListeningChanged = { listening ->
                if (listening) {
                    viewModel.setVoiceStage(VoiceStage.LISTENING)
                } else if (viewModel.uiState.value.voiceStage == VoiceStage.LISTENING) {
                    viewModel.setVoiceStage(VoiceStage.MUTED)
                }
            },
            onVoiceTranscriptResult = { spokenText ->
                viewModel.sendVoicePrompt(spokenText) { reply ->
                    voiceTts.speak("voice_reply", reply)
                }
            },
            onVoiceAudioRecorded = { audioBytes ->
                viewModel.transcribeAndSendVoiceAudio(audioBytes) { reply ->
                    voiceTts.speak("voice_reply", reply)
                }
            },
            onError = { err ->
                viewModel.showToast(err)
            }
        )

        // Attach local JSON persistence & auto-connect to PC Gateway
        val localStorage = GrokLocalStorage(this)
        viewModel.attachStorage(
            localStorage = localStorage,
            onNewPendingApproval = { req ->
                ApprovalNotificationManager.showApprovalNotification(this, req)
            }
        )

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS
            ) == PackageManager.PERMISSION_GRANTED
            if (!granted) {
                requestNotifPermission.launch(Manifest.permission.POST_NOTIFICATIONS)
            }
        }

        handleApprovalIntent(intent)

        setContent {
            GrokBotApp(
                viewModel = viewModel,
                onPersistTheme = { mode ->
                    prefs.edit().putString("theme_mode", mode.name).apply()
                },
                onRequestBiometricApproval = { request, scope ->
                    ApprovalNotificationManager.cancel(this, request.id)
                    viewModel.resolveApproval(
                        approvalId = request.id,
                        approve = true,
                        scope = scope,
                        biometricVerified = false
                    )
                },
                onShowLockScreenNotification = { request ->
                    val posted = ApprovalNotificationManager.showApprovalNotification(this, request)
                    if (posted) {
                        viewModel.showToast("已发送 Android 高优/锁屏授权通知")
                    } else {
                        viewModel.showToast("请先授予通知权限后再测试锁屏提醒")
                    }
                },
                onToggleReadAloud = { msgId, text ->
                    val started = voiceTts.toggleSpeakMessage(msgId, text)
                    viewModel.showToast(if (started) "正在语音朗读..." else "已停止朗读")
                },
                onShareExternal = { text ->
                    shareTextExternally(text)
                },
                onPickDeviceFile = { mimeType ->
                    runCatching {
                        openDocumentLauncher.launch(arrayOf(mimeType))
                    }.onFailure {
                        viewModel.showToast("无法打开系统文件选择器")
                    }
                },
                onVoiceStageChange = { nextStage ->
                    if (nextStage == VoiceStage.LISTENING) {
                        startVoiceListeningWithPermission()
                    } else {
                        val shouldSubmit = nextStage == VoiceStage.MUTED && voiceTts.isCurrentlyListening()
                        voiceTts.stopListening(submitIfRecording = shouldSubmit)
                        voiceTts.stopSpeaking()
                        if (!shouldSubmit) {
                            viewModel.setVoiceStage(nextStage)
                        }
                    }
                },
                onCancelVoice = {
                    voiceTts.stopListening(submitIfRecording = false)
                    voiceTts.stopSpeaking()
                    viewModel.setVoiceStage(VoiceStage.MUTED)
                },
                onSpeakVoiceReply = { reply ->
                    voiceTts.speak("voice_reply", reply)
                }
            )
        }
    }

    override fun onDestroy() {
        super.onDestroy()
        if (::voiceTts.isInitialized) {
            voiceTts.release()
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        handleApprovalIntent(intent)
    }

    private fun handleApprovalIntent(intent: Intent?) {
        val approvalId = intent?.getStringExtra(ApprovalNotificationManager.EXTRA_APPROVAL_ID) ?: return
        viewModel.selectTab(AppTab.APPROVALS)
        viewModel.openApprovalSheet(approvalId)
    }

    private fun startVoiceListeningWithPermission() {
        val granted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.RECORD_AUDIO
        ) == PackageManager.PERMISSION_GRANTED
        if (granted) {
            voiceTts.startListening()
        } else {
            pendingStartVoiceListening = true
            requestAudioPermission.launch(Manifest.permission.RECORD_AUDIO)
        }
    }

    private fun shareTextExternally(text: String) {
        val shareIntent = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_TEXT, text)
        }
        runCatching {
            startActivity(Intent.createChooser(shareIntent, "分享 Grok Bot 回复"))
        }.onFailure {
            viewModel.showToast("已复制到剪贴板")
        }
    }

    private fun summarizePickedUri(uri: Uri): String {
        var displayName = "attachment"
        runCatching {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0) displayName = cursor.getString(idx) ?: displayName
                }
            }
        }

        val mime = contentResolver.getType(uri).orEmpty()
        val isTextLike = mime.startsWith("text/") ||
            displayName.endsWith(".log", true) ||
            displayName.endsWith(".md", true) ||
            displayName.endsWith(".json", true) ||
            displayName.endsWith(".kt", true) ||
            displayName.endsWith(".ts", true) ||
            displayName.endsWith(".py", true) ||
            displayName.endsWith(".txt", true)

        if (isTextLike) {
            val snippet = runCatching {
                contentResolver.openInputStream(uri)?.bufferedReader()?.use { reader ->
                    val buf = CharArray(4096)
                    val n = reader.read(buf)
                    if (n > 0) String(buf, 0, n).take(1200).trim() else ""
                }
            }.getOrNull()
            if (!snippet.isNullOrBlank()) {
                return "$displayName\n```\n$snippet\n```"
            }
        }
        return displayName
    }
}
