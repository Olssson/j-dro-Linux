#include <linux/syscore_ops.h>
#include <linux/platform_device.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs18_J(void);
void offs18_J(void) { S(syscore_ops) O(syscore_ops,suspend) O(syscore_ops,resume) O(syscore_ops,shutdown) S(platform_driver) O(platform_driver,suspend) O(platform_driver,resume) O(platform_driver,shutdown) }
