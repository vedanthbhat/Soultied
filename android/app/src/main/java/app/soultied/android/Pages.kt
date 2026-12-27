package app.soultied.android

import android.annotation.SuppressLint
import android.graphics.Bitmap
import android.graphics.Color
import android.net.Uri
import android.view.View
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.webkit.*
import android.widget.FrameLayout
import org.json.JSONArray
import org.json.JSONObject
import org.json.JSONTokener

/** Web pages (YouTube on the TV, a song, Netflix and Prime), kept behind the app's drawing, which leaves a hole for them. */
class Pages(private val a: MainActivity) {
    val behind = FrameLayout(a)
    private class Page(val w: WebView) { var handlers = listOf<String>(); var asks = HashMap<Int, Uri>(); var allowed: String? = null; var full: View? = null; var done: WebChromeClient.CustomViewCallback? = null; var start = ""; var end = "" }
    private val all = HashMap<Int, Page>()
    private var asked = 1

    private fun say(page: Int, what: String, f: JSONObject.() -> Unit = {}) = a.phone.say("web", JSONObject().put("page", page).put("what", what).apply(f))
    private fun state(i: Int, w: WebView, loading: Boolean, p: Double = w.progress / 100.0) = say(i, "state") { put("url", w.url ?: ""); put("title", w.title ?: ""); put("loading", loading); put("back", w.canGoBack()); put("progress", p) }

    fun place(l: JSONArray, k: Float) {
        val seen = HashSet<Int>()
        for (n in 0 until l.length()) {
            val o = l.getJSONObject(n); if (o.getString("kind") != "web") continue
            val i = o.getString("page").toInt(); val p = all[i] ?: continue; seen.add(i)
            val z = FrameLayout.LayoutParams((o.getDouble("w") * k).toInt(), (o.getDouble("h") * k).toInt()).apply { leftMargin = (o.getDouble("x") * k).toInt(); topMargin = (o.getDouble("y") * k).toInt() }
            val was = p.w.layoutParams as? FrameLayout.LayoutParams
            if (was == null || was.width != z.width || was.height != z.height || was.leftMargin != z.leftMargin || was.topMargin != z.topMargin) p.w.layoutParams = z
            if (p.w.parent == null) behind.addView(p.w); p.w.visibility = View.VISIBLE
        }
        // (one that's not on the screen goes on playing, out of sight: a song does)
        for ((i, p) in all) if (i !in seen && p.w.parent != null) p.w.translationX = 100000f else p.w.translationX = 0f
    }
    fun awake(on: Boolean) { for (p in all.values) if (on) p.w.onResume() else p.w.onPause() }
    fun back(): Boolean { for (p in all.values) if (p.full != null) { p.done?.onCustomViewHidden(); return true }; return false }

    fun run(d: JSONObject, done: (JSONObject) -> Unit) {
        val i = d.getInt("page"); val p = all[i]
        when (d.getString("do")) {
            "make" -> { all[i] = make(i, d); done(JSONObject()) }
            "load" -> { p?.w?.loadUrl(d.getString("url"), d.optJSONObject("headers")?.let { h -> h.keys().asSequence().associateWith { h.getString(it) } } ?: emptyMap()); done(JSONObject()) }
            "html" -> { p?.w?.loadDataWithBaseURL(d.optString("base").ifEmpty { null }, inject(p, d.getString("html")), "text/html", "utf-8", null); done(JSONObject()) }
            "js" -> p?.w?.evaluateJavascript(d.getString("js")) { s -> done(JSONObject().put("value", try { JSONTokener(s).nextValue() } catch (e: Exception) { JSONObject.NULL })) } ?: done(JSONObject())
            "reload" -> { p?.w?.reload(); done(JSONObject()) }
            "back" -> { p?.w?.goBack(); done(JSONObject()) }
            "forward" -> { p?.w?.goForward(); done(JSONObject()) }
            "stop" -> { p?.w?.stopLoading(); done(JSONObject()) }
            "agent" -> { d.optString("agent").takeIf { it.isNotEmpty() }?.let { p?.w?.settings?.userAgentString = it }; done(JSONObject()) }
            "decided" -> { if (d.optBoolean("yes")) { p?.allowed = d.getString("url"); p?.w?.loadUrl(d.getString("url")) }; done(JSONObject()) }
            "drop" -> { all.remove(i)?.let { behind.removeView(it.w); it.w.destroy() }; done(JSONObject()) }
            else -> done(JSONObject())
        }
    }
    private fun inject(p: Page, html: String) = html

