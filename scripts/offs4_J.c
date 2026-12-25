#include <linux/fs.h>
#include <linux/blkdev.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs4_J(void);
void offs4_J(void) { S(super_operations) O(super_operations,statfs) O(super_operations,freeze_fs) O(super_operations,unfreeze_fs)
S(block_device_operations) O(block_device_operations,ioctl) O(block_device_operations,compat_ioctl) O(block_device_operations,getgeo) O(block_device_operations,set_read_only)
S(address_space_operations) O(address_space_operations,swap_activate) O(address_space_operations,swap_deactivate) O(address_space_operations,swap_rw) O(address_space_operations,bmap) }
