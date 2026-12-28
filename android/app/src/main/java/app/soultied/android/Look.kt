package app.soultied.android

import android.graphics.*
import android.os.Build
import android.util.SparseArray
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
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

    // (a game is a new picture every frame: the bitmaps go round again, once nothing can still be showing them)
    private class Spare(val b: Bitmap, val from: Int)
    private val spares = ArrayDeque<Spare>()
    var frame = 0
    /** kinds of drawing to leave out, from the launch option -skip12,16 (the walk's way to find what a phone chokes on; 90 is colour washes) */
    var skip: Set<Int> = emptySet()
    fun keep(id: Int, w: Int, h: Int, rgba: ByteBuffer) {
        val k = spares.indexOfFirst { it.b.width == w && it.b.height == h && frame - it.from > 5 }
        val b = if (k >= 0) spares.removeAt(k).b else Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        b.copyPixelsFromBuffer(rgba); pictures.put(id, b)
    }
    fun forget(id: Int) {
        val b = pictures.get(id) ?: return; pictures.remove(id)
        if (b.width * b.height < 600_000) spares.addLast(Spare(b, frame)); while (spares.size > 40) spares.removeFirst()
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

    /** shapes, colour washes and glows already made: the same one next frame is only looked up */
    private class Kept<T>(private val most: Int) : LinkedHashMap<Long, T>(64, .75f, true) { override fun removeEldestEntry(e: MutableMap.MutableEntry<Long, T>) = size > most }

    class Player {
        private var w = IntArray(0)
        private var p = 0
        private var n = 0
        private val fill = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        private val block = Paint()
        private val pic = Paint()
        private val ink = Paint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG or Paint.LINEAR_TEXT_FLAG).apply { fontFeatureSettings = OFF }
        private val layer = Paint()
        private val at = RectF()
        private val clear = Paint().apply { xfermode = PorterDuffXfermode(PorterDuff.Mode.CLEAR) }
        var holes = false; private set
        var words = 0; private set

        // Where things go is added up here, and the canvas is only told when it has to be: most of what's drawn is squares, pictures and words.
        private var ox = 0f
        private var oy = 0f
        private var saved = -1          // how far to put the canvas back at the end of this part (-1: nothing was changed)
        private var tilted = false
        private var dim = 1f

        private fun u() = w[p++]
        private fun f() = java.lang.Float.intBitsToFloat(w[p++])
        private fun fl(i: Int) = java.lang.Float.intBitsToFloat(w[i])
        private fun rect(): RectF { val a = f(); val b = f(); val c = f(); val d = f(); at.set(a + ox, b + oy, c + ox, d + oy); return at }
        /** the canvas is about to change: remember how it was, and move it to where this is */
        private fun settle(c: Canvas) { if (saved < 0) saved = c.save(); if (ox != 0f || oy != 0f) { c.translate(ox, oy); ox = 0f; oy = 0f } }
        /** everything until the matching end, then back to how things were */
        private fun part(c: Canvas) {
            val s = saved; val a = ox; val b = oy; val t = tilted; saved = -1
            run(c); if (saved >= 0) c.restoreToCount(saved)
            saved = s; ox = a; oy = b; tilted = t
        }
        private fun hash(from: Int, to: Int): Long { var h = -3750763034362895579L; for (i in from until to) h = (h xor w[i].toLong()) * 1099511628211L; return h xor (h ushr 29) }

        private val paths = Kept<Path>(600)
        private fun path(more: Long = 0): Path {
            val from = p; val c = u(); for (i in 0 until c) p += when (w[p]) { 0, 1 -> 3; 2 -> 5; 3 -> 7; else -> 1 }
            val end = p; val key = hash(from, end) + more
            paths[key]?.let { return it }
            val q = Path(); if (more == 1L) q.fillType = Path.FillType.EVEN_ODD; p = from + 1
            for (i in 0 until c) when (u()) { 0 -> q.moveTo(f(), f()); 1 -> q.lineTo(f(), f()); 2 -> q.quadTo(f(), f(), f(), f()); 3 -> q.cubicTo(f(), f(), f(), f(), f(), f()); else -> q.close() }
            p = end; paths[key] = q; return q
        }
        private fun faint(c: Int) = if (dim >= 1f) c else (((c ushr 24) * dim).toInt() shl 24) or (c and 0xFFFFFF)
        private val shades = Kept<Shader>(200)
        private fun paint(): Paint {
            fill.style = Paint.Style.FILL; fill.pathEffect = null; fill.shader = null
            val k = u(); if (k == 0) { fill.color = faint(u()); return fill }
            fill.color = faint(Color.BLACK); val from = p; val g = if (k == 1) 4 else 3; val c = w[p + g]; p = from + g + 1 + c * 2
            fill.shader = shades.getOrPut(hash(from - 1, p)) {
                val m = maxOf(c, 2); val cs = IntArray(m) { i -> if (c == 0) 0 else w[from + g + 1 + minOf(i, c - 1) * 2] }; val ls = FloatArray(m) { i -> if (c < 2) i.toFloat() else fl(from + g + 2 + i * 2) }
                if (k == 1 && c > 2) ramp(fl(from), fl(from + 1), fl(from + 2), fl(from + 3), cs, ls) else if (k == 1) LinearGradient(fl(from), fl(from + 1), fl(from + 2), fl(from + 3), cs, ls, Shader.TileMode.CLAMP) else RadialGradient(fl(from), fl(from + 1), maxOf(.1f, fl(from + 2)), cs, ls, Shader.TileMode.CLAMP)
            }
            return fill
        }
        /** A wash through more than two colours, as a strip of 256 of them laid along its line. (Android's own LinearGradient with three stops
         *  that end before 1 crashed the pretend phone's graphics driver every time: 28 Dec, the fade over the big card on Play.) */
        private fun ramp(x0: Float, y0: Float, x1: Float, y1: Float, cs: IntArray, ls: FloatArray): Shader {
            val m = Bitmap.createBitmap(256, 1, Bitmap.Config.ARGB_8888); val row = IntArray(256); var j = 0
            for (i in 0..255) {
                val t = i / 255f; while (j < cs.size - 2 && t > ls[j + 1]) j++
                val q = ((t - ls[j]) / maxOf(1e-4f, ls[j + 1] - ls[j])).coerceIn(0f, 1f); val a = cs[j]; val b = cs[j + 1]
                fun part(s: Int) = (((a ushr s) and 255) + (((b ushr s) and 255) - ((a ushr s) and 255)) * q + .5f).toInt() shl s
                row[i] = part(24) or part(16) or part(8) or part(0)
            }
            m.setPixels(row, 0, 256, 0, 0, 256, 1)
            val dx = x1 - x0; val dy = y1 - y0; val long = maxOf(.1f, kotlin.math.hypot(dx, dy))
            return android.graphics.BitmapShader(m, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP).apply {
                setLocalMatrix(Matrix().apply { setScale(long / 256f, 1f); postRotate(Math.toDegrees(kotlin.math.atan2(dy, dx).toDouble()).toFloat()); postTranslate(x0, y0) })
            }
        }
        private val dyes = HashMap<Int, ColorFilter>()
        private fun dye(k: Int): ColorFilter { if (dyes.size > 100) dyes.clear(); return dyes.getOrPut(k) { PorterDuffColorFilter(k, PorterDuff.Mode.SRC_IN) } }

        fun play(c: Canvas, b: ByteBuffer) {
            b.order(ByteOrder.nativeOrder()); b.position(0); val i = b.asIntBuffer(); n = i.limit(); if (w.size < n) w = IntArray(n + n / 2); i.get(w, 0, n)
            p = 0; holes = false; words = n; ox = 0f; oy = 0f; saved = -1; tilted = false; dim = 1f; nth = 0
            val s = c.save(); run(c); c.restoreToCount(s)
        }
        /** until the matching end */
        private fun run(c: Canvas) {
            while (p < n) when (val o = u()) {
                1 -> { val s = saved; val a = ox; val b = oy; val t = tilted; saved = -1; ox += f(); oy += f(); run(c); if (saved >= 0) c.restoreToCount(saved); saved = s; ox = a; oy = b; tilted = t }
                2 -> return
                3 -> part(c)
                4 -> { settle(c); val x = f(); val y = f(); c.scale(x, y, f(), f()) }
                5 -> { settle(c); val d = f(); c.rotate(d, f(), f()); if (d % 90f != 0f) tilted = true }
                6 -> { settle(c); c.clipRect(rect()) }
                7 -> { settle(c); c.clipPath(path()) }
                8 -> {
                    val end = p + w[p]; p++; val a = f().coerceIn(0f, 1f); val r = rect()
                    // (one thing on its own can just be drawn fainter; more than one has to be faded as a whole)
                    if (alone(p, end)) { val d = dim; dim *= a; part(c); dim = d } else { val s = c.saveLayerAlpha(r, (a * dim * 255).toInt()); val d = dim; dim = 1f; part(c); dim = d; c.restoreToCount(s) }
                }
                9 -> if (w[p + 4] == 0) { val r = rect(); p++; fill.style = Paint.Style.FILL; fill.pathEffect = null; fill.shader = null; fill.color = faint(u()); c.drawRect(r, fill) }
                     else { val a = f(); val b = f(); val d = f(); val e = f(); val k = paint(); if (90 !in skip) { c.translate(ox, oy); c.drawRect(a, b, d, e, k); c.translate(-ox, -oy) } }
                10 -> { val e = u(); val q = path(e.toLong()); val k = paint(); c.translate(ox, oy); c.drawPath(q, k); c.translate(-ox, -oy) }
                11 -> {
                    val wide = f(); val cap = u(); val join = u(); val k = u(); var d = FloatArray(k) { f() }; val ph = f(); val q = path(); val a = paint(); a.style = Paint.Style.STROKE; a.strokeWidth = wide
                    a.strokeCap = when (cap) { 1 -> Paint.Cap.ROUND; 2 -> Paint.Cap.SQUARE; else -> Paint.Cap.BUTT }; a.strokeJoin = when (join) { 1 -> Paint.Join.ROUND; 2 -> Paint.Join.BEVEL; else -> Paint.Join.MITER }
                    if (k > 0) { if (k % 2 == 1) d += d; a.pathEffect = DashPathEffect(d, ph) }; c.translate(ox, oy); c.drawPath(q, a); c.translate(-ox, -oy)
                }
                12 -> {
                    val b = pictures.get(u()); val r = rect(); val smooth = u() == 1; val tint = u(); val a = f()
                    pic.isFilterBitmap = smooth; pic.isAntiAlias = smooth; pic.alpha = (a.coerceIn(0f, 1f) * dim * 255).toInt(); pic.colorFilter = if (tint == 0) null else dye(tint); if (b != null && 12 !in skip) c.drawBitmap(b, null, r, pic)
                }
                13 -> { val s = texts.get(u()) ?: ""; val x = f() + ox; val y = f() + oy; val z = f(); ink.typeface = face(u()); ink.color = faint(u()); ink.textSize = z; ink.letterSpacing = f() / z; ink.textSkewX = if (u() == 1) -.2f else 0f; c.drawText(s, x, y, ink) }
                14 -> { val end = p + w[p]; p++; val r = f(); val b = rect(); if (r > .3f && 14 !in skip) soft(c, b, r, 0, end) else part(c) }
                15 -> {
                    val end = p + w[p]; p++; val r = f(); val x = f(); val y = f(); val k = u(); val b = rect(); val from = p; b.offset(x, y)
                    if (Color.alpha(k) > 0 && 15 !in skip) {      // the same again underneath, all in the shadow's colour
                        if (r > 1.5f) soft(c, b, r * .55f, k, end, x, y)
                        else { val a = ox; val d = oy; ox += x; oy += y; layer.reset(); layer.colorFilter = dye(k); val l = c.saveLayer(b, layer); part(c); c.restoreToCount(l); ox = a; oy = d }
                        p = from
                    }
                    part(c)
                }
                16 -> { val m = FloatArray(20) { f() }; for (i in 0..3) m[i * 5 + 4] *= 255f; val b = rect(); layer.reset(); layer.colorFilter = ColorMatrixColorFilter(m); if (16 in skip) part(c) else { val s = c.saveLayer(b, layer); part(c); c.restoreToCount(s) } }
                17 -> { val s = c.saveLayer(rect(), null); part(c); c.restoreToCount(s) }
                18 -> { val b = rect(); layer.reset(); layer.xfermode = PorterDuffXfermode(PorterDuff.Mode.DST_IN); val s = c.saveLayer(b, layer); part(c); c.restoreToCount(s) }
                19 -> { holes = true; c.drawRect(rect(), clear) }
                20 -> {
                    val k = u(); var i = p; p += k * 4; val q = faint(u())
                    // (squares side by side, with no soft edges to show a line between them; turned a little, they need the soft edges)
                    if (tilted) { fill.style = Paint.Style.FILL; fill.pathEffect = null; fill.shader = null; fill.color = q; val e = i + k * 4; val t = paths.getOrPut(hash(i, e)) { Path().apply { var j = i; while (j < e) { addRect(fl(j), fl(j + 1), fl(j + 2), fl(j + 3), Path.Direction.CW); j += 4 } } }; c.translate(ox, oy); c.drawPath(t, fill); c.translate(-ox, -oy) }
                    else { block.color = q; val e = i + k * 4; while (i < e) { c.drawRect(fl(i) + ox, fl(i + 1) + oy, fl(i + 2) + ox, fl(i + 3) + oy, block); i += 4 } }
                }
                else -> { android.util.Log.e("soultied", "op $o at $p"); p = n }
            }
        }
        /** nothing in here but one square, picture or word (and where it goes) */
        private fun alone(from: Int, end: Int): Boolean {
            var i = from; var k = 0
            while (i < end) when (w[i]) { 1 -> i += 3; 2, 3 -> i++; 6 -> i += 5; 9 -> { if (w[i + 5] != 0) return false; i += 7; k++ }; 12 -> { i += 9; k++ }; 13 -> { i += 9; k++ }; 20 -> { i += 3 + w[i + 1] * 4; k++ }; else -> return false }
            return k <= 1
        }

        // Glows and soft shadows: drawn small, softened, and stretched back up. The same one again is only looked up.
        private class Glow(val b: Bitmap, val hash: Long, val shape: Long, val t: Long)
        private val glows = Kept<Glow>(160)
        private val lately = ArrayList<Glow?>()
        private var nth = 0
        private val smooth = Paint(Paint.FILTER_BITMAP_FLAG)
        private fun soft(c: Canvas, b0: RectF, r: Float, tint: Int, end: Int, x: Float = 0f, y: Float = 0f) {
            val b = RectF(b0); val from = p; val wide = b.width(); val tall = b.height(); val i = nth++
            if (wide <= 0f || tall <= 0f) { p = end; return }
            // (3 dots of softness is all it takes to look smooth when it's stretched)
            val s = minOf(3f / r, 3f, 700f / maxOf(wide, tall)); val shape = (((wide * 8).toLong() shl 24) xor (tall * 8).toLong() xor ((r * 16).toLong() shl 48)) * 31 + tint
            val key = hash(from, end) * 31 + shape; val now = android.os.SystemClock.uptimeMillis(); while (lately.size <= i) lately.add(null)
            // (a shadow of something that's moving about inside needn't be made again every frame)
            val was = lately[i]
            val g = glows[key] ?: if (tint != 0 && was != null && was.shape == shape && now - was.t < 350) was else {
                val iw = kotlin.math.ceil(wide * s).toInt().coerceAtLeast(1); val ih = kotlin.math.ceil(tall * s).toInt().coerceAtLeast(1)
                val m = Bitmap.createBitmap(iw, ih, Bitmap.Config.ARGB_8888); val k = Canvas(m); k.scale(iw / wide, ih / tall)
                val a = ox; val d = oy; val sv = saved; val t = tilted; val q = dim; val nt = nth; ox = a + x - b.left; oy = d + y - b.top; saved = -1; dim = 1f; run(k); ox = a; oy = d; saved = sv; tilted = t; dim = q; nth = nt
                blur(m, r * s, tint); Glow(m, key, shape, now).also { glows[key] = it }
            }
            lately[i] = g; p = end; smooth.alpha = (dim * 255).toInt(); c.drawBitmap(g.b, null, b, smooth)
        }
        private var px = IntArray(0)
        private var qx = IntArray(0)
        /** three passes of a box, which comes out as good as round */
        private fun blur(m: Bitmap, r: Float, tint: Int) {
            val wd = m.width; val h = m.height; val z = wd * h; if (px.size < z) { px = IntArray(z); qx = IntArray(z) }
            m.copyPixelsToBuffer(IntBuffer.wrap(px, 0, z)); val e = maxOf(1, Math.round((kotlin.math.sqrt(4f * r * r + 1f) - 1f) / 2f))
            repeat(3) { pass(px, qx, wd, h, e); pass(qx, px, h, wd, e) }
            if (tint != 0) { val ta = tint ushr 24; val tr = (tint shr 16) and 255; val tg = (tint shr 8) and 255; val tb = tint and 255; for (i in 0 until z) { val a = (px[i] ushr 24) * ta / 255; px[i] = (a shl 24) or ((tb * a / 255) shl 16) or ((tg * a / 255) shl 8) or (tr * a / 255) } }
            m.copyPixelsFromBuffer(IntBuffer.wrap(px, 0, z))
        }
        /** along each row, writing it out as a column */
        private fun pass(a: IntArray, o: IntArray, wd: Int, h: Int, e: Int) {
            val d = 2 * e + 1
            for (y in 0 until h) {
                var s0 = 0; var s1 = 0; var s2 = 0; var s3 = 0; val row = y * wd
                for (x in 0 until minOf(e, wd)) { val v = a[row + x]; s0 += v and 255; s1 += (v shr 8) and 255; s2 += (v shr 16) and 255; s3 += v ushr 24 }
                for (x in 0 until wd) {
                    if (x + e < wd) { val v = a[row + x + e]; s0 += v and 255; s1 += (v shr 8) and 255; s2 += (v shr 16) and 255; s3 += v ushr 24 }
                    o[x * h + y] = (s0 / d) or ((s1 / d) shl 8) or ((s2 / d) shl 16) or ((s3 / d) shl 24)
                    if (x - e >= 0) { val v = a[row + x - e]; s0 -= v and 255; s1 -= (v shr 8) and 255; s2 -= (v shr 16) and 255; s3 -= v ushr 24 }
                }
            }
        }
    }
}
