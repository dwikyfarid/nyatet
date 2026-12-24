package com.nyatet.nyatet

import android.app.Activity
import android.content.ComponentName
import android.content.Intent
import android.os.Build
import android.provider.Settings
import android.service.notification.NotificationListenerService
import androidx.core.app.NotificationManagerCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/** Channel `nyatet/notifications`: izin, Pengaturan, dan antrean tangkapan. */
object NotificationChannelHandler {
    private var channel: MethodChannel? = null

    fun attach(activity: Activity, messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, "nyatet/notifications").apply {
            setMethodCallHandler { call, result ->
                try {
                    handle(activity, call, result)
                } catch (e: Exception) {
                    result.error("NOTIFICATIONS_FAILED", e.javaClass.simpleName, null)
                }
            }
        }
        // Setelah app diperbarui, Android kadang tidak mengikat ulang layanan.
        if (hasAccess(activity)) {
            NotificationListenerService.requestRebind(component(activity))
        }
    }

    fun detach() {
        channel?.setMethodCallHandler(null)
        channel = null
    }

    /** Dipanggil layanan di main thread; tanpa app terbuka tidak ada efek. */
    fun notifyCaptured() {
        channel?.invokeMethod("captured", null)
    }

    private fun handle(activity: Activity, call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "hasAccess" -> result.success(hasAccess(activity))
            "openSettings" -> {
                openSettings(activity)
                result.success(null)
            }
            "pending" -> result.success(CapturedNotificationQueue.pending(activity))
            "acknowledge" -> {
                val ids = call.argument<List<String>>("ids").orEmpty()
                CapturedNotificationQueue.remove(activity, ids.toSet())
                result.success(null)
            }
            "setTargets" -> {
                val packages = call.argument<List<String>>("packages").orEmpty()
                CapturedNotificationQueue.setTargets(activity, packages)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun component(activity: Activity) =
        ComponentName(activity, NotificationCaptureService::class.java)

    private fun hasAccess(activity: Activity) =
        activity.packageName in
            NotificationManagerCompat.getEnabledListenerPackages(activity)

    private fun openSettings(activity: Activity) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val detail = Intent(Settings.ACTION_NOTIFICATION_LISTENER_DETAIL_SETTINGS)
                .putExtra(
                    Settings.EXTRA_NOTIFICATION_LISTENER_COMPONENT_NAME,
                    component(activity).flattenToString(),
                )
            try {
                activity.startActivity(detail)
                return
            } catch (e: RuntimeException) {
                // Sebagian HP tidak punya (atau menolak) layar per aplikasi.
            }
        }
        activity.startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
    }
}
