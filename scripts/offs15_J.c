#include <linux/kernfs.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs15_J(void);
void offs15_J(void) { S(kernfs_ops) O(kernfs_ops,open) O(kernfs_ops,release) O(kernfs_ops,seq_show) O(kernfs_ops,seq_start) O(kernfs_ops,seq_next) O(kernfs_ops,seq_stop) O(kernfs_ops,read) O(kernfs_ops,write) O(kernfs_ops,poll) O(kernfs_ops,mmap) O(kernfs_ops,llseek) }
