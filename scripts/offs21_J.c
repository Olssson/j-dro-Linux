#include <linux/fs.h>
#include <linux/xattr.h>
#include <linux/regset.h>
#include <linux/mm.h>
#include <linux/pci.h>
#include <linux/virtio.h>
#include <linux/platform_device.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs21_J(void);
void offs21_J(void) { S(super_operations) O(super_operations,put_super) O(super_operations,evict_inode) S(address_space_operations) O(address_space_operations,writepages) S(xattr_handler) O(xattr_handler,set) O(xattr_handler,get) S(user_regset) O(user_regset,set) O(user_regset,regset_get) O(user_regset,active) S(vm_operations_struct) O(vm_operations_struct,access) S(pci_driver) O(pci_driver,remove) O(pci_driver,err_handler) S(virtio_driver) O(virtio_driver,remove) S(platform_driver) O(platform_driver,remove) }
