package app.soultied.android

import android.Manifest
import android.app.Activity
import android.app.AlertDialog
import android.app.DatePickerDialog
import android.app.TimePickerDialog
import android.content.*
import android.content.pm.ActivityInfo
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import android.media.AudioManager
import android.media.MediaMetadataRetriever
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.*
import android.provider.MediaStore
import android.provider.Settings
import android.util.Base64
import android.view.WindowManager
import androidx.core.content.FileProvider
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.Calendar

/** What Swift asks of the phone (Host.ask and Remote.call in swift/Sources). An answer goes back with Native.answer. */
class Phone(private val a: MainActivity) {
    private val cloud by lazy { Cloud(a) }
    private val sounds = Sounds.also { it.phone = this }
    private val buzzer = if (Build.VERSION.SDK_INT >= 31) a.getSystemService(VibratorManager::class.java).defaultVibrator else @Suppress("DEPRECATION") a.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator

    fun say(what: String, d: JSONObject) = a.runOnUiThread { Native.say(what.toByteArray(), d.toString().toByteArray()); a.stage.wake() }
    fun answer(id: Int, d: JSONObject) = a.runOnUiThread { Native.answer(id, d.toString().toByteArray()); a.stage.wake() }
    fun front(on: Boolean) { sounds.front(on) }

