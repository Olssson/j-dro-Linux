#include <linux/blkdev.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs13_J(void);
void offs13_J(void) { S(blk_holder_ops) O(blk_holder_ops,freeze) O(blk_holder_ops,thaw) O(blk_holder_ops,mark_dead) S(address_space_operations) O(address_space_operations,write_begin) O(address_space_operations,write_end) }
