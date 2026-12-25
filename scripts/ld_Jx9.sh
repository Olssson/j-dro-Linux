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
H=$(cd "$(dirname "$0")" && pwd)
N=$H/names_J
export LDJ_PCIDEV=8086:1237,8086:7000,8086:7010,8086:7113,1234:1111,8086:100e,1af4:1001 LDJ_PRUNE=1 LDJ_ICF=1 \
  LDJ_SED="$H/final8_J.sed" LDJ_DATAFIX=1 LDJ_NONET=1 LDJ_EXTRA=${LDJ_EXTRA-} LDJ_R= LDJ_LLD= LDJ_REDIR= \
  LDJ_SYSKEEP=$(cat $N/syskeep_J.txt) LDJ_ZEROTAB=net/socket.o:.rodata.socket_file_ops \
  LDJ_FOPSNULL=$N/fops_J.txt LDJ_FOPSOFF=56,64,72,80,88,160,176,184,192,200,208,224,232,240,248,256 \
  LDJ_IOPSNULL=$N/iops_J.txt LDJ_IOPSOFF=96,120,128,160,168,176,184 \
  LDJ_OPSNULL="tops:$N/tops_J.txt:272:96,104,160,208,216,224,232,240,248;lops:$N/lops_J.txt:144:56,64,80;attr!:$N/attr_J.txt:32:16,24;qse!:$N/qse_J.txt:48:16,24,32,40;bin!:$N/bin_J.txt:72:32,40,48,56,64;sops:$N/sysfsops_J.txt:16:0,8"
export LDJ_REDIR="${LDJ_REDIRX-}" LDJ_SED="${LDJ_SEDX:-$LDJ_SED}" LDJ_OPSNULL="$LDJ_OPSNULL${LDJ_OPSX:+;$LDJ_OPSX}"
exec "$H/ld_J.sh" "$@"
