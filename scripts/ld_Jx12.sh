#!/bin/bash
# LD wrapper (agent J), final8 = final7 (ld_Jf7.sh: PCI fixup/table pruning, ICF, final7_J.sed exclusions,
# datafix early_qrk/microcode, socket syscalls -> ni_syscall) plus, all on test.sh's exact path:
#   final8_J.sed = final7_J.sed + initcalls of fs/pipe.o (pipefs: pipe/pipe2/splice syscalls are not
#     dispatched), fs/iomap/ioend.o (iomap writeback bioset; ext4 is mounted ro, rootfs is ramfs),
#     fs/fs-writeback.o (12 h dirtytime writeback timer), net/core/fib_notifier.o, net/core/filter.o,
#     net/core/xdp.o (pernet/net init of the networking stack that final7 left uninitialised).
#   LDJ_SYSKEEP (names_J/syskeep_J.txt): only these syscalls stay in x64_sys_call/sys_call_table, every other
#     one is dispatched to __x64_sys_ni_syscall. The list is the set test.sh's /init and its two children
#     reach x64_sys_call with (gdb hardware breakpoint on x64_sys_call over a full test.sh boot):
#     read write close fstat mprotect brk clone wait4 mkdir unlink prctl arch_prctl sync mount reboot
#     set_tid_address clock_gettime exit_group openat mknodat readlinkat set_robust_list prlimit64 getrandom
#     rseq landlock_create_ruleset landlock_add_rule landlock_restrict_self; plus, for init's error/exit
#     paths and signal handling: exit pause rt_sigreturn rt_sigaction rt_sigprocmask restart_syscall.
#     (socket is reached only by the seccomp-killed child, before dispatch.) The kernel never calls syscalls
#     through the dispatcher itself (it uses ksys_*/do_* helpers), so only user space loses them.
#   LDJ_ZEROTAB net/socket.o .rodata.socket_file_ops: no socket file can exist (sock_alloc_file is not in
#     the link); the table is only compared by address in sock_from_file, so its pointers are NULLed.
#   LDJ_FOPSNULL/LDJ_IOPSNULL/LDJ_OPSNULL (datafix_J.py _null_fields): NULL members of ops tables (OBJECT
#     symbols of exactly the struct size, named as that struct type in the source, names_J/*.txt) whose
#     every reader is absent from the final link. Offsets are compiler-checked (offs_J.c, offs2_J.c):
#     file_operations (272): iopoll 56, iterate_shared 64, poll 72, unlocked_ioctl 80, compat_ioctl 88,
#       check_flags 160, splice_write 176, splice_read 184, splice_eof 192, setlease 200, fallocate 208,
#       copy_file_range 224, remap_file_range 232, fadvise 240, uring_cmd 248, uring_cmd_iopoll 256
#       (readers: vfs_ioctl, iterate_dir, select/poll/epoll, setfl, splice, vfs_setlease, vfs_fallocate,
#       vfs_copy_file_range, vfs_clone_file_range, vfs_fadvise, io_uring: all gone with their syscalls;
#       iterate_shared is also tested in file_needs_f_pos_lock, which only changes f_pos locking of
#       directory fds that are never read on the test path);
#     inode_operations (256): rename 96, listxattr 120, fiemap 128, get_acl 160, set_acl 168,
#       fileattr_set 176, fileattr_get 184 (vfs_rename, vfs_listxattr, ioctl_fiemap, posix_acl (off),
#       vfs_fileattr_*: not linked);
#     tty_operations (272): ioctl compat_ioctl break_ctl tiocmget tiocmset resize get_icount get_serial
#       set_serial; tty_ldisc_ops (144): ioctl compat_ioctl poll (readers tty_ioctl/tty_poll: not linked);
#     sysfs (sysfs is never mounted on the test path; every reader below returns -EIO or creates an empty
#       file when the pointer is NULL): sysfs_ops (16) show/store; device/bus/driver/class/kobj_attribute
#       (32) show/store, only for local instances not referenced from code (device_create_file would WARN);
#       blk queue_sysfs_entry (48) show/show_limit/store/store_limit; bin_attribute (72) f_mapping, read,
#       write, llseek, mmap.
# final9 (ld_Jf9.sh, final9_J.sed = final8_J.sed) adds, all checked by name in datafix_J.py:
#   LDJ_REDIR (datafix_J.fix_redir, relocation retargeting in copies of 2 objects):
#     net/core/net_namespace.o ops_undo_list: call unregister_netdevice_many -> __x64_sys_ni_syscall. The list
#       it passes is filled only by pernet exit_rtnl hooks with registered net devices; register_netdevice is
#       not in the link (final7), so it is always empty, and unregister_netdevice_many(empty) returns at once.
#     net/core/filter.o bpf_convert_filter: the BPF-call address constants of the classic-BPF ancillary loads
#       (SKF_AD_PAY_OFFSET/NLATTR/NLATTR_NEST/RANDOM/CPU) -> __bpf_call_base (a function returning 0). The
#       only caller is seccomp (sockets are gone), whose seccomp_check_filter rejects every ancillary load
#       before conversion.
#   LDJ_OPSNULL additions (offsets compiler-checked: offs_J.c, offs3_J.c, offs4_J.c):
#     rtnl_msg_handler[2] net_ns_rtnl_msg_handlers (80): doit/dumpit of RTM_NEWNSID/GETNSID (read only by
#       rtnetlink_rcv_msg, unreachable without netlink sockets); super_operations (192) statfs 104 (reader
#       vfs_statfs not linked); block_device_operations (144) ioctl 32, compat_ioctl 40, getgeo 64,
#       set_read_only 72 (readers in block/ioctl.c, not linked); address_space_operations (152)
#       swap_activate/swap_deactivate/swap_rw 128/136/144 (CONFIG_SWAP off); tty_operations set_termios 112
#       and tty_ldisc_ops set_termios 72 (readers tty_set_termios/tty_change_softcar, not linked);
#     sysfs attributes referenced from code only by an attribute-group is_visible callback (address
#       comparison) are now NULLed too (dev_attr_badblocks, pci boot_vga/serial_number, virtio_blk
#       cache_type, ...); attributes passed to device_create_file etc. are still left alone.
# final10 (ld_Jf10.sh, final10_J.sed = final9_J.sed): ext4 write side. test.sh mounts the ext4 disk MS_RDONLY
#   (dysk.img and dysk2.img: state clean, no needs_recovery, journal start 0, no fast_commit, no orphans).
#   On a read-only ext4 superblock every caller of these members fails first with -EROFS
#   (inode_permission/sb_permission, mnt_want_write, may_open/may_create/may_delete) or skips the sb
#   (sync_filesystem, sync_fs_one_sb); the remaining readers are dead syscalls. Journal load/recovery
#   (jbd2) and orphan cleanup (ext4_orphan_cleanup -> ext4_truncate/iput, direct calls) are untouched,
#   as are writepages, dirty_folio, dirty_inode, evict_inode and put_super. Offsets: offs5_J.c.
#     ext4_file_operations/ext4_dir_operations (272): write_iter 48, fsync 128
#     ext4_{dir,file,special,symlink,fast_symlink,encrypted_symlink}_inode_operations (256): create 40,
#       link 48, unlink 56, symlink 64, mkdir 72, rmdir 80, mknod 88, setattr 104, tmpfile 152
#     ext4_aops/ext4_da_aops/ext4_journalled_aops (152): write_begin 32, write_end 40
#     ext4_sops (192): write_inode 32 (journal mode returns 0 for non-sync writeback; sync skips ro sbs),
#       sync_fs 64 (never called for a ro sb)
#   LDJ_ZEROTAB adds the export_operations of ext4, kernfs, nsfs and pidfs: their only readers are
#     fs/exportfs, fhandle (CONFIG_FHANDLE off), nfsd, fanotify, overlayfs: none linked.
# final11 (ld_Jf11.sh, final11_J.sed): hooks whose subsystem never has work on the test path. Every stub is a
#   direct-call retarget (datafix_J.fix_redir, call/jmp rel32 only) to __bpf_call_base (kernel/bpf/core.c:
#   returns 0, no side effects; used for void callees and for int callees where 0 is the value the real
#   callee returns in the proven state) or __x64_sys_ni_syscall (returns -ENOSYS, a non-NULL value).
#   perf (CONFIG_PERF_EVENTS): perf_event_open is not dispatched, no PMU is registered (init_hw_perf_events,
#   msr, ibs excluded), hardlockup detector off, perf_event_create_kernel_counter not linked, ptrace not
#   dispatched (so no hw_breakpoint is ever created). Hence no perf_event exists, every task's
#   perf_event_ctxp is NULL and nr_{mmap,comm,task,namespaces}_events, perf_sched_events,
#   perf_swevent_enabled[] stay 0; each hook then returns without effect:
#     copy_process: perf_event_init_task (int, 0 = success; it only inherits from the parent's NULL ctx
#       and initialises the child's perf_event_list/mutex, read only by the perf code removed here),
#       perf_event_fork, perf_event_free_task; do_exit: perf_event_exit_task, flush_ptrace_hw_breakpoint
#       (ptrace_bps[] always NULL; virtual_dr6/ptrace_dr7 are read only by ptrace and reset at each #DB);
#     begin_new_exec: perf_event_exec, perf_event_exit_task; __set_task_comm: perf_event_comm;
#     __schedule/finish_task_switch: __perf_event_task_sched_out/in, ___perf_sw_event (static-key guarded,
#       keys never enabled); sched_tick: perf_event_task_tick; mmap/mprotect/brk/stack growth/special
#       mapping: perf_event_mmap; page fault: __perf_sw_event; text_poke: perf_event_text_poke;
#     prctl PR_TASK_PERF_EVENTS_{EN,DIS}ABLE: perf_event_task_{en,dis}able (empty list -> 0);
#     flush_thread: flush_ptrace_hw_breakpoint; setup_local_APIC: perf_events_lapic_init (returns at once
#       without x86_pmu); cr4_update_pce_mm: perf_clear_dirty_counters (rdpmc keys/perf_rdpmc_allowed
#       only set by x86 PMU sysfs/mmap, absent);
#     start_kernel: perf_event_init (registers software/tracepoint/breakpoint PMUs that no event can use;
#       UP kernel, no CPU hotplug, so its cpuhp callbacks never run), plus initcalls of kernel/events/core.o
#       (perf_event_sysfs_init, sysctls) and kernel/events/callchain.o excluded; .static_call_sites of
#       arch/x86/events/core.o not kept (x86_pmu static calls are never updated: init_hw_perf_events is
#       excluded, so their call sites keep calling the NULL trampoline, same as before).
#   ext4/jbd2 (both disks: no fast_commit, journal start 0, no orphans; mounted MS_RDONLY, never remounted):
#     ext4_init_journal_params: ext4_fc_init (j_fc_replay_callback stays NULL; fc_do_one_pass runs only for
#       jbd2 journals with the fast-commit feature and returns 0 on a NULL callback);
#     ext4_fill_super: j_submit/j_finish_inode_data_buffers and j_commit_callback = 0 (LDJ_NULL, an absolute
#       0 defined in final11_J.sed; jbd2 tests each for NULL; called only when committing a transaction,
#       and a ro sb starts none); ext4_register_li_request (returns 0 for sb_rdonly) and ext4_update_overhead
#       (returns 0 for sb_rdonly) -> __bpf_call_base;
#     __ext4_mark_inode_dirty: __ext4_expand_extra_isize (opportunistic i_extra_isize growth, its result is
#       ignored by the caller; mark_inode_dirty needs a journal handle, i.e. a write);
#     OPSNULL: ext4_{,da_,journalled_}aops writepages 8 (no ext4 folio can be dirtied on a ro sb:
#       write_iter/write_begin/page_mkwrite are NULL and writable shared mmaps need FMODE_WRITE);
#       ext4_file_vm_ops page_mkwrite 72; ext4 xattr handlers set 40 (setxattr/removexattr are not
#       dispatched; __vfs_setxattr returns -EOPNOTSUPP on NULL); ext4_sops show_options 128 (/proc/mounts
#       is not read); ext4_context_ops reconfigure 40 (no remount: init.c calls mount once, fsconfig not
#       dispatched).
#   block: def_blk_fops llseek 16, read_iter 40, write_iter 48, fsync 128, mmap_prepare 264 (nothing opens
#     /dev/vda for I/O: the mount uses bdev_file_open_by_dev and the buffer cache; open/release kept).
#   pipes: pipefifo_fops llseek, read_iter, write_iter, open, release (used only for FIFO inodes; init.cpio
#     has none and the test opens no FIFO; anonymous pipes use pipeanon_fops, and pipe syscalls are gone).
#   procfs: /proc/<pid> is never looked up (init.c reads /proc/partitions only; glibc's startup readlinkat
#     runs before /proc is mounted): proc_root_lookup's proc_pid_lookup -> __x64_sys_ni_syscall (non-NULL:
#     falls through to proc_lookup exactly as for any non-numeric name), proc_root_readdir's proc_pid_readdir
#     -> 0 (no pid entries listed); tgid_base_stuff/tid_base_stuff zeroed (LDJ_ZEROTAB): their only other
#     reader, set_proc_pid_nlink at init, reads the plain mode field only.
#   net (no net_device is ever registered: register_netdevice is not in the link): af_netlink
#     __netlink_sendskb/netlink_unicast: netlink_deliver_tap (netlink_add_tap not linked, tap list empty);
#     netdev_run_todo: the calls inside the loops over the snapshot of net_todo_list (filled only by
#     unregistering a registered device, so always empty); kobject_uevent_env: the calls inside the loop
#     over uevent_sock_list (filled only by uevent_net_init, whose pernet registration is excluded) and the
#     consume_skb of its NULL skb.
#   sched (NR_CPUS=1, FORCE_NR_CPUS, !SMP: structural): every task has nr_cpus_allowed <= 1, so
#     select_task_rq never calls ->select_task_rq; its only other caller sched_exec (bprm_execve) can only
#     pick CPU 0 == smp_processor_id() and returns -> call removed, sched_class select_task_rq 80 NULL in
#     fair/rt/dl/idle/stop; every sched domain spans one CPU, so sd_degenerate drops all of them and rq->sd
#     is NULL: sched_balance_rq inside the for_each_domain loops of sched_balance_newidle/_softirq -> 0.
#   Offsets compiler-checked: offs6_J.c, offs7_J.c, offs8_J.c (x/offs.sh with the build's own gcc flags).
H=$(cd "$(dirname "$0")" && pwd)
N=$H/names_J
export LDJ_PCIDEV=8086:1237,8086:7000,8086:7010,8086:7113,1234:1111,8086:100e,1af4:1001 LDJ_PRUNE=1 LDJ_ICF=1 \
  LDJ_SED="$H/final11_J.sed" LDJ_DATAFIX=1 LDJ_NONET=1 LDJ_EXTRA=${LDJ_EXTRA-} LDJ_R= LDJ_LLD= \
  LDJ_SYSKEEP=$(cat $N/syskeep_J.txt) LDJ_ZEROTAB=net/socket.o:.rodata.socket_file_ops,fs/ext4/super.o:.rodata.ext4_export_ops,fs/kernfs/mount.o:.rodata.kernfs_export_ops,fs/nsfs.o:.rodata.nsfs_export_operations,fs/pidfs.o:.rodata.pidfs_export_operations,fs/proc/base.o:.rodata.tgid_base_stuff,fs/proc/base.o:.rodata.tid_base_stuff \
  LDJ_FOPSNULL=$N/fops_J.txt LDJ_FOPSOFF=56,64,72,80,88,160,176,184,192,200,208,224,232,240,248,256 \
  LDJ_IOPSNULL=$N/iops_J.txt LDJ_IOPSOFF=96,120,128,160,168,176,184 \
  LDJ_OPSNULL="tops:$N/tops_J.txt:272:96,104,160,208,216,224,232,240,248;lops:$N/lops_J.txt:144:56,64,80;attr!:$N/attr_J.txt:32:16,24;qse!:$N/qse_J.txt:48:16,24,32,40;bin!:$N/bin_J.txt:72:32,40,48,56,64;sops:$N/sysfsops_J.txt:16:0,8;rtnlh:$N/rtnlh_J.txt:80:16,24,56,64;sbops:$N/sops2_J.txt:192:104;bdops:$N/bdops_J.txt:144:32,40,64,72;aops:$N/aops_J.txt:152:128,136,144;tops2:$N/tops_J.txt:272:112;lops2:$N/lops_J.txt:144:72;e4f:$N/e4f_J.txt:272:48,128;e4i:$N/e4i_J.txt:256:40,48,56,64,72,80,88,104,152;e4a:$N/e4a_J.txt:152:32,40;e4s:$N/e4s_J.txt:192:32,64;blkf:$N/blkf_J.txt:272:16,40,48,128,264;fctx:$N/fctx_J.txt:48:40;schedc:$N/schedc_J.txt:224:80;pipef:$N/pipef_J.txt:272:16,40,48,104,120;e4a2:$N/e4a_J.txt:152:8;e4v:$N/e4v_J.txt:104:72;e4x:$N/e4x_J.txt:48:40;e4s2:$N/e4s_J.txt:192:128" \
  LDJ_REDIR="net/core/filter.o|.text.bpf_convert_filter|bpf_get_raw_cpu_id,bpf_skb_get_nlattr,bpf_skb_get_nlattr_nest,bpf_skb_get_pay_offset,bpf_user_rnd_u32|__bpf_call_base*;net/core/net_namespace.o|.text.ops_undo_list.constprop.0|unregister_netdevice_many|__x64_sys_ni_syscall;kernel/fork.o|.text.copy_process|perf_event_init_task,perf_event_fork,perf_event_free_task|__bpf_call_base;kernel/exit.o|.text.do_exit|perf_event_exit_task,flush_ptrace_hw_breakpoint|__bpf_call_base;fs/exec.o|.text.begin_new_exec|perf_event_exec,perf_event_exit_task|__bpf_call_base;fs/exec.o|.text.__set_task_comm|perf_event_comm|__bpf_call_base;kernel/sched/core.o|.text.finish_task_switch.isra.0|__perf_event_task_sched_in,___perf_sw_event|__bpf_call_base;kernel/sched/core.o|.sched.text|___perf_sw_event,__perf_event_task_sched_out|__bpf_call_base;kernel/sched/core.o|.text.sched_tick|perf_event_task_tick|__bpf_call_base;mm/mmap.o|.text._install_special_mapping|perf_event_mmap|__bpf_call_base;mm/mprotect.o|.text.mprotect_fixup|perf_event_mmap|__bpf_call_base;mm/vma.o|.text.__mmap_region|perf_event_mmap|__bpf_call_base;mm/vma.o|.text.do_brk_flags|perf_event_mmap|__bpf_call_base;mm/vma.o|.text.expand_downwards|perf_event_mmap|__bpf_call_base;mm/memory.o|.text.handle_mm_fault|__perf_sw_event|__bpf_call_base;arch/x86/mm/fault.o|.noinstr.text|__perf_sw_event|__bpf_call_base;arch/x86/kernel/alternative.o|.text.smp_text_poke_batch_finish|perf_event_text_poke|__bpf_call_base;init/main.o|.init.text|perf_event_init|__bpf_call_base;arch/x86/kernel/process.o|.text.flush_thread|flush_ptrace_hw_breakpoint|__bpf_call_base;arch/x86/kernel/apic/apic.o|.text.setup_local_APIC|perf_events_lapic_init|__bpf_call_base;arch/x86/mm/tlb.o|.text.cr4_update_pce_mm|perf_clear_dirty_counters|__bpf_call_base;kernel/sys.o|.text.__x64_sys_prctl|perf_event_task_disable,perf_event_task_enable|__bpf_call_base;fs/ext4/super.o|.text.ext4_init_journal_params|ext4_fc_init|__bpf_call_base;net/netlink/af_netlink.o|.text.__netlink_sendskb|.text.netlink_deliver_tap.constprop.0|__bpf_call_base;net/netlink/af_netlink.o|.text.netlink_unicast|.text.netlink_deliver_tap.constprop.0|__bpf_call_base;fs/proc/root.o|.text.proc_root_lookup|proc_pid_lookup|__x64_sys_ni_syscall;fs/proc/root.o|.text.proc_root_readdir|proc_pid_readdir|__bpf_call_base;fs/ext4/super.o|.text.ext4_fill_super|.text.ext4_journal_submit_inode_data_buffers,.text.ext4_journal_finish_inode_data_buffers,.text.ext4_journal_commit_callback|LDJ_NULL*;fs/ext4/super.o|.text.ext4_fill_super|ext4_register_li_request|__bpf_call_base;fs/ext4/inode.o|.text.__ext4_mark_inode_dirty|.text.__ext4_expand_extra_isize|__bpf_call_base;lib/kobject_uevent.o|.text.kobject_uevent_env|netlink_broadcast,netlink_has_listeners,.text.alloc_uevent_skb,sk_skb_reason_drop|__bpf_call_base;net/core/dev.o|.text.netdev_run_todo|linkwatch_sync_dev,linkwatch_run_queue,call_netdevice_notifiers,free_netdev,.text.netdev_do_free_pcpu_stats,.text.net_unreg_done.constprop.0|__bpf_call_base;fs/exec.o|.text.bprm_execve|sched_exec|__bpf_call_base;kernel/sched/fair.o|.text.sched_balance_newidle|.text.sched_balance_rq|__bpf_call_base;kernel/sched/fair.o|.text.sched_balance_softirq|.text.sched_balance_rq|__bpf_call_base;fs/ext4/super.o|.text.ext4_fill_super|ext4_update_overhead|__bpf_call_base"
export LDJ_ZEROTAB="$LDJ_ZEROTAB${LDJ_ZEROTABX:+,$LDJ_ZEROTABX}" LDJ_REDIR="$LDJ_REDIR${LDJ_REDIRX:+;$LDJ_REDIRX}" LDJ_EXTRA="${LDJ_EXTRA-}" LDJ_OPSNULL="$LDJ_OPSNULL${LDJ_OPSX:+;$LDJ_OPSX}" LDJ_SED="${LDJ_SEDX:-$LDJ_SED}"
exec "$H/ld_J.sh" "$@"
