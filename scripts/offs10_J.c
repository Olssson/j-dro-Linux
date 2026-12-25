#include <linux/fs.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs10_J(void);
void offs10_J(void) { S(super_operations) O(super_operations,put_super) O(super_operations,freeze_fs) O(super_operations,unfreeze_fs) O(super_operations,shutdown) O(super_operations,nr_cached_objects) O(super_operations,free_cached_objects) }
