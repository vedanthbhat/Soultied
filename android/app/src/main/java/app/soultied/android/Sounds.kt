package app.soultied.android

import android.media.*
import android.os.Handler
import android.os.Looper
import org.json.JSONObject
import java.io.File
import java.nio.ByteOrder
import kotlin.math.log10
import kotlin.math.max

/** Everything the app plays and records: files (AVAudioPlayer's stand-in), the made-up game sounds, the games' loops, and voice notes. */
object Sounds {
    var phone: Phone? = null
    private val main = Handler(Looper.getMainLooper())
    private val music = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build()
    private val game = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_GAME).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build()

    // ---- files

    private class Song(val m: MediaPlayer) { var ready = false; var wants = false; var from = 0.0; var volume = 1f; var fade = 0 }
    private val songs = HashMap<Int, Song>()
    private var held = emptyList<Int>()
    val playing get() = songs.values.any { it.wants } || loop != null

    fun player(d: JSONObject) {
        val i = d.getInt("player"); val s = songs[i]
        when (d.getString("do")) {
            "make" -> try {
                val m = MediaPlayer(); val n = Song(m); songs[i] = n; m.setAudioAttributes(music); m.setDataSource(d.getString("with"))
                m.setOnPreparedListener { n.ready = true; m.setVolume(n.volume, n.volume); if (n.wants) { if (n.from > 0) m.seekTo((n.from * 1000).toLong(), MediaPlayer.SEEK_CLOSEST); m.start() } }
                m.setOnCompletionListener { if (!m.isLooping) { n.wants = false; n.from = 0.0; phone?.say("player", JSONObject().put("player", i).put("ok", true)) } }
                m.setOnErrorListener { _, _, _ -> n.wants = false; phone?.say("player", JSONObject().put("player", i).put("ok", false)); true }
                m.prepareAsync()
            } catch (e: Exception) { songs.remove(i); phone?.say("player", JSONObject().put("player", i).put("ok", false)) }
            "play" -> s?.let { it.wants = true; it.from = d.optDouble("with", 0.0); if (it.ready) { if (kotlin.math.abs(it.m.currentPosition / 1000.0 - it.from) > .15) it.m.seekTo((it.from * 1000).toLong(), MediaPlayer.SEEK_CLOSEST); it.m.start() } }
            "pause" -> s?.let { it.wants = false; if (it.ready && it.m.isPlaying) it.m.pause() }
            "seek" -> s?.let { it.from = d.getDouble("with"); if (it.ready) it.m.seekTo((it.from * 1000).toLong(), MediaPlayer.SEEK_CLOSEST) }
            "loops" -> s?.m?.isLooping = d.getInt("with") != 0
            "volume" -> s?.let { it.fade++; it.volume = d.getDouble("with").toFloat(); if (it.ready) it.m.setVolume(it.volume, it.volume) }
            "fade" -> s?.let { fade(it, d.getDouble("with").toFloat(), d.getDouble("secs")) }
            "rate" -> s?.let { if (it.ready && it.m.isPlaying) it.m.playbackParams = it.m.playbackParams.setSpeed(d.getDouble("with").toFloat()) }
            "drop" -> { songs.remove(i)?.let { it.wants = false; it.m.release() } }
        }
    }
    private fun fade(s: Song, to: Float, secs: Double) {
        val turn = ++s.fade; val from = s.volume; val n = max(1, (secs * 30).toInt())
        for (k in 1..n) main.postDelayed({ if (s.fade == turn && s in songs.values) { s.volume = from + (to - from) * k / n; if (s.ready) s.m.setVolume(s.volume, s.volume) } }, (k * 33).toLong())
    }

    /** put away: everything stops; back again: what was playing carries on */
    fun front(on: Boolean) {
        if (on) { for (i in held) songs[i]?.let { if (it.wants && it.ready) it.m.start() }; held = emptyList(); loop?.t?.play() }
        else { held = songs.filter { it.value.wants && it.value.ready && it.value.m.isPlaying }.keys.toList(); for (i in held) songs[i]?.m?.pause(); loop?.t?.pause() }
        away = !on
    }
    @Volatile private var away = false

    // ---- made-up sounds: Swift fills the buffer (Chiptune.swift)

    @Volatile private var making = false
    fun synth(on: Boolean) {
        if (!on) { making = false; return }
        if (making) return
        making = true
        Thread({
            android.os.Process.setThreadPriority(android.os.Process.THREAD_PRIORITY_AUDIO)
            val f = AudioFormat.Builder().setEncoding(AudioFormat.ENCODING_PCM_FLOAT).setSampleRate(44100).setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build()
            val least = AudioTrack.getMinBufferSize(44100, AudioFormat.CHANNEL_OUT_MONO, AudioFormat.ENCODING_PCM_FLOAT)
            val t = AudioTrack.Builder().setAudioAttributes(game).setAudioFormat(f).setBufferSizeInBytes(max(least, 2048 * 4)).setPerformanceMode(AudioTrack.PERFORMANCE_MODE_LOW_LATENCY).build()
            val b = FloatArray(512); t.play()
            while (making) { if (away) { t.pause(); while (away && making) Thread.sleep(80); t.play() }; Native.synth(b, b.size); t.write(b, 0, b.size, AudioTrack.WRITE_BLOCKING) }
            t.stop(); t.release()
        }, "sounds").start()
    }

    // ---- a game's loop, and its tenser twin, in step

    private class Loop(val a: ShortArray, val b: ShortArray?, val ch: Int, val rate: Int, val from: Int, val n: Int) { @Volatile var on = true; @Volatile var va = 0f; @Volatile var vb = 0f; @Volatile var speed = 1f; lateinit var t: AudioTrack }
    @Volatile private var loop: Loop? = null
    private var turn = 0
    fun mix(a: Float, b: Float, r: Float) { loop?.let { it.va = a; it.vb = b; it.speed = r } }
    fun loop(d: JSONObject) {
        val mine = ++turn; loop?.on = false; loop = null; if (d.getString("do") != "play") return
        val l = d.getJSONArray("files"); val files = (0 until l.length()).map { l.getString(it) }; val from = d.getDouble("from"); val secs = d.getDouble("secs")
        Thread({
            val x = files.map { decode(it) ?: return@Thread }; val (pcm, ch, rate) = x[0]; val s = (from * rate).toInt(); val n = (secs * rate).toInt(); if (pcm.size < (s + n) * ch) return@Thread
            val p = Loop(pcm, x.getOrNull(1)?.first?.takeIf { it.size >= (s + n) * ch }, ch, rate, s, n)
            val f = AudioFormat.Builder().setEncoding(AudioFormat.ENCODING_PCM_16BIT).setSampleRate(rate).setChannelMask(if (ch == 2) AudioFormat.CHANNEL_OUT_STEREO else AudioFormat.CHANNEL_OUT_MONO).build()
            p.t = AudioTrack.Builder().setAudioAttributes(game).setAudioFormat(f).setBufferSizeInBytes(max(AudioTrack.getMinBufferSize(rate, f.channelMask, f.encoding), 8192)).build()
            if (mine != turn) { p.t.release(); return@Thread }
            loop = p; if (!away) p.t.play(); val o = ShortArray(1024 * ch); var at = 0; var va = 0f; var vb = 0f; var sp = 1f
            while (p.on) {
                if (away) { Thread.sleep(80); continue }
                for (i in 0 until 1024) {      // (the volumes slide over each piece, so they never click)
                    va += (p.va - va) * .002f; vb += (p.vb - vb) * .002f; val q = (p.from + at) * ch
                    for (c in 0 until ch) { var v = p.a[q + c] * va; p.b?.let { v += it[q + c] * vb }; o[i * ch + c] = v.toInt().coerceIn(-32768, 32767).toShort() }
                    if (++at >= p.n) at = 0
                }
                if (p.speed != sp) { sp = p.speed; try { p.t.playbackParams = p.t.playbackParams.setSpeed(sp).setPitch(1f) } catch (_: Exception) {} }
                p.t.write(o, 0, o.size)
            }
            p.t.stop(); p.t.release()
        }, "loop").start()
    }
    private fun decode(f: String): Triple<ShortArray, Int, Int>? = try {
        val e = MediaExtractor(); e.setDataSource(f); val i = (0 until e.trackCount).first { e.getTrackFormat(it).getString(MediaFormat.KEY_MIME)!!.startsWith("audio/") }; e.selectTrack(i); val form = e.getTrackFormat(i)
        val c = MediaCodec.createDecoderByType(form.getString(MediaFormat.KEY_MIME)!!); c.configure(form, null, null, 0); c.start(); val info = MediaCodec.BufferInfo(); var fed = false; var ch = form.getInteger(MediaFormat.KEY_CHANNEL_COUNT); var rate = form.getInteger(MediaFormat.KEY_SAMPLE_RATE)
        var out = ShortArray(rate * ch * 40); var n = 0
        while (true) {
            if (!fed) { val k = c.dequeueInputBuffer(5000); if (k >= 0) { val z = e.readSampleData(c.getInputBuffer(k)!!, 0); if (z < 0) { c.queueInputBuffer(k, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM); fed = true } else { c.queueInputBuffer(k, 0, z, e.sampleTime, 0); e.advance() } } }
            val k = c.dequeueOutputBuffer(info, 5000)
            if (k == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED) { ch = c.outputFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT); rate = c.outputFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE) }
            else if (k >= 0) { val b = c.getOutputBuffer(k)!!.order(ByteOrder.nativeOrder()); b.position(info.offset); b.limit(info.offset + info.size); val s = b.asShortBuffer(); val m = s.remaining(); if (n + m > out.size) out = out.copyOf(max(out.size * 2, n + m)); s.get(out, n, m); n += m; c.releaseOutputBuffer(k, false); if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) break }
        }
        c.stop(); c.release(); e.release(); Triple(out.copyOf(n), ch, rate)
    } catch (e: Exception) { android.util.Log.e("soultied", f, e); null }

    // ---- voice notes

    private var rec: MediaRecorder? = null
    private val meter = object : Runnable { override fun run() { val r = rec ?: return; val a = r.maxAmplitude; phone?.say("recorder", JSONObject().put("power", if (a <= 0) -60.0 else 20 * log10(a / 32767.0))); main.postDelayed(this, 66) } }
    fun record(d: JSONObject, done: (JSONObject) -> Unit) {
        if (d.getString("do") == "start") {
            val r = if (android.os.Build.VERSION.SDK_INT >= 31) MediaRecorder(MainActivity.app) else @Suppress("DEPRECATION") MediaRecorder()
            r.setAudioSource(MediaRecorder.AudioSource.MIC); r.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4); r.setAudioEncoder(MediaRecorder.AudioEncoder.AAC); r.setAudioChannels(1); r.setAudioSamplingRate(24000); r.setAudioEncodingBitRate(32000)
            File(d.getString("path")).parentFile?.mkdirs(); r.setOutputFile(d.getString("path")); r.prepare(); r.start(); rec = r; main.post(meter); done(JSONObject().put("ok", true))
        } else { val r = rec; rec = null; val ok = try { r?.stop(); true } catch (e: Exception) { false }; r?.release(); done(JSONObject().put("ok", ok && r != null)) }
    }
}
