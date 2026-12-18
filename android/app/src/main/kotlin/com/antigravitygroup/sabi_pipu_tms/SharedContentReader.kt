package com.antigravitygroup.sabi_pipu_tms

import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import android.webkit.MimeTypeMap
import androidx.core.content.IntentCompat
import androidx.core.content.pm.ShortcutManagerCompat
import java.io.File
import java.util.UUID

/**
 * Turns a share intent into the map Flutter reads: `id`, `contactId`,
 * `text` and `files` (`path`, `name`, `mimeType`, `size`). Shared files
 * are copied into `cache/shared_content/<id>/` with their names and types.
 */
object SharedContentReader {
    /** A chat message takes up to ten files. */
    private const val MAX_FILES = 10
    private const val FOLDER = "shared_content"
    private const val MAX_AGE_MS = 24L * 60 * 60 * 1000
    private const val MAX_NAME = 120
    private val unsafeName = Regex("[\\\\/:*?\"<>|\\x00-\\x1f]")

    fun read(context: Context, intent: Intent): Map<String, Any?>? {
        val action = intent.action
        if (action != Intent.ACTION_SEND && action != Intent.ACTION_SEND_MULTIPLE) return null
        prune(context)
        val id = UUID.randomUUID().toString()
        val folder = File(File(context.cacheDir, FOLDER), id)
        val files = streams(intent, action)
            .filter { isReadable(context, it) }
            .take(MAX_FILES)
            .mapIndexedNotNull { index, uri -> copy(context, uri, folder, index, intent.type) }
        if (files.isEmpty()) folder.deleteRecursively()
        val text = text(intent)
        val contact = intent.getStringExtra(ShortcutManagerCompat.EXTRA_SHORTCUT_ID)
        if (text.isEmpty() && files.isEmpty() && contact.isNullOrBlank()) return null
        return mapOf(
            "id" to id,
            "contactId" to contact,
            "text" to text,
            "files" to files,
        )
    }

    /** The subject (often a page title) and the text or link. */
    private fun text(intent: Intent): String {
        val body = intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()?.trim()
            ?: clipText(intent)
        val subject = intent.getStringExtra(Intent.EXTRA_SUBJECT)?.trim()
        return listOfNotNull(
            subject?.takeIf { it.isNotEmpty() && body?.contains(it) != true },
            body?.takeIf { it.isNotEmpty() },
        ).joinToString("\n")
    }

    private fun clipText(intent: Intent): String? {
        val clip = intent.clipData ?: return null
        return (0 until clip.itemCount)
            .mapNotNull { clip.getItemAt(it).text?.toString()?.trim() }
            .filter { it.isNotEmpty() }
            .joinToString("\n")
            .takeIf { it.isNotEmpty() }
    }

    private fun streams(intent: Intent, action: String): List<Uri> {
        val uris = LinkedHashSet<Uri>()
        if (action == Intent.ACTION_SEND) {
            IntentCompat.getParcelableExtra(intent, Intent.EXTRA_STREAM, Uri::class.java)
                ?.let(uris::add)
        } else {
            IntentCompat.getParcelableArrayListExtra(intent, Intent.EXTRA_STREAM, Uri::class.java)
                ?.let(uris::addAll)
        }
        intent.clipData?.let { clip ->
            for (i in 0 until clip.itemCount) clip.getItemAt(i).uri?.let(uris::add)
        }
        return uris.toList()
    }

    /**
     * Only content another app shares through a content provider. A
     * `file://` link, or one into this app's own providers, could otherwise
     * be used to send this app's private files into a chat.
     */
    private fun isReadable(context: Context, uri: Uri): Boolean {
        if (uri.scheme != ContentResolver.SCHEME_CONTENT) return false
        val authority = uri.authority ?: return false
        return !authority.startsWith(context.packageName)
    }

    private fun copy(
        context: Context,
        uri: Uri,
        folder: File,
        index: Int,
        sharedType: String?,
    ): Map<String, Any?>? {
        val resolver = context.contentResolver
        var target: File? = null
        return try {
            val mime = resolver.getType(uri)
                ?: sharedType?.takeIf { !it.contains('*') }
                ?: "application/octet-stream"
            folder.mkdirs()
            val file = unique(folder, fileName(resolver, uri, mime, index))
            target = file
            val input = resolver.openInputStream(uri) ?: return null
            input.use { source -> file.outputStream().use { source.copyTo(it) } }
            mapOf(
                "path" to file.absolutePath,
                "name" to file.name,
                "mimeType" to mime,
                "size" to file.length(),
            )
        } catch (_: Exception) {
            // Unreadable or revoked: drop any partial copy and send the rest.
            target?.delete()
            null
        }
    }

    private fun fileName(resolver: ContentResolver, uri: Uri, mime: String, index: Int): String {
        val display = runCatching {
            resolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { cursor -> if (cursor.moveToFirst()) cursor.getString(0) else null }
        }.getOrNull() ?: uri.lastPathSegment?.substringAfterLast('/')
        var name = sanitize(display) ?: "shared_${index + 1}"
        if (!name.contains('.')) {
            MimeTypeMap.getSingleton().getExtensionFromMimeType(mime)?.let { name = "$name.$it" }
        }
        return name
    }

    private fun sanitize(raw: String?): String? {
        var name = raw?.replace(unsafeName, "_")?.trim()?.trimStart('.') ?: return null
        if (name.length > MAX_NAME) {
            val extension = name.substringAfterLast('.', "").takeIf { it.length in 1..10 }
            name = name.substringBeforeLast('.').take(MAX_NAME - 11) +
                (extension?.let { ".$it" } ?: "")
        }
        return name.takeIf { it.isNotEmpty() }
    }

    private fun unique(folder: File, name: String): File {
        var file = File(folder, name)
        var copy = 2
        while (file.exists()) {
            val base = name.substringBeforeLast('.')
            val extension = name.substringAfterLast('.', "")
            file = File(folder, if (extension.isEmpty()) "$base ($copy)" else "$base ($copy).$extension")
            copy++
        }
        return file
    }

    /** Shares not sent within a day are deleted. */
    private fun prune(context: Context) {
        val cutoff = System.currentTimeMillis() - MAX_AGE_MS
        File(context.cacheDir, FOLDER).listFiles()
            ?.filter { it.lastModified() < cutoff }
            ?.forEach { it.deleteRecursively() }
    }
}
