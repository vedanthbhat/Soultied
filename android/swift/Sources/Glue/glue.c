/* Between Kotlin (app.soultied.android.Native) and Swift (Sources/Phone). */
#include "glue.h"
#include <stdlib.h>
#include <string.h>
#ifdef __ANDROID__
#include <jni.h>
static JavaVM *vm; static jclass cls;
static jmethodID m_ask, m_width, m_fact, m_bytes, m_text, m_picture, m_forget, m_wake;

/* what Kotlin tells Swift */
void s_start(const char *args, const char *folder);
const void *s_frame(int *words); char *s_controls(void);
void s_resize(double w, double h, double t, double l, double b, double r, double k);
int s_down(int id, double x, double y); void s_move(int id, double x, double y); void s_up(int id, double x, double y, int cancelled);
int s_back(void); void s_told(int id, const char *what, const char *with); void s_chosen(int id, int i); void s_dated(int id, double ms);
void s_answer(int id, const char *json); void s_say(const char *what, const char *json); void s_phase(int p); void s_link(const char *u);
void s_pump(void); void s_synth(float *out, int n); int s_busy(void);

static JNIEnv *env_(void) { JNIEnv *e = NULL; if ((*vm)->GetEnv(vm, (void **)&e, JNI_VERSION_1_6) != JNI_OK) (*vm)->AttachCurrentThreadAsDaemon(vm, &e, NULL); return e; }
static jbyteArray up(JNIEnv *e, const void *p, int n) { jbyteArray a = (*e)->NewByteArray(e, n); if (a && n) (*e)->SetByteArrayRegion(e, a, 0, n, (const jbyte *)p); return a; }
static jbyteArray ups(JNIEnv *e, const char *s) { return up(e, s, (int)strlen(s)); }
static char *dn(JNIEnv *e, jbyteArray a, int *n) { if (!a) { if (n) *n = 0; return NULL; } int k = (*e)->GetArrayLength(e, a); char *p = malloc(k + 1); (*e)->GetByteArrayRegion(e, a, 0, k, (jbyte *)p); p[k] = 0; if (n) *n = k; return p; }
static void ok(JNIEnv *e) { if ((*e)->ExceptionCheck(e)) { (*e)->ExceptionDescribe(e); (*e)->ExceptionClear(e); } }

jint JNI_OnLoad(JavaVM *v, void *r) {
    vm = v; JNIEnv *e = env_(); jclass c = (*e)->FindClass(e, "app/soultied/android/Native"); cls = (*e)->NewGlobalRef(e, c);
    m_ask = (*e)->GetStaticMethodID(e, cls, "ask", "([B[B)V"); m_width = (*e)->GetStaticMethodID(e, cls, "width", "([BI)D"); m_fact = (*e)->GetStaticMethodID(e, cls, "fact", "([B[B)[B");
    m_bytes = (*e)->GetStaticMethodID(e, cls, "bytes", "([BLjava/nio/ByteBuffer;IID)[B"); m_text = (*e)->GetStaticMethodID(e, cls, "text", "(I[B)V"); m_picture = (*e)->GetStaticMethodID(e, cls, "picture", "(IIILjava/nio/ByteBuffer;)V");
    m_forget = (*e)->GetStaticMethodID(e, cls, "forget", "(I)V"); m_wake = (*e)->GetStaticMethodID(e, cls, "wake", "()V"); return JNI_VERSION_1_6;
}
void g_ask(const char *a, const char *b) { JNIEnv *e = env_(); jbyteArray x = ups(e, a), y = ups(e, b); (*e)->CallStaticVoidMethod(e, cls, m_ask, x, y); ok(e); (*e)->DeleteLocalRef(e, x); (*e)->DeleteLocalRef(e, y); }
double g_width(const char *s, int w) { JNIEnv *e = env_(); jbyteArray x = ups(e, s); double d = (*e)->CallStaticDoubleMethod(e, cls, m_width, x, w); ok(e); (*e)->DeleteLocalRef(e, x); return d; }
char *g_fact(const char *a, const char *b) { JNIEnv *e = env_(); jbyteArray x = ups(e, a), y = ups(e, b), r = (*e)->CallStaticObjectMethod(e, cls, m_fact, x, y); ok(e); char *o = dn(e, r, NULL); (*e)->DeleteLocalRef(e, x); (*e)->DeleteLocalRef(e, y); if (r) (*e)->DeleteLocalRef(e, r); return o; }
uint8_t *g_bytes(const char *w, const void *in, int n, int a, int b, double c, int *out) { JNIEnv *e = env_(); jbyteArray x = ups(e, w); jobject d = (*e)->NewDirectByteBuffer(e, (void *)in, n); jbyteArray r = (*e)->CallStaticObjectMethod(e, cls, m_bytes, x, d, a, b, c); ok(e); uint8_t *o = (uint8_t *)dn(e, r, out); (*e)->DeleteLocalRef(e, x); (*e)->DeleteLocalRef(e, d); if (r) (*e)->DeleteLocalRef(e, r); return o; }
void g_text(int id, const char *s) { JNIEnv *e = env_(); jbyteArray x = ups(e, s); (*e)->CallStaticVoidMethod(e, cls, m_text, id, x); ok(e); (*e)->DeleteLocalRef(e, x); }
/* Android wants colours already multiplied by how solid they are; done here, once, on the way over */
void g_picture(int id, int w, int h, const void *p) {
    static uint8_t *q; static size_t room; size_t n = (size_t)w * h * 4; if (n > room) { free(q); q = malloc(n); room = n; }
    const uint8_t *s = p; for (size_t i = 0; i < n; i += 4) { unsigned a = s[i + 3]; if (a == 255) memcpy(q + i, s + i, 4); else { q[i] = (s[i] * a + 127) / 255; q[i + 1] = (s[i + 1] * a + 127) / 255; q[i + 2] = (s[i + 2] * a + 127) / 255; q[i + 3] = a; } }
    JNIEnv *e = env_(); jobject d = (*e)->NewDirectByteBuffer(e, q, (jlong)n); (*e)->CallStaticVoidMethod(e, cls, m_picture, id, w, h, d); ok(e); (*e)->DeleteLocalRef(e, d);
}
void g_forget(int id) { JNIEnv *e = env_(); (*e)->CallStaticVoidMethod(e, cls, m_forget, id); ok(e); }
void g_wake(void) { JNIEnv *e = env_(); (*e)->CallStaticVoidMethod(e, cls, m_wake); ok(e); }

