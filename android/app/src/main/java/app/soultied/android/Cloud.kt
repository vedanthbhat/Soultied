package app.soultied.android

import android.content.Context
import androidx.credentials.CredentialManager
import androidx.credentials.CredentialManagerCallback
import androidx.credentials.GetCredentialRequest
import androidx.credentials.GetCredentialResponse
import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.credentials.exceptions.GetCredentialException
import com.google.android.gms.tasks.Task
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import com.google.firebase.FirebaseApp
import com.google.firebase.FirebaseOptions
import com.google.firebase.Timestamp
import com.google.firebase.auth.*
import com.google.firebase.firestore.*
import org.json.JSONArray
import org.json.JSONObject

/**
 * Firestore and signing in. Swift's half is swift/Android/Cloud.swift: JSON goes back and forth, with {"$t": [s, ns]} for a
 * time, {"$now": 1} for the server's own, {"$delete": 1} and {"$union": […]}.
 */
class Cloud(private val a: MainActivity) {
    companion object {
        fun ready(c: Context): Boolean {
            if (FirebaseApp.getApps(c).isEmpty()) FirebaseApp.initializeApp(c, FirebaseOptions.Builder().setApiKey(c.getString(R.string.fb_key)).setApplicationId(c.getString(R.string.fb_app)).setProjectId(c.getString(R.string.fb_project)).setGcmSenderId(c.getString(R.string.fb_sender)).setStorageBucket(c.getString(R.string.fb_bucket)).build())
            return true
        }
    }
    init { ready(a.applicationContext) }
    private val db = FirebaseFirestore.getInstance()
    private val auth = FirebaseAuth.getInstance()
    private val ears = HashMap<Int, () -> Unit>()

    private fun out(v: Any?): Any = when (v) {
        null -> JSONObject.NULL
        is Timestamp -> JSONObject().put("\$t", JSONArray().put(v.seconds).put(v.nanoseconds))
        is Map<*, *> -> JSONObject().apply { for ((k, x) in v) put(k as String, out(x)) }
        is List<*> -> JSONArray().apply { for (x in v) put(out(x)) }
        is Double -> if (v.isFinite()) v else 0
        is Number, is Boolean, is String -> v
        else -> v.toString()
    }
    private fun into(v: Any?): Any? = when (v) {
        null, JSONObject.NULL -> null
        is JSONObject -> when {
            v.length() == 1 && v.has("\$t") -> v.getJSONArray("\$t").let { Timestamp(it.getLong(0), it.getInt(1)) }
            v.length() == 1 && v.has("\$now") -> FieldValue.serverTimestamp()
            v.length() == 1 && v.has("\$delete") -> FieldValue.delete()
            v.length() == 1 && v.has("\$union") -> FieldValue.arrayUnion(*list(v.getJSONArray("\$union")).toTypedArray())
            else -> doc(v)
        }
        is JSONArray -> list(v)
        is Int -> v.toLong()
        is java.math.BigDecimal -> v.toDouble()
        else -> v
    }
    private fun list(a: JSONArray) = (0 until a.length()).map { into(a.get(it)) }
    private fun doc(o: JSONObject): Map<String, Any?> = o.keys().asSequence().associateWith { into(o.get(it)) }

    private fun query(d: JSONObject): Query {
        var q: Query = db.collection(d.getString("in")); val l = d.getJSONArray("where")
        for (i in 0 until l.length()) { val w = l.getJSONObject(i); val f = w.getString("field").let { if (it.isEmpty()) FieldPath.documentId() else FieldPath.of(it) }; val v = into(w.get("value"))
            q = when (w.getString("op")) { "==" -> q.whereEqualTo(f, v); ">=" -> q.whereGreaterThanOrEqualTo(f, v!!); ">" -> q.whereGreaterThan(f, v!!); "<" -> q.whereLessThan(f, v!!); else -> q.whereArrayContains(f, v!!) } }
        if (d.has("by")) q = q.orderBy(d.getString("by"), if (d.optBoolean("down")) Query.Direction.DESCENDING else Query.Direction.ASCENDING)
        if (d.has("limit")) q = q.limit(d.getLong("limit")); return q
    }
    private fun row(s: DocumentSnapshot) = JSONObject().put("id", s.id).put("doc", out(s.data))
    private fun rows(l: Iterable<DocumentSnapshot>) = JSONObject().put("rows", JSONArray().apply { for (s in l) put(row(s)) })
    private fun wrong(e: Throwable?) = JSONObject().put("error", e?.localizedMessage ?: "That didn’t work").put("code", (e as? FirebaseFirestoreException)?.code?.value() ?: 1)
    private fun <T> Task<T>.then(done: (JSONObject) -> Unit, f: (T) -> JSONObject = { JSONObject() }) { addOnCompleteListener { done(if (it.isSuccessful) f(it.result) else wrong(it.exception)) } }
    private fun tell(ear: Int, d: JSONObject) = a.phone.say("cloud", d.put("ear", ear))

