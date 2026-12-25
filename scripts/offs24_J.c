#include <linux/pci.h>
#include <asm/pci_x86.h>
#include <linux/proc_fs.h>
#include <linux/virtio.h>
#include <linux/tty_driver.h>
#include <linux/device.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs24_J(void);
void offs24_J(void) { S(pci_raw_ops) O(pci_raw_ops,read) O(pci_raw_ops,write) S(proc_ops) O(proc_ops,proc_lseek) S(virtio_driver) O(virtio_driver,reset_prepare) O(virtio_driver,reset_done) S(tty_operations) O(tty_operations,throttle) O(tty_operations,unthrottle) S(bus_attribute) O(bus_attribute,show) O(bus_attribute,store) S(driver_attribute) O(driver_attribute,show) O(driver_attribute,store) }