#define J(r, n) JNIEXPORT r JNICALL Java_app_soultied_android_Native_##n
J(void, start)(JNIEnv *e, jclass c, jbyteArray a, jbyteArray f) { char *x = dn(e, a, NULL), *y = dn(e, f, NULL); s_start(x, y); free(x); free(y); }
J(jobject, frame)(JNIEnv *e, jclass c) { int n = 0; const void *p = s_frame(&n); return p ? (*e)->NewDirectByteBuffer(e, (void *)p, (jlong)n * 4) : NULL; }
J(jbyteArray, controls)(JNIEnv *e, jclass c) { char *s = s_controls(); if (!s) return NULL; jbyteArray a = ups(e, s); free(s); return a; }
J(void, resize)(JNIEnv *e, jclass c, jdouble w, jdouble h, jdouble t, jdouble l, jdouble b, jdouble r, jdouble k) { s_resize(w, h, t, l, b, r, k); }
J(jboolean, down)(JNIEnv *e, jclass c, jint i, jdouble x, jdouble y) { return s_down(i, x, y) != 0; }
J(void, move)(JNIEnv *e, jclass c, jint i, jdouble x, jdouble y) { s_move(i, x, y); }
J(void, up)(JNIEnv *e, jclass c, jint i, jdouble x, jdouble y, jboolean k) { s_up(i, x, y, k); }
J(jboolean, back)(JNIEnv *e, jclass c) { return s_back() != 0; }
J(void, told)(JNIEnv *e, jclass c, jint i, jbyteArray a, jbyteArray b) { char *x = dn(e, a, NULL), *y = dn(e, b, NULL); s_told(i, x, y); free(x); free(y); }
J(void, chosen)(JNIEnv *e, jclass c, jint i, jint k) { s_chosen(i, k); }
J(void, dated)(JNIEnv *e, jclass c, jint i, jdouble ms) { s_dated(i, ms); }
J(void, answer)(JNIEnv *e, jclass c, jint i, jbyteArray a) { char *x = dn(e, a, NULL); s_answer(i, x); free(x); }
J(void, say)(JNIEnv *e, jclass c, jbyteArray a, jbyteArray b) { char *x = dn(e, a, NULL), *y = dn(e, b, NULL); s_say(x, y); free(x); free(y); }
J(void, phase)(JNIEnv *e, jclass c, jint p) { s_phase(p); }
J(void, link)(JNIEnv *e, jclass c, jbyteArray a) { char *x = dn(e, a, NULL); s_link(x); free(x); }
J(void, pump)(JNIEnv *e, jclass c) { s_pump(); }
J(jboolean, busy)(JNIEnv *e, jclass c) { return s_busy() != 0; }
J(void, synth)(JNIEnv *e, jclass c, jfloatArray a, jint n) { jfloat *p = (*e)->GetFloatArrayElements(e, a, NULL); s_synth(p, n); (*e)->ReleaseFloatArrayElements(e, a, p, 0); }
#else
/* (on a computer there's no Kotlin: tools/look.py stands in) */
void g_ask(const char *a, const char *b) {} double g_width(const char *s, int w) { return 0.6 * strlen(s); } char *g_fact(const char *a, const char *b) { return NULL; }
uint8_t *g_bytes(const char *w, const void *i, int n, int a, int b, double c, int *o) { *o = 0; return NULL; } void g_text(int i, const char *s) {} void g_picture(int i, int w, int h, const void *p) {} void g_forget(int i) {} void g_wake(void) {}
#endif
