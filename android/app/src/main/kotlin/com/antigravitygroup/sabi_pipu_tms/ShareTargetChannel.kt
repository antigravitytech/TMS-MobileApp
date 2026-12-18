package com.antigravitygroup.sabi_pipu_tms

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * The platform side of lib/core/services/share_target_service.dart: shares
 * waiting in [ShareInbox], live shares as events, and the chat shortcuts.
 */
class ShareTargetChannel(
    private val context: Context,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private val methods = MethodChannel(messenger, METHODS)
    private val events = EventChannel(messenger, EVENTS)
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    init {
        methods.setMethodCallHandler(this)
        events.setStreamHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "takePendingShares" -> result.success(ShareInbox.takeAll())
            "publishContactShortcut" -> {
                val id = call.argument<String>("contactId")
                val fullName = call.argument<String>("fullName")
                if (id.isNullOrBlank() || fullName.isNullOrBlank()) {
                    result.error("invalid_arguments", "contactId and fullName are required", null)
                    return
                }
                val shortName = call.argument<String>("shortName").orEmpty().ifBlank { fullName }
                val avatar = call.argument<String>("avatar")
                inBackground(result) {
                    ContactShortcuts.publish(
                        context,
                        id,
                        shortName,
                        fullName,
                        ContactShortcuts.avatar(avatar),
                    )
                }
            }
            "removeContactShortcut" -> {
                val id = call.argument<String>("contactId")
                if (id.isNullOrBlank()) {
                    result.error("invalid_arguments", "contactId is required", null)
                    return
                }
                inBackground(result) { ContactShortcuts.remove(context, id) }
            }
            "removeAllContactShortcuts" -> inBackground(result) { ContactShortcuts.removeAll(context) }
            else -> result.notImplemented()
        }
    }

    /** Shortcut changes read and write files, so they stay off the UI thread. */
    private fun inBackground(result: MethodChannel.Result, work: () -> Unit) {
        worker.execute {
            val failure = runCatching(work).exceptionOrNull()
            main.post {
                if (failure == null) result.success(null)
                else result.error("shortcut_failed", failure.javaClass.simpleName, null)
            }
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        ShareInbox.attach { share -> events.success(share) }
    }

    override fun onCancel(arguments: Any?) {
        ShareInbox.detach()
    }

    fun dispose() {
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
        ShareInbox.detach()
        worker.shutdown()
    }

    private companion object {
        const val METHODS = "com.antigravitygroup.sabi_pipu_tms/share_target"
        const val EVENTS = "com.antigravitygroup.sabi_pipu_tms/share_target/events"
    }
}
