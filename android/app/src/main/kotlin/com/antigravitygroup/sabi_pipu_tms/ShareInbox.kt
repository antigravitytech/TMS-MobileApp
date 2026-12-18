package com.antigravitygroup.sabi_pipu_tms

import android.os.Handler
import android.os.Looper

/**
 * Shares waiting for Flutter. They go straight to Flutter while it listens,
 * and wait here until it asks for them otherwise, such as on a cold start.
 * Everything but [add] runs on the main thread.
 */
object ShareInbox {
    private val main = Handler(Looper.getMainLooper())
    private val pending = ArrayDeque<Map<String, Any?>>()
    private var listener: ((Map<String, Any?>) -> Unit)? = null

    fun add(share: Map<String, Any?>) {
        main.post {
            val current = listener
            if (current != null) current(share) else pending.addLast(share)
        }
    }

    fun attach(listener: (Map<String, Any?>) -> Unit) {
        this.listener = listener
        while (pending.isNotEmpty()) listener(pending.removeFirst())
    }

    fun detach() {
        listener = null
    }

    fun takeAll(): List<Map<String, Any?>> {
        val all = pending.toList()
        pending.clear()
        return all
    }
}
