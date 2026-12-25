#include <linux/tty.h>
#include <linux/tty_driver.h>
#include <linux/device.h>
#include <linux/proc_ns.h>
#include <linux/fs.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs22_J(void);
void offs22_J(void) { S(tty_operations) O(tty_operations,wait_until_sent) S(class_interface) O(class_interface,add_dev) O(class_interface,remove_dev) S(proc_ns_operations) O(proc_ns_operations,install) S(inode_operations) O(inode_operations,symlink) O(inode_operations,tmpfile) }
