package com.grokbot.android.system

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import com.grokbot.android.BuildConfig
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import okhttp3.OkHttpClient
import okhttp3.Request
import java.io.File
import java.util.concurrent.TimeUnit

data class AppReleaseInfo(
    val tag: String,
    val version: String,
    val title: String,
    val notes: String,
    val htmlUrl: String,
    val publishedAt: String,
    val apkDownloadUrl: String?
)

@Serializable
private data class GhAssetDto(
    val name: String,
    @SerialName("browser_download_url") val browserDownloadUrl: String
)

@Serializable
private data class GhReleaseDto(
    @SerialName("tag_name") val tagName: String,
    val name: String? = null,
    val body: String? = null,
    @SerialName("html_url") val htmlUrl: String,
    @SerialName("published_at") val publishedAt: String? = null,
    val assets: List<GhAssetDto> = emptyList()
)

object AppUpdateManager {
    const val GITHUB_REPO = "jingChen55/grok-bot"
    const val RELEASES_PAGE_URL = "https://github.com/$GITHUB_REPO/releases"
    private const val LATEST_API_URL = "https://api.github.com/repos/$GITHUB_REPO/releases/latest"

    private val json = Json { ignoreUnknownKeys = true }
    private val http = OkHttpClient.Builder()
        .connectTimeout(12, TimeUnit.SECONDS)
        .readTimeout(60, TimeUnit.SECONDS)
        .followRedirects(true)
        .build()

    val currentVersion: String
        get() = BuildConfig.VERSION_NAME

    fun isNewerVersion(remote: String, current: String = currentVersion): Boolean {
        data class SemVer(val core: List<Int>, val pre: List<String>?)
        fun parse(raw: String): SemVer {
            var s = raw.trim().removePrefix("v").removePrefix("V").substringBefore("+")
            val dash = s.indexOf("-")
            val pre = if (dash >= 0) s.substring(dash + 1).split(".") else null
            if (dash >= 0) s = s.substring(0, dash)
            return SemVer(s.split(".").map { it.toIntOrNull() ?: 0 }, pre)
        }
        val r = parse(remote)
        val c = parse(current)
        val n = maxOf(r.core.size, c.core.size)
        for (i in 0 until n) {
            val rv = r.core.getOrElse(i) { 0 }
            val cv = c.core.getOrElse(i) { 0 }
            if (rv != cv) return rv > cv
        }
        if (r.pre == null && c.pre == null) return false
        if (r.pre == null) return true
        if (c.pre == null) return false
        val m = maxOf(r.pre.size, c.pre.size)
        for (i in 0 until m) {
            val a = r.pre.getOrNull(i) ?: return false
            val b = c.pre.getOrNull(i) ?: return true
            if (a == b) continue
            val ai = a.toIntOrNull()
            val bi = b.toIntOrNull()
            if (ai != null && bi != null) return ai > bi
            if (ai != null) return false
            if (bi != null) return true
            return a > b
        }
        return false
    }

    suspend fun fetchLatestRelease(): Result<AppReleaseInfo?> = withContext(Dispatchers.IO) {
        runCatching {
            val req = Request.Builder()
                .url(LATEST_API_URL)
                .header("Accept", "application/vnd.github+json")
                .header("User-Agent", "GrokBot-Android/$currentVersion")
                .get()
                .build()
            http.newCall(req).execute().use { resp ->
                if (resp.code == 404) return@runCatching null
                if (!resp.isSuccessful) error("GitHub API HTTP ${resp.code}")
                val body = resp.body?.string().orEmpty()
                val dto = json.decodeFromString<GhReleaseDto>(body)
                val apkUrl = dto.assets.firstOrNull {
                    it.name.endsWith(".apk", ignoreCase = true)
                }?.browserDownloadUrl
                AppReleaseInfo(
                    tag = dto.tagName,
                    version = dto.tagName.removePrefix("v").removePrefix("V"),
                    title = dto.name?.takeIf { it.isNotBlank() } ?: dto.tagName,
                    notes = dto.body.orEmpty(),
                    htmlUrl = dto.htmlUrl,
                    publishedAt = dto.publishedAt.orEmpty().take(10),
                    apkDownloadUrl = apkUrl
                )
            }
        }
    }

    suspend fun downloadAndInstallApk(
        context: Context,
        downloadUrl: String,
        onProgress: (Float) -> Unit
    ): Result<Unit> = withContext(Dispatchers.IO) {
        runCatching {
            val updatesDir = File(context.cacheDir, "updates").apply { mkdirs() }
            val apkFile = File(updatesDir, "grok-bot-latest.apk")
            if (apkFile.exists()) apkFile.delete()

            val req = Request.Builder()
                .url(downloadUrl)
                .header("User-Agent", "GrokBot-Android/$currentVersion")
                .get()
                .build()

            http.newCall(req).execute().use { resp ->
                if (!resp.isSuccessful) error("APK 下载失败 (HTTP ${resp.code})")
                val body = resp.body ?: error("响应为空")
                val total = body.contentLength()
                body.byteStream().use { input ->
                    apkFile.outputStream().use { output ->
                        val buffer = ByteArray(16 * 1024)
                        var copied = 0L
                        while (true) {
                            val read = input.read(buffer)
                            if (read <= 0) break
                            output.write(buffer, 0, read)
                            copied += read
                            if (total > 0) {
                                onProgress((copied.toFloat() / total.toFloat()).coerceIn(0f, 1f))
                            }
                        }
                    }
                }
            }

            withContext(Dispatchers.Main) {
                launchApkInstaller(context, apkFile)
            }
        }
    }

    private fun launchApkInstaller(context: Context, apkFile: File) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            !context.packageManager.canRequestPackageInstalls()
        ) {
            val permIntent = Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:${context.packageName}")
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            context.startActivity(permIntent)
            return
        }

        val uri = FileProvider.getUriForFile(
            context,
            "${context.packageName}.fileprovider",
            apkFile
        )
        val installIntent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(installIntent)
    }
}
