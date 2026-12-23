package com.example.tvallstream

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log

class BootReceiver : BroadcastReceiver() {

    override fun onReceive(
        context: Context,
        intent: Intent
    ) {
        Log.i("TVAllstreamBoot", "EVENT_RECEIVED: ${intent.action}")

        if (intent.action != Intent.ACTION_BOOT_COMPLETED) {
            return
        }

        val prefs = context.getSharedPreferences(
            "tvallstream_boot",
            Context.MODE_PRIVATE
        )

        val enabled = prefs.getBoolean("enabled", false)

        Log.i("TVAllstreamBoot", "AUTO_START_ENABLED: $enabled")

        if (!enabled) {
            return
        }

        try {
            val launch = Intent(
                context,
                MainActivity::class.java
            ).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP)
            }

            Log.i("TVAllstreamBoot", "START_ATTEMPT")

            context.startActivity(launch)

            Log.i("TVAllstreamBoot", "START_REQUESTED")

        } catch (error: Exception) {
            Log.w(
                "TVAllstreamBoot",
                "START_FAILED: ${error.javaClass.simpleName}"
            )
        }
    }
}