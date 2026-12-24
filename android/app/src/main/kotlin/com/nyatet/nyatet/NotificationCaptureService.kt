package com.nyatet.nyatet

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.util.Log
import java.io.IOException

/**
 * F3: menyimpan sementara notifikasi aplikasi target yang memuat nominal.
 * Aplikasi lain dan teks tanpa nominal dibuang di sini. Pembacaan nominal,
 * arah, dan tempat dikerjakan Dart (`lib/domain/notification_parser.dart`).
 */
class NotificationCaptureService : NotificationListenerService() {
    private var last: Pair<String, String>? = null

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        val posted = sbn ?: return
        if (!CapturedNotificationQueue.isTarget(this, posted.packageName)) return
        val notification = posted.notification ?: return
        if (notification.flags and Notification.FLAG_GROUP_SUMMARY != 0) return

        val text = textOf(notification)
        if (!amount.containsMatchIn(text)) return
        // Aplikasi sering memasang ulang notifikasi yang sama persis.
        val signature = posted.key to text
        if (signature == last) return
        last = signature

        try {
            CapturedNotificationQueue.add(this, posted.packageName, text, posted.postTime)
        } catch (e: IOException) {
            // Penyimpanan penuh: jangan menjatuhkan aplikasi. Teks tidak dilog.
            Log.w("Nyatet", "Notifikasi tidak tersimpan: ${e.javaClass.simpleName}")
            return
        }
        NotificationChannelHandler.notifyCaptured()
    }

    private fun textOf(notification: Notification): String {
        val extras = notification.extras
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)
        val body = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)
            ?: extras.getCharSequence(Notification.EXTRA_TEXT)
        return listOfNotNull(title, body)
            .joinToString("\n") { it.toString().trim() }
            .take(MAX_LENGTH)
    }

    private companion object {
        const val MAX_LENGTH = 1000
        val amount = Regex("""\b(rp|idr)\.?\s*\d""", RegexOption.IGNORE_CASE)
    }
}
