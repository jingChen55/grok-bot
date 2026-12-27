package com.grokbot.android.system

import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaRecorder
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import java.io.File
import java.util.Locale

/**
 * Dual-mode Native Android Voice + TTS Controller:
 * 1. TTS: Uses native Android TextToSpeech (Samsung TTS / Google TTS, unlocked via <queries> in Manifest).
 * 2. STT: Uses native Android SpeechRecognizer when available, and seamlessly falls back to
 *    real MediaRecorder AAC capture with automatic Voice Activity Detection (VAD silence auto-stop)
 *    + PC Gateway Apple Speech transcription (`POST /v1/voice/transcribe`) on China ROMs
 *    like Samsung One UI CN where Google RecognitionService is absent!
 */
class VoiceAndTtsController(
    context: Context,
    private val onSpeakingMessageChanged: (String?) -> Unit,
    private val onVoiceListeningChanged: (Boolean) -> Unit,
    private val onVoiceTranscriptResult: (String) -> Unit,
    private val onVoiceAudioRecorded: (ByteArray) -> Unit,
    private val onError: (String) -> Unit
) {
    private val appContext = context.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())

    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private var currentSpeakingId: String? = null

    private var recognizer: SpeechRecognizer? = null
    private var mediaRecorder: MediaRecorder? = null
    private var recordingFile: File? = null
    private var isRecordingAudio = false
    private var recordingStartedAtMs = 0L
    private var speechDetected = false
    private var lastLoudAtMs = 0L

    private val vadRunnable = object : Runnable {
        override fun run() {
            if (!isRecordingAudio) return
            val mr = mediaRecorder ?: return
            val amp = runCatching { mr.maxAmplitude }.getOrDefault(0)
            val now = System.currentTimeMillis()
            val elapsed = now - recordingStartedAtMs

            if (amp > 900) {
                speechDetected = true
                lastLoudAtMs = now
            }

            // Auto-finish after 1.5s of silence once speech was detected, or max 15s cap
            val silenceMs = now - lastLoudAtMs
            if ((speechDetected && silenceMs >= 1500L && elapsed >= 1200L) || elapsed >= 15_000L) {
                finishMediaRecording(submit = true)
                return
            }
            mainHandler.postDelayed(this, 160L)
        }
    }

    init {
        tts = TextToSpeech(appContext) { status ->
            if (status == TextToSpeech.SUCCESS) {
                tts?.setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build()
                )
                val zhRes = tts?.setLanguage(Locale.SIMPLIFIED_CHINESE)
                if (zhRes == TextToSpeech.LANG_MISSING_DATA || zhRes == TextToSpeech.LANG_NOT_SUPPORTED) {
                    tts?.setLanguage(Locale.CHINA)
                }
                tts?.setSpeechRate(1.04f)
                tts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                    override fun onStart(utteranceId: String?) {
                        mainHandler.post { onSpeakingMessageChanged(utteranceId) }
                    }

                    override fun onDone(utteranceId: String?) {
                        mainHandler.post {
                            if (currentSpeakingId == utteranceId) {
                                currentSpeakingId = null
                                onSpeakingMessageChanged(null)
                            }
                        }
                    }

                    @Deprecated("Deprecated in Java")
                    override fun onError(utteranceId: String?) {
                        mainHandler.post {
                            if (currentSpeakingId == utteranceId) {
                                currentSpeakingId = null
                                onSpeakingMessageChanged(null)
                            }
                        }
                    }
                })
                ttsReady = true
            }
        }
    }

    fun isCurrentlyListening(): Boolean = isRecordingAudio || recognizer != null

    fun toggleSpeakMessage(messageId: String, rawMarkdown: String): Boolean {
        if (currentSpeakingId == messageId) {
            stopSpeaking()
            return false
        }
        return speak(messageId, rawMarkdown)
    }

    fun speak(utteranceId: String, rawText: String): Boolean {
        if (!ttsReady) {
            onError("系统语音播报引擎初始化中，请稍候重试")
            return false
        }
        val clean = sanitizeForSpeech(rawText)
        if (clean.isEmpty()) return false
        currentSpeakingId = utteranceId
        onSpeakingMessageChanged(utteranceId)
        val res = tts?.speak(clean, TextToSpeech.QUEUE_FLUSH, null, utteranceId)
        return res == TextToSpeech.SUCCESS
    }

    fun stopSpeaking() {
        currentSpeakingId = null
        runCatching { tts?.stop() }
        onSpeakingMessageChanged(null)
    }

    fun startListening() {
        mainHandler.post {
            stopSpeaking()
            stopListeningInternal(submitRecordedAudio = false)

            // Prefer PC-assisted MediaRecorder + Apple Speech when system SpeechRecognizer is absent (e.g. Samsung China ROM)
            if (!SpeechRecognizer.isRecognitionAvailable(appContext)) {
                startMediaRecording()
                return@post
            }

            val sr = SpeechRecognizer.createSpeechRecognizer(appContext)
            recognizer = sr
            sr.setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) {
                    onVoiceListeningChanged(true)
                }

                override fun onBeginningOfSpeech() = Unit
                override fun onRmsChanged(rmsdB: Float) = Unit
                override fun onBufferReceived(buffer: ByteArray?) = Unit
                override fun onEndOfSpeech() {
                    onVoiceListeningChanged(false)
                }

                override fun onError(error: Int) {
                    recognizer = null
                    // If system recognizer fails to bind or is unsupported, fall back seamlessly to MediaRecorder!
                    if (error == SpeechRecognizer.ERROR_CLIENT ||
                        error == SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS ||
                        error == SpeechRecognizer.ERROR_RECOGNIZER_BUSY ||
                        error == SpeechRecognizer.ERROR_SERVER
                    ) {
                        startMediaRecording()
                    } else {
                        onVoiceListeningChanged(false)
                    }
                }

                override fun onResults(results: Bundle?) {
                    recognizer = null
                    onVoiceListeningChanged(false)
                    val matches = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    val best = matches?.firstOrNull()?.trim()
                    if (!best.isNullOrEmpty()) {
                        onVoiceTranscriptResult(best)
                    }
                }

                override fun onPartialResults(partialResults: Bundle?) = Unit
                override fun onEvent(eventType: Int, params: Bundle?) = Unit
            })

            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, "zh-CN")
                putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            }
            runCatching {
                sr.startListening(intent)
            }.onFailure {
                recognizer = null
                startMediaRecording()
            }
        }
    }

    /**
     * Stops active voice capture. If recording via MediaRecorder and submitIfRecording=true,
     * sends the captured audio immediately to PC Gateway for transcription!
     */
    fun stopListening(submitIfRecording: Boolean = false) {
        mainHandler.post { stopListeningInternal(submitRecordedAudio = submitIfRecording) }
    }

    private fun startMediaRecording() {
        val outFile = File(appContext.cacheDir, "grok_voice_${System.currentTimeMillis()}.m4a")
        recordingFile = outFile
        try {
            val mr = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                MediaRecorder(appContext)
            } else {
                @Suppress("DEPRECATION")
                MediaRecorder()
            }
            mr.setAudioSource(MediaRecorder.AudioSource.VOICE_RECOGNITION)
            mr.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            mr.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            mr.setAudioSamplingRate(16000)
            mr.setAudioEncodingBitRate(64000)
            mr.setOutputFile(outFile.absolutePath)
            mr.prepare()
            mr.start()

            mediaRecorder = mr
            isRecordingAudio = true
            recordingStartedAtMs = System.currentTimeMillis()
            speechDetected = false
            lastLoudAtMs = recordingStartedAtMs
            onVoiceListeningChanged(true)
            mainHandler.postDelayed(vadRunnable, 220L)
        } catch (e: Exception) {
            isRecordingAudio = false
            mediaRecorder = null
            onVoiceListeningChanged(false)
            onError("无法开启麦克风录音：${e.message}")
        }
    }

    private fun finishMediaRecording(submit: Boolean) {
        mainHandler.removeCallbacks(vadRunnable)
        val wasRecording = isRecordingAudio
        isRecordingAudio = false
        val mr = mediaRecorder
        mediaRecorder = null
        val file = recordingFile
        recordingFile = null

        if (wasRecording && mr != null) {
            runCatching { mr.stop() }
            runCatching { mr.release() }
        }
        onVoiceListeningChanged(false)

        if (submit && file != null && file.exists()) {
            val bytes = runCatching { file.readBytes() }.getOrNull()
            runCatching { file.delete() }
            if (bytes != null && bytes.size > 1024) {
                onVoiceAudioRecorded(bytes)
            }
        } else if (file != null) {
            runCatching { file.delete() }
        }
    }

    private fun stopListeningInternal(submitRecordedAudio: Boolean) {
        if (isRecordingAudio) {
            finishMediaRecording(submit = submitRecordedAudio)
        }
        recognizer?.let { sr ->
            runCatching {
                sr.stopListening()
                sr.destroy()
            }
        }
        recognizer = null
    }

    fun release() {
        stopSpeaking()
        stopListeningInternal(submitRecordedAudio = false)
        runCatching { tts?.shutdown() }
        tts = null
    }

    private fun sanitizeForSpeech(text: String): String {
        return text
            .replace(Regex("```[\\s\\S]*?```"), "，代码片段已略过，")
            .replace(Regex("`([^`]+)`"), "$1")
            .replace(Regex("\\*\\*([^*]+)\\*\\*"), "$1")
            .replace(Regex("https?://\\S+"), "链接")
            .replace(Regex("[#>*_~]+"), " ")
            .replace(Regex("\\s+"), " ")
            .trim()
            .take(1500)
    }
}