    fun fact(what: String, with: String): String? = when (what) {
        "mic" -> had(Manifest.permission.RECORD_AUDIO, "mic")
        "place" -> had(Manifest.permission.ACCESS_COARSE_LOCATION, "place")
        "other-audio" -> if (a.getSystemService(AudioManager::class.java).isMusicActive && !sounds.playing) "1" else "0"
        "audio-length" -> try { MediaMetadataRetriever().run { setDataSource(with); val s = extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION); release(); s?.toDoubleOrNull()?.let { (it / 1000).toString() } } } catch (e: Exception) { null }
        "wifi" -> a.getSystemService(ConnectivityManager::class.java).let { c -> if (c.getNetworkCapabilities(c.activeNetwork)?.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED) == true) "1" else "0" }
        "still" -> if (Settings.Global.getFloat(a.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f) "1" else "0"
        "clipboard" -> a.getSystemService(ClipboardManager::class.java).primaryClip?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.coerceToText(a)?.toString()
        else -> null
    }
    private val kept get() = a.getSharedPreferences("phone", 0)
    private fun had(p: String, n: String) = if (a.checkSelfPermission(p) == PackageManager.PERMISSION_GRANTED) "1" else if (kept.getBoolean("asked-$n", false)) "0" else ""

    fun ask(what: String, with: String) {
        when (what) {
            "buzz" -> buzz(with)
            "copy" -> a.getSystemService(ClipboardManager::class.java).setPrimaryClip(ClipData.newPlainText("Soultied", with))
            "awake" -> if (with == "1") a.window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON) else a.window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            "open" -> open(with)
            "say" -> a.stage.announceForAccessibility(with)
            "share" -> a.startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, with), null))
            "choose" -> choose(JSONObject(with))
            "date" -> date(with.split("|"))
            "keyboard" -> a.boxes.hide()
            "synth" -> sounds.synth(with == "1")
            "mix" -> with.split(",").map { it.toFloat() }.let { sounds.mix(it[0], it[1], it[2]) }
            "turn" -> { val m = with.toInt(); val up = m and 2 != 0; val side = m and 24 != 0; a.requestedOrientation = if (up && side) ActivityInfo.SCREEN_ORIENTATION_USER else if (side) ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE else ActivityInfo.SCREEN_ORIENTATION_PORTRAIT }
            "statusbar" -> androidx.core.view.WindowCompat.getInsetsController(a.window, a.window.decorView).let { c -> if (with == "0") c.hide(androidx.core.view.WindowInsetsCompat.Type.statusBars()) else c.show(androidx.core.view.WindowInsetsCompat.Type.statusBars()) }
            "defer", "review" -> {}
            else -> if (what.startsWith("call:")) call(what.drop(5), JSONObject(with))
        }
    }

    private fun call(what: String, d: JSONObject) {
        val id = d.getInt("_id"); val done = { r: JSONObject -> answer(id, r) }
        try {
            when {
                what.startsWith("cloud.") || what.startsWith("auth.") -> cloud.run(what, d, done)
                what == "web" -> a.pages.run(d, done)
                what == "player" -> { sounds.player(d); done(JSONObject()) }
                what == "loop" -> { sounds.loop(d); done(JSONObject()) }
                what == "recorder" -> sounds.record(d, done)
                what == "permission" -> permit(d.getString("what"), done)
                what == "place" -> place(done)
                what == "photo" -> a.open(if (Build.VERSION.SDK_INT >= 33) Intent(MediaStore.ACTION_PICK_IMAGES).setType("image/*") else Intent(Intent.ACTION_GET_CONTENT).setType("image/*").addCategory(Intent.CATEGORY_OPENABLE)) { r ->
                    val u = r.data?.data; if (r.resultCode != Activity.RESULT_OK || u == null) done(JSONObject()) else Thread { val f = File(shared(), "photo-${System.nanoTime()}"); try { a.contentResolver.openInputStream(u)!!.use { i -> f.outputStream().use { i.copyTo(it) } }; done(JSONObject().put("path", f.path)) } catch (e: Exception) { done(JSONObject()) } }.start()
                }
                what == "camera" -> { val f = File(shared(), "snap.jpg"); f.delete(); val u = FileProvider.getUriForFile(a, "app.soultied.android.files", f)
                    a.open(Intent(MediaStore.ACTION_IMAGE_CAPTURE).putExtra(MediaStore.EXTRA_OUTPUT, u).addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION)) { r -> if (r.resultCode == Activity.RESULT_OK && f.length() > 0) Thread { done(JSONObject().put("data", Base64.encodeToString(f.readBytes(), Base64.NO_WRAP))) }.start() else done(JSONObject()) } }
                what == "share-picture" -> { val f = File(shared(), "soultied.png"); f.writeBytes(Base64.decode(d.getString("png"), 0)); val u = FileProvider.getUriForFile(a, "app.soultied.android.files", f)
                    a.startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).setType("image/png").putExtra(Intent.EXTRA_STREAM, u).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION), null)); done(JSONObject()) }
                what == "push.start" -> { Notes.start(this); done(JSONObject()) }
                what == "push.status" -> done(JSONObject().put("status", Notes.status(a, kept.getBoolean("asked-push", false))))
                what == "push.plan" -> { Notes.plan(a, d.getJSONArray("list")); done(JSONObject()) }
                else -> done(JSONObject().put("error", "nobody knows how to $what"))
            }
        } catch (e: Exception) { android.util.Log.e("soultied", what, e); done(JSONObject().put("error", e.localizedMessage ?: "That didn’t work")) }
    }
    private fun shared() = File(a.cacheDir, "shared").apply { mkdirs() }

    private fun permit(n: String, done: (JSONObject) -> Unit) {
        val p = when (n) { "mic" -> Manifest.permission.RECORD_AUDIO; "place" -> Manifest.permission.ACCESS_COARSE_LOCATION; else -> if (Build.VERSION.SDK_INT >= 33) Manifest.permission.POST_NOTIFICATIONS else null }
        kept.edit().putBoolean("asked-$n", true).apply()
        if (p == null) done(JSONObject().put("ok", true)) else a.ask(p) { done(JSONObject().put("ok", it.values.all { v -> v })) }
    }

    private fun place(done: (JSONObject) -> Unit) {
        val m = a.getSystemService(LocationManager::class.java); var said = false
        fun got(l: Location?) { if (said) return; said = true; done(if (l == null) JSONObject().put("error", "nowhere") else JSONObject().put("lat", l.latitude).put("lon", l.longitude)) }
        if (a.checkSelfPermission(Manifest.permission.ACCESS_COARSE_LOCATION) != PackageManager.PERMISSION_GRANTED) return got(null)
        val by = m.getProviders(true).filter { it != LocationManager.GPS_PROVIDER }
        by.mapNotNull { m.getLastKnownLocation(it) }.maxByOrNull { it.time }?.takeIf { System.currentTimeMillis() - it.time < 86_400_000 }?.let { return got(it) }
        val p = by.firstOrNull { it == LocationManager.NETWORK_PROVIDER } ?: by.firstOrNull() ?: return got(null)
        if (Build.VERSION.SDK_INT >= 30) m.getCurrentLocation(p, null, a.mainExecutor) { got(it) } else @Suppress("DEPRECATION") m.requestSingleUpdate(p, { got(it) }, Looper.getMainLooper())
        a.stage.postDelayed({ got(null) }, 15000)
    }

    private fun open(s: String) {
        val i = when { s.startsWith("app-settings:") -> Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + a.packageName)); s.startsWith("app-notifications:") -> Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, a.packageName); else -> Intent(Intent.ACTION_VIEW, Uri.parse(s)) }
        try { a.startActivity(i) } catch (e: ActivityNotFoundException) { android.widget.Toast.makeText(a, "Nothing on this phone opens that", android.widget.Toast.LENGTH_SHORT).show() }
    }

    private fun buzz(s: String) {
        if (!buzzer.hasVibrator()) return
        val e = when (s) {
            "tick" -> if (Build.VERSION.SDK_INT >= 29) VibrationEffect.createPredefined(VibrationEffect.EFFECT_TICK) else VibrationEffect.createOneShot(8, 70)
            "light", "soft" -> if (Build.VERSION.SDK_INT >= 29) VibrationEffect.createPredefined(VibrationEffect.EFFECT_TICK) else VibrationEffect.createOneShot(10, 90)
            "heavy", "rigid" -> if (Build.VERSION.SDK_INT >= 29) VibrationEffect.createPredefined(VibrationEffect.EFFECT_HEAVY_CLICK) else VibrationEffect.createOneShot(26, 220)
            "success" -> VibrationEffect.createWaveform(longArrayOf(0, 14, 90, 22), intArrayOf(0, 110, 0, 190), -1)
            "error" -> VibrationEffect.createWaveform(longArrayOf(0, 20, 60, 20, 60, 30), intArrayOf(0, 180, 0, 180, 0, 230), -1)
            else -> if (Build.VERSION.SDK_INT >= 29) VibrationEffect.createPredefined(VibrationEffect.EFFECT_CLICK) else VibrationEffect.createOneShot(16, 150)
        }
        buzzer.vibrate(e)
    }

    /** a question with buttons (role 0 cancels, 1 deletes something) */
    private fun choose(d: JSONObject) {
        val id = d.getInt("id"); val l = d.getJSONArray("items"); val items = (0 until l.length()).map { l.getJSONObject(it) }; var told = false
        fun pick(i: Int) { if (!told) { told = true; Native.chosen(id, i); a.stage.wake() } }
        val b = AlertDialog.Builder(a, android.R.style.Theme_Material_Light_Dialog_Alert); val t = d.getString("title"); val m = d.getString("message"); if (t.isNotEmpty()) b.setTitle(t)
        val stop = items.indexOfFirst { it.getInt("role") == 0 }; val rest = items.indices.filter { it != stop }
        if (rest.size <= 1 || m.isNotEmpty() && rest.size <= 2) {
            if (m.isNotEmpty()) b.setMessage(m)
            rest.getOrNull(0)?.let { b.setPositiveButton(items[it].getString("title")) { _, _ -> pick(it) } }; rest.getOrNull(1)?.let { b.setNeutralButton(items[it].getString("title")) { _, _ -> pick(it) } }
        } else { if (m.isNotEmpty()) b.setTitle(if (t.isEmpty()) m else "$t\n$m"); b.setItems(rest.map { items[it].getString("title") }.toTypedArray()) { _, i -> pick(rest[i]) } }
        if (stop >= 0) b.setNegativeButton(items[stop].getString("title")) { _, _ -> pick(stop) }
        b.setOnDismissListener { pick(-1) }; b.show()
    }

    private fun date(p: List<String>) {
        val id = p[0].toInt(); val c = Calendar.getInstance().apply { timeInMillis = p[1].toLong() }; val kinds = p[4].toInt()
        fun done() { Native.dated(id, c.timeInMillis.toDouble()); a.stage.wake() }
        fun time() = TimePickerDialog(a, { _, h, m -> c.set(Calendar.HOUR_OF_DAY, h); c.set(Calendar.MINUTE, m); done() }, c.get(Calendar.HOUR_OF_DAY), c.get(Calendar.MINUTE), android.text.format.DateFormat.is24HourFormat(a)).show()
        if (kinds and 1 != 0) DatePickerDialog(a, { _, y, m, d -> c.set(y, m, d); if (kinds and 2 != 0) time() else done() }, c.get(Calendar.YEAR), c.get(Calendar.MONTH), c.get(Calendar.DAY_OF_MONTH)).apply { p[2].toLongOrNull()?.let { datePicker.minDate = it }; p[3].toLongOrNull()?.let { datePicker.maxDate = it } }.show() else time()
    }
    @Suppress("unused") private val none = JSONArray()
}
