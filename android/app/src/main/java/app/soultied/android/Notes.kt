package app.soultied.android

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import com.google.firebase.messaging.FirebaseMessaging
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import org.json.JSONArray
import org.json.JSONObject

/** Notifications: what your person did (from Soultied's server) and this phone's own little reminders. */
object Notes {
    private const val ROOM = "soultied"
    private fun channel(c: Context) = c.getSystemService(NotificationManager::class.java).also { it.createNotificationChannel(NotificationChannel(ROOM, "From your person", NotificationManager.IMPORTANCE_DEFAULT)); it.createNotificationChannel(NotificationChannel("reminder", "Reminders", NotificationManager.IMPORTANCE_DEFAULT)) }

    fun start(p: Phone) { channel(MainActivity.app); if (Cloud.ready(MainActivity.app)) FirebaseMessaging.getInstance().token.addOnSuccessListener { p.say("push", JSONObject().put("token", it)) } }
    fun status(c: Context, asked: Boolean) = if (Build.VERSION.SDK_INT >= 33) { if (c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) "yes" else if (asked) "no" else "ask" } else if (c.getSystemService(NotificationManager::class.java).areNotificationsEnabled()) "yes" else "no"

    fun show(c: Context, id: String, title: String, body: String, open: String, room: String = ROOM) {
        val go = PendingIntent.getActivity(c, id.hashCode(), Intent(c, MainActivity::class.java).putExtra("open", open).setAction(id), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val n = NotificationCompat.Builder(c, room).setSmallIcon(R.drawable.heart_small).setColor(0xFFC96A55.toInt()).setContentTitle(title).setContentText(body).setStyle(NotificationCompat.BigTextStyle().bigText(body)).setContentIntent(go).setAutoCancel(true).build()
        channel(c).notify(id.hashCode(), n)
    }

    /** the reminders for the days ahead: the old ones taken back, these put in their place */
    fun plan(c: Context, l: JSONArray) {
        val m = c.getSystemService(AlarmManager::class.java); val kept = c.getSharedPreferences("reminders", 0)
        fun at(id: String, x: JSONObject?) = PendingIntent.getBroadcast(c, id.hashCode(), Intent(c, Nudge::class.java).setAction(id).apply { x?.let { putExtra("title", it.getString("title")); putExtra("body", it.getString("body")); putExtra("open", it.getString("open")) } }, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        for (id in kept.getStringSet("ids", emptySet())!!) m.cancel(at(id, null))
        val ids = HashSet<String>()
        for (i in 0 until l.length()) { val x = l.getJSONObject(i); val t = x.getDouble("at").toLong(); if (t > System.currentTimeMillis()) { ids.add(x.getString("id")); m.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, t, at(x.getString("id"), x)) } }
        kept.edit().putStringSet("ids", ids).apply()
    }
}

class Nudge : BroadcastReceiver() { override fun onReceive(c: Context, i: Intent) { Notes.show(c, i.action ?: "reminder", i.getStringExtra("title") ?: return, i.getStringExtra("body") ?: "", i.getStringExtra("open") ?: "home", "reminder") } }

/** what arrives while the app's open is in the room already, so nothing shows (the same as on an iPhone); a new address goes to Swift */
class Letters : FirebaseMessagingService() {
    override fun onNewToken(t: String) { MainActivity.now?.phone?.say("push", JSONObject().put("token", t)) }
    override fun onMessageReceived(m: RemoteMessage) {}
}
