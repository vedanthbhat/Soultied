#pragma once
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
/* what Swift asks of Kotlin (Native.kt). Text is UTF-8. */
void g_ask(const char *what, const char *with);
double g_width(const char *s, int weight);
char *g_fact(const char *what, const char *with);              /* free() it; NULL if there's nothing to say */
uint8_t *g_bytes(const char *what, const void *in, int n, int a, int b, double c, int *out); /* free() it */
void g_text(int id, const char *s);
void g_picture(int id, int w, int h, const void *rgba);
void g_forget(int id);
void g_wake(void);
#ifdef __cplusplus
}
#endif
