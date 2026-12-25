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
H=$(cd "$(dirname "$0")" && pwd)
N=$H/names_J
export LDJ_PCIDEV=8086:1237,8086:7000,8086:7010,8086:7113,1234:1111,8086:100e,1af4:1001 LDJ_PRUNE=1 LDJ_ICF=1 \
  LDJ_SED="$H/final10_J.sed" LDJ_DATAFIX=1 LDJ_NONET=1 LDJ_EXTRA=${LDJ_EXTRA-} LDJ_R= LDJ_LLD= \
  LDJ_SYSKEEP=$(cat $N/syskeep_J.txt) LDJ_ZEROTAB=net/socket.o:.rodata.socket_file_ops,fs/ext4/super.o:.rodata.ext4_export_ops,fs/kernfs/mount.o:.rodata.kernfs_export_ops,fs/nsfs.o:.rodata.nsfs_export_operations,fs/pidfs.o:.rodata.pidfs_export_operations \
  LDJ_FOPSNULL=$N/fops_J.txt LDJ_FOPSOFF=56,64,72,80,88,160,176,184,192,200,208,224,232,240,248,256 \
  LDJ_IOPSNULL=$N/iops_J.txt LDJ_IOPSOFF=96,120,128,160,168,176,184 \
  LDJ_OPSNULL="tops:$N/tops_J.txt:272:96,104,160,208,216,224,232,240,248;lops:$N/lops_J.txt:144:56,64,80;attr!:$N/attr_J.txt:32:16,24;qse!:$N/qse_J.txt:48:16,24,32,40;bin!:$N/bin_J.txt:72:32,40,48,56,64;sops:$N/sysfsops_J.txt:16:0,8;rtnlh:$N/rtnlh_J.txt:80:16,24,56,64;sbops:$N/sops2_J.txt:192:104;bdops:$N/bdops_J.txt:144:32,40,64,72;aops:$N/aops_J.txt:152:128,136,144;tops2:$N/tops_J.txt:272:112;lops2:$N/lops_J.txt:144:72;e4f:$N/e4f_J.txt:272:48,128;e4i:$N/e4i_J.txt:256:40,48,56,64,72,80,88,104,152;e4a:$N/e4a_J.txt:152:32,40;e4s:$N/e4s_J.txt:192:32,64" \
  LDJ_REDIR="net/core/filter.o|.text.bpf_convert_filter|bpf_get_raw_cpu_id,bpf_skb_get_nlattr,bpf_skb_get_nlattr_nest,bpf_skb_get_pay_offset,bpf_user_rnd_u32|__bpf_call_base*;net/core/net_namespace.o|.text.ops_undo_list.constprop.0|unregister_netdevice_many|__x64_sys_ni_syscall"
export LDJ_ZEROTAB="$LDJ_ZEROTAB${LDJ_ZEROTABX:+,$LDJ_ZEROTABX}" LDJ_REDIR="$LDJ_REDIR${LDJ_REDIRX:+;$LDJ_REDIRX}" LDJ_EXTRA="${LDJ_EXTRA-}" LDJ_OPSNULL="$LDJ_OPSNULL${LDJ_OPSX:+;$LDJ_OPSX}" LDJ_SED="${LDJ_SEDX:-$LDJ_SED}"
exec "$H/ld_J.sh" "$@"
