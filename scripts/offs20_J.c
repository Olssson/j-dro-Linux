#include <linux/fs.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs20_J(void);
void offs20_J(void) { S(super_operations) O(super_operations,dirty_inode) O(super_operations,write_inode) O(super_operations,sync_fs) O(super_operations,freeze_fs) O(super_operations,unfreeze_fs) }
