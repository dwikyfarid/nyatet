package com.nyatet.nyatet

import android.content.Context
import org.json.JSONException
import org.json.JSONObject
import java.io.File
import java.util.UUID

/**
 * Notifikasi yang menunggu dibaca Dart, satu JSON per baris. Teksnya hanya
 * tinggal di sini sampai aplikasi dibuka, dan berkasnya di luar cadangan
 * Google (`noBackupFilesDir`).
 */
object CapturedNotificationQueue {
    private const val MAX_ENTRIES = 500
    private const val PREFS = "nyatet.notifications"
    private const val TARGETS = "targets"

    /** Sama dengan `kCapturedApps` di Dart; dipakai sebelum app pertama dibuka. */
    private val defaultTargets = setOf(
        "com.bca.mybca.omni.android",
        "id.bmri.livin",
        "com.gojek.gopay",
    )

    private fun file(context: Context) =
        File(context.noBackupFilesDir, "captured_notifications.jsonl")

    fun isTarget(context: Context, packageName: String): Boolean {
        val stored = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getStringSet(TARGETS, null)
        return packageName in (stored ?: defaultTargets)
    }

    fun setTargets(context: Context, packages: Collection<String>) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().putStringSet(TARGETS, packages.toSet()).apply()
    }

    @Synchronized
    fun add(context: Context, packageName: String, text: String, postedAt: Long) {
        val entry = JSONObject()
            .put("id", UUID.randomUUID().toString())
            .put("package", packageName)
            .put("text", text)
            .put("postedAt", postedAt)
        write(context, (read(context) + entry).takeLast(MAX_ENTRIES))
    }

    @Synchronized
    fun pending(context: Context): List<Map<String, Any>> = read(context).map {
        mapOf(
            "id" to it.getString("id"),
            "package" to it.getString("package"),
            "text" to it.getString("text"),
            "postedAt" to it.getLong("postedAt"),
        )
    }

    @Synchronized
    fun remove(context: Context, ids: Set<String>) {
        write(context, read(context).filterNot { it.getString("id") in ids })
    }

    private fun read(context: Context): List<JSONObject> {
        val file = file(context)
        if (!file.exists()) return emptyList()
        return file.readLines().mapNotNull { line ->
            try {
                JSONObject(line)
            } catch (e: JSONException) {
                null // Baris terpotong (HP mati saat menulis) dilewati.
            }
        }
    }

    private fun write(context: Context, entries: List<JSONObject>) {
        val file = file(context)
        if (entries.isEmpty()) {
            file.delete()
            return
        }
        val temp = File(file.path + ".tmp")
        temp.writeText(entries.joinToString("\n"))
        if (!temp.renameTo(file)) throw java.io.IOException("Antrean gagal disimpan")
    }
}
