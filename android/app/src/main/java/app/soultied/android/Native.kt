package app.soultied.android

import java.nio.ByteBuffer

/** Swift's side of the app (libsoultied.so): the iPhone app's own screens and engine. glue.c is the other half of this. */
object Native {
    @JvmStatic external fun start(args: ByteArray, folder: ByteArray)
    /** what to draw, as a list of commands (StageView plays it), or null if nothing's changed */
    @JvmStatic external fun frame(): ByteBuffer?
    /** the text boxes and web pages to put with it, if they've changed */
    @JvmStatic external fun controls(): ByteArray?
    @JvmStatic external fun resize(w: Double, h: Double, top: Double, left: Double, bottom: Double, right: Double, keyboard: Double)
    @JvmStatic external fun down(id: Int, x: Double, y: Double): Boolean
    @JvmStatic external fun move(id: Int, x: Double, y: Double)
    @JvmStatic external fun up(id: Int, x: Double, y: Double, cancelled: Boolean)
    @JvmStatic external fun back(): Boolean
    @JvmStatic external fun told(id: Int, what: ByteArray, with: ByteArray)
    @JvmStatic external fun chosen(id: Int, i: Int)
    @JvmStatic external fun dated(id: Int, ms: Double)
    @JvmStatic external fun answer(id: Int, json: ByteArray)
    @JvmStatic external fun say(what: ByteArray, json: ByteArray)
    /** 2 in front, 1 on its way in or out, 0 put away */
    @JvmStatic external fun phase(p: Int)
    @JvmStatic external fun link(url: ByteArray)
    /** whatever's waiting on Swift's main queue, and its timers */
    @JvmStatic external fun pump()
    @JvmStatic external fun busy(): Boolean
    @JvmStatic external fun synth(out: FloatArray, n: Int)

    // ---- what Swift asks for

    @JvmStatic fun ask(what: ByteArray, with: ByteArray) { if (what.size == 4 && String(what) == "pace") { android.util.Log.i("soultied", "pace: " + String(with)); return }; MainActivity.now?.phone?.ask(String(what), String(with)) }
    @JvmStatic fun width(s: ByteArray, weight: Int): Double = Look.width(String(s), weight)
    @JvmStatic fun fact(what: ByteArray, with: ByteArray): ByteArray? = MainActivity.now?.phone?.fact(String(what), String(with))?.toByteArray()
    @JvmStatic fun bytes(what: ByteArray, data: ByteBuffer?, a: Int, b: Int, c: Double): ByteArray? = Look.bytes(String(what), data, a, b, c)
    @JvmStatic fun text(id: Int, s: ByteArray) { Look.texts.put(id, String(s)) }
    @JvmStatic fun picture(id: Int, w: Int, h: Int, rgba: ByteBuffer) { Look.keep(id, w, h, rgba) }
    @JvmStatic fun forget(id: Int) { Look.forget(id) }
    @JvmStatic fun wake() { MainActivity.now?.stage?.wake() }
}
