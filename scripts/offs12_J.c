#include <linux/fs.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs12_J(void);
void offs12_J(void) { S(address_space_operations) O(address_space_operations,readahead) O(address_space_operations,read_folio) }
