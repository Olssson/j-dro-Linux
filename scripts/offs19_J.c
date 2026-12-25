#include <linux/clocksource.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs19_J(void);
void offs19_J(void) { S(clocksource) O(clocksource,suspend) O(clocksource,resume) }
