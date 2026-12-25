#include <linux/fs.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs5_J(void);
void offs5_J(void) { O(super_operations,write_inode) O(super_operations,sync_fs) O(super_operations,dirty_inode) O(file_operations,write_iter) O(file_operations,fsync)
O(inode_operations,create) O(inode_operations,link) O(inode_operations,unlink) O(inode_operations,symlink) O(inode_operations,mkdir) O(inode_operations,rmdir) O(inode_operations,mknod) O(inode_operations,setattr) O(inode_operations,tmpfile)
S(address_space_operations) O(address_space_operations,write_begin) O(address_space_operations,write_end) O(address_space_operations,writepages) O(address_space_operations,dirty_folio) }
