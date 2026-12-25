#include <linux/fs.h>
#include <linux/mm.h>
#include <linux/xattr.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs8_J(void);
void offs8_J(void) { S(vm_operations_struct) O(vm_operations_struct,page_mkwrite) O(vm_operations_struct,pfn_mkwrite) S(xattr_handler) O(xattr_handler,set) O(xattr_handler,get) S(super_operations) O(super_operations,show_options) S(address_space_operations) O(address_space_operations,writepages) }
