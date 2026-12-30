package com.grokbot.android.system

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import com.grokbot.android.MainActivity
import com.grokbot.android.data.local.GrokLocalStorage
import com.grokbot.android.data.protocol.ApprovalDecisionPayload
import com.grokbot.android.data.protocol.ApprovalRequest
import com.grokbot.android.data.repository.OkHttpPcGatewayClient
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.SharedFlow
import kotlinx.coroutines.flow.asSharedFlow
import kotlinx.coroutines.launch

data class NotificationApprovalAction(
    val approvalId: String,
    val decision: String // "approve" | "deny"
)

object ApprovalEventBus {
    private val _actions = MutableSharedFlow<NotificationApprovalAction>(extraBufferCapacity = 16)
    val actions: SharedFlow<NotificationApprovalAction> = _actions.asSharedFlow()

    fun emit(action: NotificationApprovalAction) {
        _actions.tryEmit(action)
    }
}

/**
 * Native Android Lock Screen & Heads-Up Authorization Notification Manager.
 * Supports direct one-tap Approve / Deny right from the Lock Screen (no biometrics).
 */
object ApprovalNotificationManager {
    const val CHANNEL_ID = "grok_bot_pc_approvals"
    const val EXTRA_APPROVAL_ID = "extra_approval_id"
    const val EXTRA_DECISION = "extra_decision"
    const val ACTION_APPROVAL_DECISION = "com.grokbot.android.ACTION_APPROVAL_DECISION"

    @Volatile
    private var appContextRef: Context? = null

    private fun safeNotifId(approvalId: String): Int = approvalId.hashCode() and 0x7fffffff

    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "PC 智能体高风险授权审批",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "当 PC 端的 omp / pi / Claude / Codex 请求执行 Shell 或写操作时在锁屏提醒"
                lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
                enableVibration(true)
            }
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.createNotificationChannel(channel)
        }
    }

    fun showApprovalNotification(context: Context, request: ApprovalRequest): Boolean {
        appContextRef = context.applicationContext
        ensureChannel(context)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.POST_NOTIFICATIONS
            ) == PackageManager.PERMISSION_GRANTED
            if (!granted) return false
        }

        val notifId = safeNotifId(request.id)

        val openDetailIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_APPROVAL_ID, request.id)
            putExtra(EXTRA_DECISION, "open_detail")
        }
        val openPending = PendingIntent.getActivity(
            context,
            notifId + 1,
            openDetailIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val denyIntent = Intent(context, ApprovalActionReceiver::class.java).apply {
            action = ACTION_APPROVAL_DECISION
            putExtra(EXTRA_APPROVAL_ID, request.id)
            putExtra(EXTRA_DECISION, "deny")
        }
        val denyPending = PendingIntent.getBroadcast(
            context,
            notifId + 2,
            denyIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val approveIntent = Intent(context, ApprovalActionReceiver::class.java).apply {
            action = ACTION_APPROVAL_DECISION
            putExtra(EXTRA_APPROVAL_ID, request.id)
            putExtra(EXTRA_DECISION, "approve")
        }
        val approvePending = PendingIntent.getBroadcast(
            context,
            notifId + 3,
            approveIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.ic_lock_idle_lock)
            .setContentTitle("${request.agentName} 请求授权 · ${request.riskLevel}")
            .setContentText(request.title)
            .setStyle(
                NotificationCompat.BigTextStyle().bigText(
                    "${request.title}\n命令：${request.commandPreview}\n目录：${request.workspacePath}"
                )
            )
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_MESSAGE)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setContentIntent(openPending)
            .addAction(0, "拒绝拦截", denyPending)
            .addAction(0, "批准执行", approvePending)
            .build()

        NotificationManagerCompat.from(context).notify(notifId, notification)
        return true
    }

    fun cancel(context: Context, approvalId: String) {
        appContextRef = context.applicationContext
        NotificationManagerCompat.from(context).cancel(safeNotifId(approvalId))
    }

    fun cancelInApp(approvalId: String) {
        val ctx = appContextRef ?: return
        NotificationManagerCompat.from(ctx).cancel(safeNotifId(approvalId))
    }
}

class ApprovalActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != ApprovalNotificationManager.ACTION_APPROVAL_DECISION) return
        val id = intent.getStringExtra(ApprovalNotificationManager.EXTRA_APPROVAL_ID) ?: return
        val decision = intent.getStringExtra(ApprovalNotificationManager.EXTRA_DECISION) ?: return
        ApprovalNotificationManager.cancel(context, id)

        // 1. Update live in-process UI immediately if app is alive
        ApprovalEventBus.emit(NotificationApprovalAction(approvalId = id, decision = decision))

        // 2. Also deliver directly to the PC Gateway in background so Lock-Screen taps work even when backgrounded
        val config = GrokLocalStorage.readConnectionConfig(context)
        if (!config.useMockGateway) {
            val pendingResult = goAsync()
            CoroutineScope(Dispatchers.IO).launch {
                try {
                    OkHttpPcGatewayClient().submitApprovalDecision(
                        config = config,
                        approvalId = id,
                        payload = ApprovalDecisionPayload(
                            decision = decision,
                            scope = "once",
                            biometricVerified = false,
                            deviceId = "${Build.MANUFACTURER}-${Build.MODEL}",
                            decidedAtEpochMs = System.currentTimeMillis()
                        )
                    )
                } finally {
                    pendingResult.finish()
                }
            }
        }
    }
}