    @SuppressLint("SetJavaScriptEnabled")
    private fun make(i: Int, d: JSONObject): Page {
        val w = WebView(a); val p = Page(w); w.setBackgroundColor(Color.BLACK)
        w.settings.apply {
            javaScriptEnabled = true; domStorageEnabled = true; mediaPlaybackRequiresUserGesture = !d.optBoolean("auto"); javaScriptCanOpenWindowsAutomatically = false; setSupportMultipleWindows(false); useWideViewPort = true; loadWithOverviewMode = true
            // (a page inside an app says "wv", which some video sites turn away: it's the same browser)
            userAgentString = userAgentString.replace("; wv", "").replace(Regex(" Version/[\\d.]+"), "") + d.optString("agent").let { if (it.isEmpty()) "" else " $it" }
        }
        CookieManager.getInstance().setAcceptThirdPartyCookies(w, true)
        val names = d.getJSONArray("handlers").let { h -> (0 until h.length()).map { h.getString(it) } }; p.handlers = names
        // the iPhone's way of a page talking to the app (webkit.messageHandlers), so the pages' scripts are the same
        val bridge = "if(!window.webkit||!window.webkit.messageHandlers||!window.webkit.messageHandlers.__s){window.webkit={messageHandlers:{__s:1," + names.joinToString(",") { "$it:{postMessage:function(m){SoultiedPhone.post('$it',JSON.stringify(m===undefined?null:m),location.origin)}}" } + "}};}"
        val s = d.getJSONArray("scripts"); val start = StringBuilder(bridge); val end = StringBuilder()
        for (n in 0 until s.length()) { val o = s.getJSONObject(n); (if (o.getBoolean("end")) end else start).append("\n;(function(){").append(o.getString("src")).append("\n})();") }
        p.start = start.toString(); p.end = end.toString()
        w.addJavascriptInterface(object { @Suppress("unused") @JavascriptInterface fun post(n: String, json: String, origin: String) { w.post { if (n in names) say(i, "message") { put("name", n); put("body", JSONTokener(json).nextValue()); put("origin", Uri.parse(origin).host ?: "") } } } }, "SoultiedPhone")
        // (before anything on the page runs, where the phone's browser can)
        val first = androidx.webkit.WebViewFeature.isFeatureSupported(androidx.webkit.WebViewFeature.DOCUMENT_START_SCRIPT)
        if (first) { androidx.webkit.WebViewCompat.addDocumentStartJavaScript(w, p.start, setOf("*")); p.start = "0" }
        w.webViewClient = object : WebViewClient() {
            override fun onPageStarted(v: WebView, u: String, f: Bitmap?) { v.evaluateJavascript(p.start, null); state(i, v, true, .1) }
            override fun onPageCommitVisible(v: WebView, u: String) { v.evaluateJavascript(p.start, null); say(i, "commit") }
            override fun onPageFinished(v: WebView, u: String) { v.evaluateJavascript(p.start, null); if (p.end.isNotEmpty()) v.evaluateJavascript(p.end, null); state(i, v, false, 1.0); say(i, "finish") }
            override fun doUpdateVisitedHistory(v: WebView, u: String, r: Boolean) = state(i, v, v.progress < 100)
            override fun onReceivedError(v: WebView, r: WebResourceRequest, e: WebResourceError) { if (r.isForMainFrame) say(i, "fail") { put("code", e.errorCode); put("text", e.description.toString()) } }
            override fun shouldOverrideUrlLoading(v: WebView, r: WebResourceRequest): Boolean {
                if (!r.isForMainFrame) return false; val u = r.url.toString(); if (u == p.allowed) { p.allowed = null; return false }
                say(i, "decide") { put("url", u); put("id", asked++) }; return true
            }
        }
        w.webChromeClient = object : WebChromeClient() {
            override fun onProgressChanged(v: WebView, n: Int) = state(i, v, n < 100, n / 100.0)
            // (Netflix and Prime ask for the phone's own way of playing protected video; nothing else is given)
            override fun onPermissionRequest(r: PermissionRequest) { val ok = r.resources.filter { it == PermissionRequest.RESOURCE_PROTECTED_MEDIA_ID }; if (ok.isEmpty()) r.deny() else r.grant(ok.toTypedArray()) }
            override fun onShowCustomView(v: View, c: CustomViewCallback) { p.full = v; p.done = c; (a.window.decorView as FrameLayout).addView(v.apply { setBackgroundColor(Color.BLACK) }, MATCH_PARENT, MATCH_PARENT) }
            override fun onHideCustomView() { p.full?.let { (a.window.decorView as FrameLayout).removeView(it) }; p.full = null; p.done = null }
        }
        return p
    }
}
