#include <linux/blk-mq.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs17_J(void);
void offs17_J(void) { S(blk_mq_ops) O(blk_mq_ops,poll) }
