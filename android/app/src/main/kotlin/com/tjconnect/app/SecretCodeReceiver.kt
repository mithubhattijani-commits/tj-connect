package com.tjconnect.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Secret-code receiver: dialing *#*#4321#*#* in the phone dialer fires
 * android.provider.Telephony.SECRET_CODE with host "4321", which Android
 * delivers here. We re-enable the launcher alias and bring the app to the
 * foreground, so the app can be recovered without the in-app password.
 */
class SecretCodeReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try {
            AppHideHelper.unhide(context)
            val launch = Intent(context, MainActivity::class.java)
            launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            context.startActivity(launch)
        } catch (_: Exception) {
            // Never crash the system broadcast delivery.
        }
    }
}
