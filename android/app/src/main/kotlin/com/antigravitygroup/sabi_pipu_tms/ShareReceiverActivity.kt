package com.antigravitygroup.sabi_pipu_tms

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import kotlin.concurrent.thread

/**
 * Receives ACTION_SEND and ACTION_SEND_MULTIPLE from the share sheet,
 * including a tapped person (EXTRA_SHORTCUT_ID). It has no screen: it copies
 * the shared files while it still holds their read permission, hands the
 * share to [ShareInbox] and brings the app's own task to the front, so the
 * one Flutter instance opens the chat.
 */
class ShareReceiverActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState != null) {
            finish()
            return
        }
        val incoming = intent
        thread(name = "share-copy") {
            val share = runCatching {
                SharedContentReader.read(applicationContext, incoming)
            }.getOrNull()
            runOnUiThread {
                if (share != null) {
                    ShareInbox.add(share)
                    startActivity(
                        Intent(this, MainActivity::class.java).addFlags(
                            Intent.FLAG_ACTIVITY_NEW_TASK or
                                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                                Intent.FLAG_ACTIVITY_SINGLE_TOP,
                        ),
                    )
                }
                finish()
            }
        }
    }
}
