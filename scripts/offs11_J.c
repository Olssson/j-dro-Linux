#include <linux/tty.h>
#include <linux/tty_ldisc.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs11_J(void);
void offs11_J(void) { S(tty_ldisc_ops) O(tty_ldisc_ops,read) O(tty_ldisc_ops,receive_buf) O(tty_ldisc_ops,receive_buf2) O(tty_ldisc_ops,lookahead_buf) O(tty_ldisc_ops,write) }
