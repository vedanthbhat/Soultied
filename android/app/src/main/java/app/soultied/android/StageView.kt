package app.soultied.android

import android.content.Context
import android.graphics.Canvas
import android.view.Choreographer
import android.view.MotionEvent
import android.view.View
import java.nio.ByteBuffer

/** The screen: asks Swift for a frame each time the display's ready for one, and plays it. */
class StageView(c: Context) : View(c), Choreographer.FrameCallback {
    val k = resources.displayMetrics.density
    private val player = Look.Player()
    private var list: ByteBuffer? = null
    private var on = false
    private var waiting = false
    private var quiet = 0
    private val slow = Runnable { ask() }
    var boxes: ((String) -> Unit)? = null

    fun start() { on = true; quiet = 0; ask() }
    fun stop() { on = false; removeCallbacks(slow) }
    private fun ask() { if (!waiting) { waiting = true; Choreographer.getInstance().postFrameCallback(this) } }
    fun wake() { quiet = 0; removeCallbacks(slow); if (on) ask() }

    private var drew = 0L
    // how long it takes, said in the log when the app's started for a look round it
    var pace = false
    private var frames = 0
    private var making = 0L
    private var drawing = 0L
    private var worst = 0L

    override fun doFrame(t: Long) {
        waiting = false
        Native.pump()
        if (!on) return
        // (sixty a second is plenty, on a screen that could do more)
        if (t - drew < 11_000_000) { ask(); return }
        Look.frame++; val from = android.os.Debug.threadCpuTimeNanos(); val f = Native.frame(); if (f != null) { drew = t; making += android.os.Debug.threadCpuTimeNanos() - from }
        if (f != null) { list = f; invalidate(); Native.controls()?.let { boxes?.invoke(String(it)) }; quiet = 0 } else quiet++
        // (still: Swift's timers and messages are looked at a bit less often, to rest the battery)
        if (quiet < 20) ask() else postDelayed(slow, if (quiet < 200) 24 else 48)
    }

    override fun onDraw(c: Canvas) {
        val l = list ?: return
        val from = android.os.Debug.threadCpuTimeNanos(); c.scale(k, k); player.play(c, l)
        if (pace) { val d = android.os.Debug.threadCpuTimeNanos() - from; drawing += d; worst = maxOf(worst, d); if (++frames == 90) { android.util.Log.i("soultied", "pace: ${making / 90_000} µs making, ${drawing / 90_000} µs drawing (worst ${worst / 1000}), ${player.words} words"); frames = 0; making = 0; drawing = 0; worst = 0 } }
        // (a hole only shows what's behind if this is drawn on a layer of its own)
        val want = if (player.holes) LAYER_TYPE_HARDWARE else LAYER_TYPE_NONE; if (layerType != want) post { setLayerType(want, null) }
    }

    private val mine = HashSet<Int>()
    override fun onTouchEvent(e: MotionEvent): Boolean {
        val i = e.actionIndex; val id = e.getPointerId(i)
        fun x(j: Int) = (e.getX(j) / k).toDouble()
        fun y(j: Int) = (e.getY(j) / k).toDouble()
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN, MotionEvent.ACTION_POINTER_DOWN -> { MainActivity.now?.boxes?.leave(e.rawX, e.rawY); if (!Native.down(id, x(i), y(i))) return e.actionMasked != MotionEvent.ACTION_DOWN; mine.add(id) }
            MotionEvent.ACTION_MOVE -> for (j in 0 until e.pointerCount) if (e.getPointerId(j) in mine) Native.move(e.getPointerId(j), x(j), y(j))
            MotionEvent.ACTION_UP, MotionEvent.ACTION_POINTER_UP -> if (mine.remove(id)) Native.up(id, x(i), y(i), false)
            MotionEvent.ACTION_CANCEL -> { for (j in 0 until e.pointerCount) if (mine.remove(e.getPointerId(j))) Native.up(e.getPointerId(j), x(j), y(j), true) }
        }
        wake(); return true
    }
}
