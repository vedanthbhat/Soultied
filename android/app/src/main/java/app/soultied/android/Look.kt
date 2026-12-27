package app.soultied.android

import android.graphics.*
import android.os.Build
import android.util.SparseArray
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import java.nio.IntBuffer

/** Draws what Swift says: a list of commands (swift/Sources/SwiftUI/Pen.swift writes it, tools/look.py plays the same one on a computer). */
object Look {
    val texts = SparseArray<String>()
    val pictures = SparseArray<Bitmap>()
    lateinit var font: Typeface
    private val faces = HashMap<Int, Typeface>()

    private fun face(w: Int) = faces.getOrPut(w) {
        Typeface.Builder(MainActivity.app.assets, "PixelifySans-Variable.ttf").setFontVariationSettings("'wght' $w").build()?.let { Typeface.CustomFallbackBuilder(android.graphics.fonts.FontFamily.Builder(android.graphics.fonts.Font.Builder(MainActivity.app.assets, "PixelifySans-Variable.ttf").setFontVariationSettings("'wght' $w").build()).build()).takeIf { Build.VERSION.SDK_INT >= 29 }?.setSystemFallback("sans-serif")?.build() ?: it } ?: Typeface.DEFAULT
    }
    private val ruler = Paint(Paint.ANTI_ALIAS_FLAG or Paint.LINEAR_TEXT_FLAG).apply { fontFeatureSettings = OFF; textSize = 100f }
    private const val OFF = "'liga' 0, 'clig' 0, 'kern' 0"
    fun width(s: String, w: Int): Double { ruler.typeface = face(w); return ruler.measureText(s) / 100.0 }

    fun keep(id: Int, w: Int, h: Int, rgba: ByteBuffer) {
        // (Swift's colours aren't multiplied by how see-through they are; Android's have to be)
        val b = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val n = w * h; val p = IntArray(n); val i = rgba.order(ByteOrder.LITTLE_ENDIAN).asIntBuffer(); i.get(p)
        for (k in 0 until n) { val v = p[k]; p[k] = (v and 0xFF00FF00.toInt()) or ((v and 0xFF) shl 16) or ((v ushr 16) and 0xFF) }
        b.setPixels(p, 0, w, 0, 0, w, h); b.prepareToDraw(); pictures.put(id, b)
    }

    /** pictures in and out of files, and a drawing made into a picture */
    fun bytes(what: String, data: ByteBuffer?, a: Int, b: Int, c: Double): ByteArray? = when {
        what == "decode" -> data?.let { d -> val x = ByteArray(d.remaining()); d.get(x); upright(x)?.let(::raw) }
        what.startsWith("asset:") -> try { MainActivity.app.assets.open(what.drop(6) + ".png").use { BitmapFactory.decodeStream(it) }?.let(::raw) } catch (e: java.io.IOException) { null }
        what == "jpeg" || what == "png" -> data?.let { d ->
            val m = Bitmap.createBitmap(a, b, Bitmap.Config.ARGB_8888); val p = IntArray(a * b); d.order(ByteOrder.LITTLE_ENDIAN).asIntBuffer().get(p)
            for (k in p.indices) { val v = p[k]; p[k] = (v and 0xFF00FF00.toInt()) or ((v and 0xFF) shl 16) or ((v ushr 16) and 0xFF) }
            m.setPixels(p, 0, a, 0, 0, a, b); val o = ByteArrayOutputStream(); m.compress(if (what == "png") Bitmap.CompressFormat.PNG else Bitmap.CompressFormat.JPEG, (c * 100).toInt(), o); o.toByteArray()
        }
        what == "flatten" -> data?.let { d -> val m = Bitmap.createBitmap((a * c).toInt(), (b * c).toInt(), Bitmap.Config.ARGB_8888); val k = Canvas(m); k.scale(c.toFloat(), c.toFloat()); Player().play(k, d); raw(m) }
        else -> null
    }
    private fun raw(m0: Bitmap): ByteArray {
        val m = if (m0.config == Bitmap.Config.ARGB_8888) m0 else m0.copy(Bitmap.Config.ARGB_8888, false)
        val w = m.width; val h = m.height; val p = IntArray(w * h); m.getPixels(p, 0, w, 0, 0, w, h); val o = ByteArray(4 + w * h * 4); o[0] = w.toByte(); o[1] = (w shr 8).toByte(); o[2] = h.toByte(); o[3] = (h shr 8).toByte(); var j = 4
        for (v in p) { o[j] = (v shr 16).toByte(); o[j + 1] = (v shr 8).toByte(); o[j + 2] = v.toByte(); o[j + 3] = (v ushr 24).toByte(); j += 4 }
        return o
    }
    /** a photo the right way up, no bigger than anything needs */
    private fun upright(x: ByteArray): Bitmap? {
        val o = BitmapFactory.Options().apply { inJustDecodeBounds = true }; BitmapFactory.decodeByteArray(x, 0, x.size, o); if (o.outWidth <= 0) return null
        var s = 1; while (maxOf(o.outWidth, o.outHeight) / s > 3000) s *= 2
        val m = BitmapFactory.decodeByteArray(x, 0, x.size, BitmapFactory.Options().apply { inSampleSize = s }) ?: return null
        val turn = try { when (android.media.ExifInterface(x.inputStream()).getAttributeInt(android.media.ExifInterface.TAG_ORIENTATION, 1)) { 3 -> 180f; 6 -> 90f; 8 -> 270f; else -> 0f } } catch (e: Exception) { 0f }
        return if (turn == 0f) m else Bitmap.createBitmap(m, 0, 0, m.width, m.height, Matrix().apply { postRotate(turn) }, true)
    }

