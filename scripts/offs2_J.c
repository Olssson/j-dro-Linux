#include <linux/sysfs.h>
#include <linux/device.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs2_J(void);
void offs2_J(void) {
S(bin_attribute) O(bin_attribute,f_mapping) O(bin_attribute,read) O(bin_attribute,write) O(bin_attribute,llseek) O(bin_attribute,mmap)
S(device_attribute) O(device_attribute,show) O(device_attribute,store) S(bus_attribute) O(bus_attribute,show) O(bus_attribute,store)
S(driver_attribute) O(driver_attribute,show) O(driver_attribute,store) S(class_attribute) O(class_attribute,show) O(class_attribute,store)
S(kobj_attribute) O(kobj_attribute,show) O(kobj_attribute,store)
}
/* queue_sysfs_entry is private to block/blk-sysfs.c: attr 0, show 16, show_limit 24, store 32, store_limit 40, size 48 */
