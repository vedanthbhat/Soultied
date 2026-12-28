package app.soultied.android

import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.system.Os
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.widget.FrameLayout
import androidx.activity.ComponentActivity
import androidx.activity.OnBackPressedCallback
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import java.io.File
import java.security.KeyStore
import java.util.Base64
import java.util.TimeZone

/** The one window: web pages at the back, the app's own drawing over them, and the text boxes on top. */
class MainActivity : ComponentActivity() {
    companion object {
        @Volatile var now: MainActivity? = null
        lateinit var app: Context
        private var begun = false
    }

    lateinit var stage: StageView
    lateinit var boxes: Boxes
    lateinit var pages: Pages
    lateinit var phone: Phone
    private var got: ((Map<String, Boolean>) -> Unit)? = null
    private var result: ((androidx.activity.result.ActivityResult) -> Unit)? = null
    private val permit = registerForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { got?.invoke(it); got = null }
    private val open = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { val r = result; result = null; r?.invoke(it) }
    fun ask(vararg p: String, then: (Map<String, Boolean>) -> Unit) { got = then; permit.launch(arrayOf(*p)) }
    fun open(i: Intent, then: (androidx.activity.result.ActivityResult) -> Unit) { result = then; try { open.launch(i) } catch (e: Exception) { result = null; then(androidx.activity.result.ActivityResult(RESULT_CANCELED, null)) } }

    override fun onCreate(b: Bundle?) {
        super.onCreate(b)
        // (Swift lives as long as the app does: a second window takes the first one's place)
        now = this; app = applicationContext
        WindowCompat.setDecorFitsSystemWindows(window, false)
        WindowCompat.getInsetsController(window, window.decorView).apply { isAppearanceLightStatusBars = false; isAppearanceLightNavigationBars = false }
        val room = FrameLayout(this)
        pages = Pages(this); stage = StageView(this); boxes = Boxes(this, stage); phone = Phone(this)
        room.addView(pages.behind, MATCH_PARENT, MATCH_PARENT); room.addView(stage, MATCH_PARENT, MATCH_PARENT); room.addView(boxes.front, MATCH_PARENT, MATCH_PARENT)
        setContentView(room)
        stage.boxes = { boxes.set(it) }
        ViewCompat.setOnApplyWindowInsetsListener(room) { v, i -> fit(v.width, v.height, i); i }
        room.addOnLayoutChangeListener { v, _, _, _, _, _, _, _, _ -> ViewCompat.getRootWindowInsets(v)?.let { fit(v.width, v.height, it) } }
        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() { if (pages.back() || Native.back()) stage.wake() else moveTaskToBack(true) }
        })
        if (!begun) { begun = true; begin() }
        come(intent)
    }

    /** Swift, started once, with the few things about this phone it can't find for itself */
    private fun begin() {
        val files = File(filesDir, "came"); files.mkdirs()
        for (n in listOf("night-in-venice.mp3", "stream-page.js", "stream-player.js", "stream-netflix.js", "stream-prime.js", "decks.json", "escape.json")) try { assets.open(n).use { i -> File(files, n).outputStream().use { i.copyTo(it) } } } catch (_: java.io.IOException) {}
        val certs = File(filesDir, "certs.pem")
        try {
            val k = KeyStore.getInstance("AndroidCAStore").apply { load(null) }; val e = Base64.getMimeEncoder(64, "\n".toByteArray())
            certs.writeText(k.aliases().toList().filter { it.startsWith("system") }.joinToString("") { "-----BEGIN CERTIFICATE-----\n" + e.encodeToString(k.getCertificate(it).encoded) + "\n-----END CERTIFICATE-----\n" })
        } catch (e: Exception) { android.util.Log.e("soultied", "certificates", e) }
        for ((k, v) in mapOf("HOME" to filesDir.path, "CFFIXED_USER_HOME" to filesDir.path, "XDG_CONFIG_HOME" to filesDir.path, "XDG_CACHE_HOME" to cacheDir.path, "TMPDIR" to cacheDir.path, "TZ" to TimeZone.getDefault().id, "URLSessionCertificateAuthorityInfoFile" to certs.path)) Os.setenv(k, v, true)
        // (on this thread: whichever loads it is Swift's main thread from then on)
        System.loadLibrary("soultied")
        val args = intent.getStringExtra("args") ?: ""; stage.pace = "-demo" in args; Look.skip = Regex("-skip([0-9,]+)").find(args)?.groupValues?.get(1)?.split(",")?.mapNotNull { it.toIntOrNull() }?.toSet() ?: emptySet()
        Native.start(args.replace(" ", "\n").toByteArray(), files.path.toByteArray())
    }

    private fun fit(w: Int, h: Int, i: WindowInsetsCompat) {
        if (w == 0) return
        val k = stage.k.toDouble(); val b = i.getInsets(WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout()); val t = i.getInsets(WindowInsetsCompat.Type.ime()).bottom
        Native.resize(w / k, h / k, b.top / k, b.left / k, b.bottom / k, b.right / k, t / k); stage.wake()
    }

    private fun come(i: Intent?) {
        i ?: return
        i.data?.let { Native.link(it.toString().toByteArray()) }
        i.getStringExtra("open")?.let { phone.say("push", org.json.JSONObject().put("open", it)) }
        stage.wake()
    }
    override fun onNewIntent(i: Intent) { super.onNewIntent(i); setIntent(i); come(i) }
    override fun onStart() { super.onStart(); Native.phase(1) }
    override fun onResume() { super.onResume(); now = this; Native.phase(2); stage.start(); phone.front(true); pages.awake(true) }
    override fun onPause() { super.onPause(); Native.phase(1) }
    override fun onStop() { super.onStop(); Native.phase(0); Native.pump(); stage.stop(); phone.front(false); pages.awake(false) }
}
