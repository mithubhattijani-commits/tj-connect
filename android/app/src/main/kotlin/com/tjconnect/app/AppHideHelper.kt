package com.tjconnect.app

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager

/**
 * Hides the app by disabling the launcher alias (LauncherAlias) instead of
 * the real MainActivity, so the app keeps running normally while its icon
 * disappears from the launcher. Dialing *#*#4321#*#* re-enables it via
 * [SecretCodeReceiver].
 */
object AppHideHelper {
    private const val ALIAS_CLASS = "com.tjconnect.app.LauncherAlias"

    fun isHidden(pm: PackageManager, ctx: Context): Boolean {
        return try {
            pm.getComponentEnabledSetting(ComponentName(ctx, ALIAS_CLASS)) ==
                PackageManager.COMPONENT_ENABLED_STATE_DISABLED
        } catch (_: Exception) {
            false
        }
    }

    fun hide(ctx: Context) {
        ctx.packageManager.setComponentEnabledSetting(
            ComponentName(ctx, ALIAS_CLASS),
            PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
            PackageManager.DONT_KILL_APP
        )
    }

    fun unhide(ctx: Context) {
        ctx.packageManager.setComponentEnabledSetting(
            ComponentName(ctx, ALIAS_CLASS),
            PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
            PackageManager.DONT_KILL_APP
        )
    }
}
