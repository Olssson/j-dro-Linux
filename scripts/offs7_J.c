#include "/tmp/claude-0/s/581983649477/scratchpad/fresh/linux-6.18.67/kernel/sched/sched.h"
#define O(t,f) asm volatile(".ascii \"OFF " #t "." #f " %c0 \"" :: "i"(offsetof(struct t, f)));
#define S(t) asm volatile(".ascii \"SIZE " #t " %c0 \"" :: "i"(sizeof(struct t)));
void offs7_J(void);
void offs7_J(void) { S(sched_class) O(sched_class,select_task_rq) O(sched_class,migrate_task_rq) O(sched_class,balance) O(sched_class,task_woken) O(sched_class,set_cpus_allowed) O(sched_class,rq_online) O(sched_class,rq_offline) O(sched_class,find_lock_rq) }
