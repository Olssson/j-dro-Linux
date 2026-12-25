#include <linux/fs.h>
#include <linux/fs_context.h>
#include <linux/netdevice.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs6_J(void);
void offs6_J(void) { S(file_operations) O(file_operations,read_iter) O(file_operations,write_iter) O(file_operations,mmap_prepare) O(file_operations,open) O(file_operations,release) O(file_operations,fsync) O(file_operations,llseek)
S(fs_context_operations) O(fs_context_operations,reconfigure) O(fs_context_operations,get_tree) }
