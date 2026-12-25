#include <linux/virtio_config.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs16_J(void);
void offs16_J(void) { S(virtio_config_ops) O(virtio_config_ops,set) O(virtio_config_ops,bus_name) O(virtio_config_ops,set_vq_affinity) O(virtio_config_ops,get_shm_region) O(virtio_config_ops,disable_vq_and_reset) O(virtio_config_ops,enable_vq_after_reset) }
