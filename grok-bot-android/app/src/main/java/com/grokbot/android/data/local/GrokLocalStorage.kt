package com.grokbot.android.data.local

import android.content.Context
import com.grokbot.android.data.protocol.*
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.io.File

@Serializable
data class PersistedAppState(
    val connectionConfig: ConnectionConfig = ConnectionConfig(),
    val selectedComputerId: String = "mac-local",
    val selectedAgentId: String = "omp-main",
    val selectedWorkspaceId: String = "ws-1",
    val selectedProjectFilterId: String? = null,
    val pinnedWorkspaceIds: List<String> = emptyList(),
    val recentWorkspaceIds: List<String> = emptyList(),
    val thinkingEnabled: Boolean = true,
    val deepSearchEnabled: Boolean = true,
    val requireBiometricForHighRisk: Boolean = true,
    val autoApproveReadOnly: Boolean = true,
    val memoryEnabled: Boolean = true,
    val directnessX: Float = 0.68f,
    val depthY: Float = 0.76f,
    val activeSessionId: String = "s1",
    val sessions: List<ChatSessionSummary> = emptyList(),
    val sessionMessages: Map<String, List<ChatMessage>> = emptyMap(),
    val memories: List<MemoryItem> = emptyList(),
    val auroraArtworks: List<AuroraArtwork> = emptyList()
)

class GrokLocalStorage(context: Context) {
    private val appContext = context.applicationContext
    private val stateFile = File(appContext.filesDir, "grok_bot_state_v1.json")
    private val prefs = appContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    private val json = Json {
        ignoreUnknownKeys = true
        isLenient = true
        encodeDefaults = true
    }

    fun loadState(): PersistedAppState? {
        return runCatching {
            if (!stateFile.exists()) return null
            val raw = stateFile.readText(Charsets.UTF_8)
            if (raw.isBlank()) return null
            json.decodeFromString<PersistedAppState>(raw)
        }.getOrNull()
    }

    fun saveState(state: PersistedAppState) {
        runCatching {
            val encoded = json.encodeToString(state)
            val tmp = File(appContext.filesDir, "grok_bot_state_v1.json.tmp")
            tmp.writeText(encoded, Charsets.UTF_8)
            tmp.renameTo(stateFile)

            // Mirror connection config to SharedPreferences for fast BroadcastReceiver reads
            prefs.edit()
                .putString(KEY_BASE_URL, state.connectionConfig.baseUrl)
                .putString(KEY_TOKEN, state.connectionConfig.pairingToken)
                .putString(KEY_TRANSPORT, state.connectionConfig.transportMode.name)
                .putBoolean(KEY_USE_MOCK, state.connectionConfig.useMockGateway)
                .apply()
        }
    }

    companion object {
        private const val PREFS_NAME = "grok_bot_gateway_prefs"
        private const val KEY_BASE_URL = "base_url"
        private const val KEY_TOKEN = "pairing_token"
        private const val KEY_TRANSPORT = "transport_mode"
        private const val KEY_USE_MOCK = "use_mock"

        fun readConnectionConfig(context: Context): ConnectionConfig {
            val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val defaults = ConnectionConfig()
            val baseUrl = prefs.getString(KEY_BASE_URL, defaults.baseUrl) ?: defaults.baseUrl
            val token = prefs.getString(KEY_TOKEN, defaults.pairingToken) ?: defaults.pairingToken
            val transport = runCatching {
                PcTransportMode.valueOf(prefs.getString(KEY_TRANSPORT, defaults.transportMode.name) ?: defaults.transportMode.name)
            }.getOrDefault(defaults.transportMode)
            val useMock = prefs.getBoolean(KEY_USE_MOCK, defaults.useMockGateway)
            return ConnectionConfig(
                baseUrl = baseUrl,
                pairingToken = token,
                transportMode = transport,
                useMockGateway = useMock
            )
        }
    }
}
