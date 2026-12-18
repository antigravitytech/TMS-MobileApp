package com.antigravitygroup.sabi_pipu_tms

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.util.Base64
import androidx.core.app.Person
import androidx.core.content.LocusIdCompat
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import androidx.core.graphics.drawable.IconCompat
import java.io.ByteArrayOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.UUID

/**
 * Chats offered in the share sheet's Direct Share row (and the launcher's
 * shortcut menu) as long-lived sharing shortcuts. The category matches the
 * share targets in res/xml/shortcuts.xml.
 */
object ContactShortcuts {
    private const val CATEGORY = "com.antigravitygroup.sabi_pipu_tms.category.SHARE_TARGET"
    private const val ACTION_OPEN_CHAT = "com.antigravitygroup.sabi_pipu_tms.action.OPEN_CHAT"
    private const val EXTRA_CONTACT = "com.antigravitygroup.sabi_pipu_tms.extra.CONTACT_ID"
    private const val SEND_MESSAGE = "actions.intent.SEND_MESSAGE"
    private const val SHORT_LABEL = 25
    private const val AVATAR_PX = 256
    private const val MAX_AVATAR_BYTES = 2 * 1024 * 1024
    private const val TIMEOUT_MS = 5000

    /** Adds the chat, or moves it to the front after a new message. */
    fun publish(context: Context, id: String, shortName: String, fullName: String, avatar: Bitmap?) {
        val icon = avatar?.let(IconCompat::createWithAdaptiveBitmap)
            ?: IconCompat.createWithResource(context, R.mipmap.ic_launcher)
        val person = Person.Builder().setKey(id).setName(fullName).setIcon(icon).build()
        val open = Intent(context, MainActivity::class.java)
            .setAction(ACTION_OPEN_CHAT)
            .putExtra(EXTRA_CONTACT, id)
        val shortcut = ShortcutInfoCompat.Builder(context, id)
            .setShortLabel(shortName.take(SHORT_LABEL))
            .setLongLabel(fullName)
            .setIcon(icon)
            .setIntent(open)
            .setLongLived(true)
            .setPerson(person)
            .setLocusId(LocusIdCompat(id))
            .setCategories(setOf(CATEGORY))
            .addCapabilityBinding(SEND_MESSAGE)
            .build()
        ShortcutManagerCompat.pushDynamicShortcut(context, shortcut)
    }

    /** Withdraws a deleted or hidden chat, including cached copies. */
    fun remove(context: Context, id: String) {
        ShortcutManagerCompat.removeLongLivedShortcuts(context, listOf(id))
    }

    fun removeAll(context: Context) {
        val ids = ShortcutManagerCompat.getShortcuts(
            context,
            ShortcutManagerCompat.FLAG_MATCH_DYNAMIC or ShortcutManagerCompat.FLAG_MATCH_CACHED,
        ).map { it.id }
        ShortcutManagerCompat.removeAllDynamicShortcuts(context)
        if (ids.isNotEmpty()) ShortcutManagerCompat.removeLongLivedShortcuts(context, ids)
    }

    /** The share for a chat shortcut tapped in the launcher, if it was one. */
    fun openedChat(intent: Intent?): Map<String, Any?>? {
        if (intent?.action != ACTION_OPEN_CHAT) return null
        val id = intent.getStringExtra(EXTRA_CONTACT)?.takeIf { it.isNotBlank() } ?: return null
        return mapOf(
            "id" to UUID.randomUUID().toString(),
            "contactId" to id,
            "text" to "",
            "files" to emptyList<Map<String, Any?>>(),
        )
    }

    /**
     * A square avatar from base64 image data or an https URL, or null so the
     * app icon is used. Call it off the main thread.
     */
    fun avatar(raw: String?): Bitmap? {
        if (raw.isNullOrBlank()) return null
        val bytes = runCatching {
            if (raw.startsWith("https://")) download(raw)
            else Base64.decode(raw.substringAfter("base64,"), Base64.DEFAULT)
        }.getOrNull() ?: return null
        val bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size) ?: return null
        val side = minOf(bitmap.width, bitmap.height)
        val square = Bitmap.createBitmap(
            bitmap,
            (bitmap.width - side) / 2,
            (bitmap.height - side) / 2,
            side,
            side,
        )
        return if (side <= AVATAR_PX) square
        else Bitmap.createScaledBitmap(square, AVATAR_PX, AVATAR_PX, true)
    }

    private fun download(url: String): ByteArray? {
        val connection = URL(url).openConnection() as HttpURLConnection
        connection.connectTimeout = TIMEOUT_MS
        connection.readTimeout = TIMEOUT_MS
        return try {
            if (connection.responseCode !in 200..299) return null
            connection.inputStream.use { input ->
                val output = ByteArrayOutputStream()
                val buffer = ByteArray(8192)
                var total = 0
                while (true) {
                    val read = input.read(buffer)
                    if (read < 0) break
                    total += read
                    if (total > MAX_AVATAR_BYTES) return null
                    output.write(buffer, 0, read)
                }
                output.toByteArray()
            }
        } finally {
            connection.disconnect()
        }
    }
}
