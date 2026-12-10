package hu.grafit.notifications

import android.content.Context

/** Diagnostics contain timestamps and generic errors, never tokens or school records. */
data class BackgroundNotificationStatus(val lastAttempt: Long, val lastSuccess: Long, val error: String) {
    companion object {
        const val PREFERENCES = "background_notification_status"
        fun read(context: Context): BackgroundNotificationStatus = context.getSharedPreferences(PREFERENCES, 0).let {
            BackgroundNotificationStatus(it.getLong("attempt", 0), it.getLong("success", 0), it.getString("error", "").orEmpty())
        }
        fun attempt(context: Context) { context.getSharedPreferences(PREFERENCES, 0).edit().putLong("attempt", System.currentTimeMillis()).putString("error", "").apply() }
        fun success(context: Context) { context.getSharedPreferences(PREFERENCES, 0).edit().putLong("success", System.currentTimeMillis()).putString("error", "").apply() }
        fun failure(context: Context, message: String) { context.getSharedPreferences(PREFERENCES, 0).edit().putString("error", message).apply() }
    }
}