    class Player {
        private lateinit var w: IntBuffer
        private lateinit var f: FloatBuffer
        private var p = 0
        private var n = 0
        private val fill = Paint(Paint.ANTI_ALIAS_FLAG)
        private val pic = Paint()
        private val ink = Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG or Paint.LINEAR_TEXT_FLAG).apply { fontFeatureSettings = OFF }
        private val layer = Paint()
        private val at = RectF()
        private val path = Path()
        private val clear = Paint().apply { xfermode = PorterDuffXfermode(PorterDuff.Mode.CLEAR) }
        var holes = false; private set

        private fun u() = w.get(p++)
        private fun f() = f.get(p++)
        private fun rect(): RectF { val a = f(); val b = f(); val c = f(); val d = f(); at.set(a, b, c, d); return at }
        private fun path(): Path {
            path.rewind()
            repeat(u()) { when (u()) { 0 -> path.moveTo(f(), f()); 1 -> path.lineTo(f(), f()); 2 -> path.quadTo(f(), f(), f(), f()); 3 -> path.cubicTo(f(), f(), f(), f(), f(), f()); else -> path.close() } }
            return path
        }
        private val shades = object : LinkedHashMap<List<Int>, Shader>(64, .75f, true) { override fun removeEldestEntry(e: MutableMap.MutableEntry<List<Int>, Shader>) = size > 200 }
        private fun paint(): Paint {
            fill.style = Paint.Style.FILL; fill.pathEffect = null; fill.shader = null; fill.color = Color.BLACK
            val k = u()
            if (k == 0) { fill.color = u(); return fill }
            val from = p; val g = if (k == 1) 4 else 3; val c = w.get(p + g); val key = ArrayList<Int>(g + 2 + c * 2); key.add(k); for (i in 0 until g + 1 + c * 2) key.add(w.get(from + i))
            p = from + g + 1 + c * 2
            fill.shader = shades.getOrPut(key) {
                val m = maxOf(c, 2); val cs = IntArray(m) { i -> if (c == 0) 0 else w.get(from + g + 1 + minOf(i, c - 1) * 2) }; val ls = FloatArray(m) { i -> if (c < 2) i.toFloat() else f.get(from + g + 2 + i * 2) }
                if (k == 1) LinearGradient(f.get(from), f.get(from + 1), f.get(from + 2), f.get(from + 3), cs, ls, Shader.TileMode.CLAMP) else RadialGradient(f.get(from), f.get(from + 1), maxOf(.1f, f.get(from + 2)), cs, ls, Shader.TileMode.CLAMP)
            }
            return fill
        }

