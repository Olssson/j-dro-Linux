#include <linux/fs.h>
#include <linux/tty.h>
#include <linux/tty_driver.h>
#include <linux/tty_ldisc.h>
#include <linux/device.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs23_J(void);
void offs23_J(void) { S(file_operations) O(file_operations,llseek) O(file_operations,show_fdinfo) S(super_operations) O(super_operations,dirty_inode) O(super_operations,shutdown) S(tty_operations) O(tty_operations,hangup) S(device_type) O(device_type,release) S(tty_ldisc_ops) O(tty_ldisc_ops,flush_buffer) }
