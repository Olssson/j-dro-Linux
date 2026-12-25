#include <net/rtnetlink.h>
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs3_J(void);
void offs3_J(void) { S(rtnl_msg_handler) O(rtnl_msg_handler,doit) O(rtnl_msg_handler,dumpit) }
