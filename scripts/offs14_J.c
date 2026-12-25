#include <linux/fs.h>
#include <linux/fs_context.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs14_J(void);
void offs14_J(void) { S(file_system_type) O(file_system_type,init_fs_context) O(file_system_type,name) }
