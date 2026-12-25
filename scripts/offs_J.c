#include <linux/fs.h>
#include <linux/tty_driver.h>
#include <linux/tty_ldisc.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs_J(void) {
S(file_operations) S(inode_operations) S(tty_operations) S(tty_ldisc_ops)
O(file_operations,iopoll) O(file_operations,iterate_shared) O(file_operations,poll) O(file_operations,unlocked_ioctl) O(file_operations,compat_ioctl) O(file_operations,check_flags) O(file_operations,splice_write) O(file_operations,splice_read) O(file_operations,splice_eof) O(file_operations,setlease) O(file_operations,fallocate) O(file_operations,copy_file_range) O(file_operations,remap_file_range) O(file_operations,fadvise) O(file_operations,uring_cmd) O(file_operations,uring_cmd_iopoll)
O(inode_operations,rename) O(inode_operations,listxattr) O(inode_operations,fiemap) O(inode_operations,get_acl) O(inode_operations,set_acl) O(inode_operations,fileattr_set) O(inode_operations,fileattr_get)
O(tty_operations,ioctl) O(tty_operations,compat_ioctl) O(tty_operations,break_ctl) O(tty_operations,tiocmget) O(tty_operations,tiocmset) O(tty_operations,resize) O(tty_operations,get_icount) O(tty_operations,get_serial) O(tty_operations,set_serial)
O(tty_ldisc_ops,set_termios) O(tty_operations,set_termios) O(tty_ldisc_ops,ioctl) O(tty_ldisc_ops,compat_ioctl) O(tty_ldisc_ops,poll)
}