        fun play(c: Canvas, b: ByteBuffer) {
            b.order(ByteOrder.nativeOrder()); b.position(0); w = b.asIntBuffer(); f = b.asFloatBuffer(); n = w.limit(); p = 0; holes = false
            val s = c.save(); run(c); c.restoreToCount(s)
        }
        /** until the matching end */
        private fun run(c: Canvas) {
            while (p < n) when (val o = u()) {
                1 -> { val s = c.save(); c.translate(f(), f()); run(c); c.restoreToCount(s) }
                2 -> return
                3 -> { val s = c.save(); run(c); c.restoreToCount(s) }
                4 -> { val x = f(); val y = f(); c.scale(x, y, f(), f()) }
                5 -> { val d = f(); c.rotate(d, f(), f()) }
                6 -> c.clipRect(rect())
                7 -> c.clipPath(path())
                8 -> { val a = f(); val r = rect(); val s = c.saveLayerAlpha(r, (a.coerceIn(0f, 1f) * 255).toInt()); run(c); c.restoreToCount(s) }
                9 -> { val r = rect(); val l = r.left; val t = r.top; val q = r.right; val e = r.bottom; c.drawRect(l, t, q, e, paint()) }
                10 -> { val e = u(); val q = path(); q.fillType = if (e == 1) Path.FillType.EVEN_ODD else Path.FillType.WINDING; c.drawPath(q, paint()) }
                11 -> {
                    val wide = f(); val cap = u(); val join = u(); val k = u(); var d = FloatArray(k) { f() }; val ph = f(); val q = path(); val a = paint(); a.style = Paint.Style.STROKE; a.strokeWidth = wide
                    a.strokeCap = when (cap) { 1 -> Paint.Cap.ROUND; 2 -> Paint.Cap.SQUARE; else -> Paint.Cap.BUTT }; a.strokeJoin = when (join) { 1 -> Paint.Join.ROUND; 2 -> Paint.Join.BEVEL; else -> Paint.Join.MITER }
                    if (k > 0) { if (k % 2 == 1) d += d; a.pathEffect = DashPathEffect(d, ph) }; c.drawPath(q, a)
                }
                12 -> {
                    val b = pictures.get(u()); val r = rect(); val smooth = u(); val tint = u(); val a = f()
                    pic.isFilterBitmap = smooth == 1; pic.isAntiAlias = smooth == 1; pic.alpha = (a.coerceIn(0f, 1f) * 255).toInt(); pic.colorFilter = if (tint == 0) null else PorterDuffColorFilter(tint, PorterDuff.Mode.SRC_IN); if (b != null) c.drawBitmap(b, null, r, pic)
                }
                13 -> { val s = texts.get(u()) ?: ""; val x = f(); val y = f(); val z = f(); ink.typeface = face(u()); ink.color = u(); ink.textSize = z; ink.letterSpacing = f() / z; ink.textSkewX = if (u() == 1) -.2f else 0f; c.drawText(s, x, y, ink) }
                14 -> { val r = f(); val b = RectF(rect()); if (Build.VERSION.SDK_INT >= 31 && c.isHardwareAccelerated && r > .3f) soft(c, b, r, null) else run(c) }
                15 -> {
                    val r = f(); val x = f(); val y = f(); val k = u(); val b = RectF(rect()); val from = p; b.offset(x, y)
                    if (Color.alpha(k) > 0) {      // the same again underneath, all in the shadow's colour
                        val s = c.save(); c.translate(x, y); b.offset(-x, -y); val tint = PorterDuffColorFilter(k, PorterDuff.Mode.SRC_IN)
                        if (r > 1.5f && Build.VERSION.SDK_INT >= 31 && c.isHardwareAccelerated) soft(c, b, r * .55f, tint)
                        else if (r > 6f) skip()
                        else { layer.reset(); layer.colorFilter = tint; val l = c.saveLayer(b, layer); run(c); c.restoreToCount(l) }
                        c.restoreToCount(s); p = from
                    }
                    run(c)
                }
                16 -> { val m = FloatArray(20) { f() }; for (i in 0..3) m[i * 5 + 4] *= 255f; val b = rect(); layer.reset(); layer.colorFilter = ColorMatrixColorFilter(m); val s = c.saveLayer(b, layer); run(c); c.restoreToCount(s) }
                17 -> { val s = c.saveLayer(rect(), null); run(c); c.restoreToCount(s) }
                18 -> { val b = rect(); layer.reset(); layer.xfermode = PorterDuffXfermode(PorterDuff.Mode.DST_IN); val s = c.saveLayer(b, layer); run(c); c.restoreToCount(s) }
                19 -> { holes = true; c.drawRect(rect(), clear) }
                else -> { android.util.Log.e("soultied", "op $o at $p"); p = n }
            }
        }
        /** past everything until the matching end */
        private val nowhere by lazy { Canvas(Bitmap.createBitmap(1, 1, Bitmap.Config.ARGB_8888)) }
        private fun skip() = run(nowhere)

        @androidx.annotation.RequiresApi(31)
        private fun soft(c: Canvas, b: RectF, r: Float, tint: ColorFilter?) {
            val v = FloatArray(9); c.matrix.getValues(v); val k = kotlin.math.hypot(v[0], v[3]).coerceAtLeast(.1f); val m = Matrix(); m.setValues(v)
            val x0 = kotlin.math.floor(b.left).toInt(); val y0 = kotlin.math.floor(b.top).toInt(); val x1 = kotlin.math.ceil(b.right).toInt(); val y1 = kotlin.math.ceil(b.bottom).toInt(); if (x1 <= x0 || y1 <= y0) { skip(); return }
            val node = RenderNode("soft"); node.setPosition(0, 0, ((x1 - x0) * k).toInt(), ((y1 - y0) * k).toInt()); var e = RenderEffect.createBlurEffect(r * k, r * k, Shader.TileMode.DECAL); if (tint != null) e = RenderEffect.createColorFilterEffect(tint, e); node.setRenderEffect(e)
            val g = node.beginRecording(); g.scale(k, k); g.translate(-x0.toFloat(), -y0.toFloat()); run(g); node.endRecording()
            val s = c.save(); c.translate(x0.toFloat(), y0.toFloat()); c.scale(1 / k, 1 / k); c.drawRenderNode(node); c.restoreToCount(s)
        }
    }
}