    fun run(what: String, d: JSONObject, done: (JSONObject) -> Unit) {
        when (what) {
            "cloud.get" -> db.document(d.getString("path")).get().then(done) { JSONObject().put("doc", if (it.exists()) out(it.data) else JSONObject.NULL) }
            "cloud.query" -> query(d).get().then(done) { rows(it.documents) }
            "cloud.set" -> { val r = db.document(d.getString("path")); val x = doc(d.getJSONObject("doc")); (if (d.optBoolean("merge")) r.set(x, SetOptions.merge()) else r.set(x)).then(done) }
            // (names as they are, dots and all: Firestore would read a dot as a way in)
            "cloud.update" -> { val x = doc(d.getJSONObject("doc")); db.document(d.getString("path")).update(x).then(done) }
            "cloud.commit" -> { val b = db.batch(); val l = d.getJSONArray("writes"); for (i in 0 until l.length()) { val w = l.getJSONObject(i); val r = db.document(w.getString("path")); val x = doc(w.getJSONObject("doc")); if (w.optBoolean("merge")) b.set(r, x, SetOptions.merge()) else b.set(r, x) }; b.commit().then(done) }
            "cloud.delete" -> db.document(d.getString("path")).delete().then(done)
            "cloud.add" -> db.collection(d.getString("in")).add(doc(d.getJSONObject("doc"))).then(done)
            "cloud.doc" -> { val e = d.getInt("ear"); val r = db.document(d.getString("path")).addSnapshotListener { s, x -> tell(e, if (x != null) wrong(x) else JSONObject().put("doc", if (s?.exists() == true) out(s.data) else JSONObject.NULL)) }; ears[e] = { r.remove() }; done(JSONObject()) }
            "cloud.rows" -> { val e = d.getInt("ear"); val r = query(d).addSnapshotListener { s, x -> tell(e, if (x != null) wrong(x) else rows(s!!.documents)) }; ears[e] = { r.remove() }; done(JSONObject()) }
            "cloud.added" -> { val e = d.getInt("ear"); val r = query(d).addSnapshotListener { s, x -> tell(e, if (x != null) wrong(x) else rows(s!!.documentChanges.filter { it.type == DocumentChange.Type.ADDED }.map { it.document })) }; ears[e] = { r.remove() }; done(JSONObject()) }
            "cloud.hush" -> { ears.remove(d.getInt("ear"))?.invoke(); done(JSONObject()) }
            "auth.watch" -> { val e = d.getInt("ear"); val l = FirebaseAuth.AuthStateListener { f -> val u = f.currentUser; tell(e, JSONObject().apply { if (u != null) { put("uid", u.uid); put("name", u.displayName ?: JSONObject.NULL); put("email", u.email ?: JSONObject.NULL) } }) }; auth.addAuthStateListener(l); ears[e] = { auth.removeAuthStateListener(l) }; done(JSONObject()) }
            "auth.token" -> auth.currentUser?.getIdToken(false)?.then(done) { JSONObject().put("token", it.token) } ?: done(JSONObject().put("error", "signed out"))
            "auth.out" -> { auth.signOut(); done(JSONObject()) }
            "auth.in" -> if (d.getString("with") == "google") google(done) { auth.signInWithCredential(it) } else auth.startActivityForSignInWithProvider(a, apple()).then(done)
            "auth.delete" -> { val u = auth.currentUser ?: return done(JSONObject())      // (once more, so it's really you; then it goes)
                val gone = { r: JSONObject -> if (r.has("error")) done(r) else u.delete().then(done) }
                if (u.providerData.any { it.providerId == "google.com" }) google(gone) { u.reauthenticateAndRetrieveData(it) } else u.startActivityForReauthenticateWithProvider(a, apple()).then(gone) }
            else -> done(JSONObject().put("error", what))
        }
    }

    private fun apple() = OAuthProvider.newBuilder("apple.com").setScopes(listOf("email", "name")).build()
    private fun google(done: (JSONObject) -> Unit, with: (AuthCredential) -> Task<AuthResult>) {
        val id = a.getString(R.string.google_web_client); if (id.isEmpty()) return done(JSONObject().put("error", "Google sign-in isn’t set up in this build yet"))
        val q = GetCredentialRequest.Builder().addCredentialOption(GetSignInWithGoogleOption.Builder(id).build()).build()
        CredentialManager.create(a).getCredentialAsync(a, q, null, a.mainExecutor, object : CredentialManagerCallback<GetCredentialResponse, GetCredentialException> {
            override fun onResult(r: GetCredentialResponse) { try { with(GoogleAuthProvider.getCredential(GoogleIdTokenCredential.createFrom(r.credential.data).idToken, null)).then(done) } catch (e: Exception) { done(wrong(e)) } }
            override fun onError(e: GetCredentialException) = done(wrong(e).put("code", if (e is GetCredentialCancellationException) 1001 else 1))
        })
    }
}
