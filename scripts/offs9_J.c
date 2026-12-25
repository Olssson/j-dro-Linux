#include <linux/tty_driver.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs9_J(void);
void offs9_J(void) { S(tty_operations) O(tty_operations,proc_show) }
