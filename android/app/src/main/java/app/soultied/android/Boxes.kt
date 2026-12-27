package app.soultied.android

import android.graphics.Rect
import android.graphics.Typeface
import android.text.Editable
import android.text.InputType
import android.text.TextWatcher
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.widget.EditText
import android.widget.FrameLayout
import org.json.JSONArray
import org.json.JSONObject

/** Android's own text boxes, put where Swift says there's one (so the keyboard, autocorrect, copy and paste are the phone's). */
class Boxes(private val a: MainActivity, private val stage: StageView) {
    val front = FrameLayout(a).apply { isClickable = false; isFocusableInTouchMode = true }
    private class Box(val e: EditText) { var last = JSONObject(); var telling = false }
    private val all = HashMap<Int, Box>()
    private val keys = a.getSystemService(InputMethodManager::class.java)
    private val k = stage.k

    fun set(json: String) {
        val l = JSONArray(json); val seen = HashSet<Int>()
        for (i in 0 until l.length()) { val o = l.getJSONObject(i); if (o.getString("kind") == "field") { val id = o.getInt("id"); seen.add(id); field(id, o) } }
        a.pages.place(l, k)
        for (id in all.keys.filter { it !in seen }) { val b = all.remove(id)!!; val had = b.e.hasFocus(); front.removeView(b.e); if (had) hide() }
    }
    fun hide() { keys.hideSoftInputFromWindow(front.windowToken, 0); front.requestFocus() }
    /** a finger somewhere that isn't the box being typed in: Swift decides whether to put the keyboard away */
    fun leave(x: Float, y: Float) {}

    private fun field(id: Int, o: JSONObject) {
        val b = all.getOrPut(id) { Box(make(id)).also { front.addView(it.e) } }; val e = b.e; val was = b.last; b.last = o
        fun moved(n: String) = was.opt(n) != o.opt(n)
        if (moved("x") || moved("y") || moved("w") || moved("h")) e.layoutParams = FrameLayout.LayoutParams((o.getDouble("w") * k).toInt() + 2, (o.getDouble("h") * k).toInt() + 2).apply { leftMargin = (o.getDouble("x") * k).toInt(); topMargin = (o.getDouble("y") * k).toInt() }
        if (moved("size")) e.setTextSize(TypedValue.COMPLEX_UNIT_PX, o.getString("size").toFloat() * k)
        if (moved("weight")) e.typeface = Typeface.Builder(a.assets, "PixelifySans-Variable.ttf").setFontVariationSettings("'wght' ${o.getString("weight")}").build() ?: Typeface.DEFAULT
        if (moved("color")) e.setTextColor(o.getString("color").toLong().toInt())
        if (moved("hintColor")) e.setHintTextColor(o.getString("hintColor").toLong().toInt())
        if (moved("hint")) e.hint = o.getString("hint")
        if (moved("on")) e.isEnabled = o.getString("on") == "1"
        if (moved("align")) e.gravity = (if (o.getString("lines") == "1") Gravity.CENTER_VERTICAL else Gravity.TOP) or when (o.getString("align")) { "center" -> Gravity.CENTER_HORIZONTAL; "trailing" -> Gravity.END; else -> Gravity.START }
        if (moved("keyboard") || moved("caps") || moved("fix") || moved("lines")) {
            val many = o.getString("lines") != "1"
            var t = when (o.optString("keyboard")) { "numberPad", "decimalPad" -> InputType.TYPE_CLASS_NUMBER; "emailAddress" -> InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS; "URL" -> InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_URI; else -> InputType.TYPE_CLASS_TEXT }
            if (t and InputType.TYPE_MASK_CLASS == InputType.TYPE_CLASS_TEXT) {
                t = t or when (o.optString("caps")) { "characters" -> InputType.TYPE_TEXT_FLAG_CAP_CHARACTERS; "words" -> InputType.TYPE_TEXT_FLAG_CAP_WORDS; "never" -> 0; else -> InputType.TYPE_TEXT_FLAG_CAP_SENTENCES }
                t = t or if (o.optString("fix") == "1") InputType.TYPE_TEXT_FLAG_AUTO_CORRECT else InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS; if (many) t = t or InputType.TYPE_TEXT_FLAG_MULTI_LINE
            }
            val f = e.typeface; e.inputType = t; e.typeface = f; e.setSingleLine(!many)
        }
        if (moved("submit")) e.imeOptions = (when (o.optString("submit")) { "go", "join", "route" -> EditorInfo.IME_ACTION_GO; "send" -> EditorInfo.IME_ACTION_SEND; "search" -> EditorInfo.IME_ACTION_SEARCH; "next" -> EditorInfo.IME_ACTION_NEXT; else -> EditorInfo.IME_ACTION_DONE }) or EditorInfo.IME_FLAG_NO_EXTRACT_UI or EditorInfo.IME_FLAG_NO_FULLSCREEN
        val s = o.getString("text"); if (e.text.toString() != s) { b.telling = true; e.setText(s); e.setSelection(s.length); b.telling = false }
        if (moved("focus")) when (o.optString("focus")) { "1" -> if (!e.hasFocus()) { e.requestFocus(); e.post { keys.showSoftInput(e, 0) } }; "0" -> if (e.hasFocus()) hide() }
    }

    private fun make(id: Int) = object : EditText(a) {
        override fun onKeyPreIme(c: Int, ev: android.view.KeyEvent): Boolean { if (c == android.view.KeyEvent.KEYCODE_BACK && ev.action == android.view.KeyEvent.ACTION_UP) hide(); return super.onKeyPreIme(c, ev) }
    }.apply {
        background = null; setPadding(0, 0, 0, 0); includeFontPadding = false; fontFeatureSettings = "'liga' 0, 'clig' 0"; minHeight = 0; minWidth = 0; importantForAutofill = View.IMPORTANT_FOR_AUTOFILL_NO
        addTextChangedListener(object : TextWatcher {
            override fun beforeTextChanged(s: CharSequence?, x: Int, c: Int, n: Int) {}
            override fun onTextChanged(s: CharSequence?, x: Int, c: Int, n: Int) {}
            override fun afterTextChanged(s: Editable) { val b = all[id] ?: return; if (!b.telling) { b.last.put("text", s.toString()); Native.told(id, "text".toByteArray(), s.toString().toByteArray()); stage.wake() } }
        })
        setOnFocusChangeListener { _, on -> Native.told(id, "focus".toByteArray(), (if (on) "1" else "0").toByteArray()); all[id]?.last?.put("focus", if (on) "1" else "0"); stage.wake() }
        setOnEditorActionListener { _, _, _ -> Native.told(id, "submit".toByteArray(), ByteArray(0)); stage.wake(); all[id]?.last?.optString("submit") != "next" && false }
    }
    @Suppress("unused") private fun Rect.has(x: Float, y: Float) = contains(x.toInt(), y.toInt())
}
