#!/bin/bash
# LD wrapper (agent J), final15 = final14 (ld_Jf14.sh, documented below) plus round 15 (deterministic items from the
# earlier skipped set; offsets compiler-checked in offs25_J.c):
#   (a) signals: LDJ_SYSKEEP = names_J/syskeep15_J.txt = syskeep_J.txt minus rt_sigaction, rt_sigprocmask,
#     rt_sigreturn, restart_syscall. init.c installs no handler and changes no mask (no signal()/sigaction/
#     sigprocmask/raise/abort calls; its failure path blad() is printf+sync+reboot); the static glibc reaches
#     these syscalls only from abort/raise/system-type code that init.c never calls (TCG coverage of both disks:
#     the four x64_sys_call cases never ran). Without rt_sigaction no task can own a user handler (exec resets
#     handlers; kernel_init has none), so get_signal() only ever runs default actions (SIGSYS kill of the
#     seccomp child, SIGCHLD to init: unchanged) and never returns a handler: arch_do_signal_or_restart's
#     x64_setup_rt_frame -> -ENOSYS (would be force_sigsegv, i.e. fail safe). rt_sigreturn/restart_syscall are
#     only meaningful after a handler frame. pause/exit stay.
#   (b) RT class: no task can ever be in rt_sched_class in this build: sched_setscheduler/sched_setparam/
#     sched_setattr are not dispatched; the only in-kernel RT setters linked are sched_set_fifo (irq_thread, created
#     only for threaded irqs: the 4 request_threaded_irq callers in the image all pass thread_fn=NULL, and forced
#     threading needs the "threadirqs" parameter) and sched_set_fifo_low (ktimerd, also forced threading only);
#     kthread resets use SCHED_NORMAL; sched_set_stop_task and rt_mutex_setprio (PI) are not linked; sched_fork
#     inherits the parent's (fair) class. So the per-task rt_sched_class members, which core code calls only
#     through p->sched_class / rq->donor->sched_class of an RT task (enqueue 0, dequeue 8, yield 16,
#     wakeup_preempt 32, put_prev 64, set_next 72, select_task_rq 80, task_woken 96, find_lock_rq 128,
#     task_tick 136, switched_from 168, switched_to 184, prio_changed 200, get_rr_interval 208, update_curr 216),
#     are NULL. Members called by class iteration (balance, pick_task, rq_online/offline, task_fork/dead) stay.
#     DL is untouched (the fair server is a DL entity).
#   Not done: OOM/reclaim/shrinkers, blk-mq timeout (armed by every request), DL, recovery, ext4 disk-content code.
#
# LD wrapper (agent J), final14 = final13 (ld_Jf13.sh, documented below) plus round 14. Same method: TCG in_asm
# coverage of full test.sh boots (dysk.img + dysk2.img) of final13, never-run live code grouped by the entry that
# keeps it alive (x/groups.py: hit-code call site that never ran, or data object field), biggest groups cut where a
# structural argument holds. Stubs as before (__bpf_call_base 0/void, also as a no-op work/timer function when used
# with '*'; __x64_sys_ni_syscall -ENOSYS; LDJ_NULL 0). Offsets compiler-checked: offs21_J.c .. offs24_J.c.
#   (a) bpf_convert_filter: convert_bpf_ld_abs / bpf_user_rnd_init_once -> 0: the only classic-BPF user is seccomp,
#     whose seccomp_check_filter rewrites every BPF_LD|W|ABS to BPF_LDX|W|ABS and rejects other LD ABS/IND forms
#     before conversion (no sockets). __bpf_prog_map_compatible -> 0 (classic progs have no maps).
#   (b) tty: __process_echoes -> 0 (echo buffer is filled only by input; n_tty receive is NULL since final13);
#     serial8250_rx_chars -> 0 (-serial file: never raises DR/BI); flush_to_ldisc work, 8250 poll/backup timer
#     functions -> no-op (queued/armed only on input, irq==0 or UART_BUG_THRE; the legacy port has irq 4 and QEMU's
#     16550A has no THRE bug); 8250 autoconfig irq probing / fifo sizing / divisor-id -> 0 (legacy ports are
#     UPF_BOOT_AUTOCONF|UPF_SKIP_TEST without UPF_AUTO_IRQ; QEMU's UART is a fixed 16550A); n_tty_write
#     tty_check_change -> 0 (TOSTOP is never set: no termios ioctl dispatched); uart_ops wait_until_sent, hangup,
#     throttle, unthrottle NULL and n_tty_ops flush_buffer NULL (callers NULL-check; reached only from close,
#     hangup, tcflush/tcsetattr or input; the console file is held open by init until reboot and init has no
#     controlling tty); serial8250_isa_driver remove NULL.
#   (c) fork/exit/ptrace: copy_process pidfd_prepare -> -ENOSYS, __ptrace_link -> void (fork() passes neither
#     CLONE_PIDFD nor CLONE_PTRACE; ptrace not dispatched); do_exit exit_ptrace, release_task/wait_consider_task
#     __ptrace_unlink -> void; syscall_user_dispatch -> 0 (prctl SUD cut in final13); x86_64_regsets
#     get/set/active NULL (users are ptrace and coredump: not dispatched / CONFIG_COREDUMP=n).
#   (d) files: alloc_fd expand_files and dup_fd alloc_fdtable -> -ENOSYS (init and its children never hold more
#     than NR_OPEN_DEFAULT=64 fds, so the table never grows); vfs_tmpfile -> -ENOSYS (O_TMPFILE not used);
#     __generic_file_write_iter direct write -> -ENOSYS and ext4_should_use_dio -> false (O_DIRECT is never used;
#     the false branch is ext4's own buffered fallback, same data); filemap_end_dropbehind -> void
#     (RWF_DONTCACHE needs preadv2/pwritev2, not dispatched); do_readlinkat vfs_readlink -> -ENOSYS (rootfs has no
#     symlinks: the cpio has none, symlink(2) not dispatched, initramfs init_symlink/init_link -> -ENOSYS; glibc's
#     startup readlink runs before /proc exists); bdev_statx -> void (newfstat asks STATX_BASIC_STATS only).
#   (e) writeback: wb_workfn -> no-op work (queued only for dirty IO on a real bdi or sync work on a writable sb:
#     the only real bdi is vda's, ext4 is mounted ro and the bdev is never written); def_blk_aops writepages NULL
#     (do_writepages handles NULL; bdev pages are never dirtied); ext4_sops dirty_inode NULL (on a ro sb it would
#     only WARN in ext4_journal_check_start and return), put_super / shutdown NULL (no umount; fs_bdev_mark_dead
#     NULL with fs_holder_ops.mark_dead); ext4_end_io_rsv_work -> no-op work (queued only from unwritten-extent
#     write completion); ext4_getblk create access, ext4_map_blocks fc_track_range (create path), ext4 mount
#     param fs_lookup_param (init passes no data) cut.
#   (f) PCI: pci_create/remove_resource_files -> -ENOSYS/void (pci_sysfs_init's initcall is excluded since final5,
#     so sysfs_initialized stays 0); ACS (pci_acs_enable is only set by IOMMU drivers: none), root-bus bridge
#     window reads, L1SS save (PCIe only) cut; pci_direct_conf2 read/write NULL (QEMU i440FX answers type 1);
#     pci_phys_vm_ops access NULL; virtio_pci_driver remove, virtio_blk remove/reset_prepare/reset_done NULL
#     (no unbind: sysfs unmountable, no hotplug; reset only via the zeroed err_handler).
#   (g) misc: blake2s_compress ssse3/avx512 -> blake2s_compress_generic (same signature and result; qemu64 has
#     neither feature anyway); /proc/diskstats seq ops -> partitions_op (never read; no NULL ops left behind);
#     pidfs show_fdinfo, trusted xattr get/set NULL; mntns install NULL (setns not dispatched); ramfs symlink/
#     tmpfile NULL (their only callers vfs_symlink/vfs_tmpfile are cut); simple/ext4 dir llseek and proc
#     seq/single proc_lseek NULL (lseek not dispatched); devlink class interface add/remove NULL (no device
#     link can be created: device_link_add is not linked); disk_type release NULL (disk never released);
#     disk_events work -> no-op (virtio_blk has no check_events); ntp sync_hw_clock -> no-op (adjtimex not
#     dispatched); register_console bootcon unregister -> 0 (no CON_BOOT console: no earlycon/earlyprintk);
#     software_node_ops zeroed (no software node is ever created); bus_attr_* / driver_attr_* show/store NULL
#     (sysfs cannot be mounted; bus/driver_create_file do not check them, unlike device_create_file).
#   Skipped (robustness/timing/disk content): signals, reclaim/OOM/shrinkers, journal recovery and mount error
#     paths, blk-mq scheduler/timeouts, RT/DL, htree/inline/extent-depth, TSC calibration, tty_release,
#     LSM hook entries (static-call slots), vsprintf %p handlers, bdev free_inode, grab_super.
#
# LD wrapper (agent J), final13 = final12 (ld_Jf12.sh, documented below) plus round 13. Method: instruction-level
# coverage of two full test.sh boots (QEMU TCG -d in_asm: every translated block's bytes; dysk.img and dysk2.img;
# x/cov.sh, x/tbr.py, x/covmap.py, x/calls.py in the scratchpad) lists never-executed functions and never-executed
# call sites in executed functions; each cut below is a never-executed site with a structural argument.
# Stubs: __bpf_call_base = returns 0 / void; __x64_sys_ni_syscall = -ENOSYS (non-NULL ERR_PTR); LDJ_NULL* = 0.
#   final13_J.sed = final12_J.sed + initcall6 of mm/vmalloc.o (/proc/vmallocinfo), kernel/resource.o
#     (/proc/ioports, /proc/iomem), fs/filesystems.o (/proc/filesystems); initcall4 of drivers/char/misc.o
#     (misc class/chrdev + /proc/misc; misc_register is not in the link, so no misc device can exist).
#   (a) option dispatch inside kept syscalls (init.c uses prctl PR_SET_NO_NEW_PRIVS/PR_SET_SECCOMP only, glibc
#     arch_prctl ARCH_SET_FS, fork() without CLONE_NEW*, mount() with flags 0 / MS_RDONLY only): prctl's
#     prctl_set_mm, arch_prctl_spec_ctrl_get/set, get/set_tsc_mode, set_syscall_user_dispatch,
#     prctl_get_seccomp -> -ENOSYS, walk_process_tree (CHILD_SUBREAPER) -> void; arch_prctl fpu_xstate_prctl
#     -> -ENOSYS; copy_namespaces/exec_task_namespaces create_new_namespaces -> -ENOSYS (exec's is dead:
#     !TIME_NS keeps time_ns_for_children == time_ns); path_mount: remount (fs_context_for_reconfigure,
#     reconfigure_super), bind (__do_loopback), move (do_move_mount), propagation change (invent_group_ids
#     -> -ENOSYS, change_mnt_propagation -> void).
#   (b) ext4 allocation: ext4_map_blocks' create-path calls of ext4_ext_map_blocks/ext4_ind_map_blocks
#     -> -ENOSYS (CREATE only comes from write paths: write/fallocate/mkdir/... need mnt_want_write or
#     FMODE_WRITE, refused on the MS_RDONLY mount). The remaining callers (ext4_map_query_blocks) mask flags
#     with EXT4_EX_QUERY_FILTER, so CREATE, CONVERT_UNWRITTEN, PRE_IO, CONVERT, UNWRIT_EXT never reach
#     ext4_ext_map_blocks/ext4_ind_map_blocks: their allocation, insert, split, convert, zeroout, merge,
#     free, journal-access and mark-dirty calls are cut (ERR/-ENOSYS for int/pointer results, 0/void else).
#     ext4_release_file / ext4_clear_inode discard_preallocations -> void (FMODE_WRITE only / no PA can
#     exist without ext4_mb_new_blocks); ext4_es_insert_extent's ext4_da_update_reserve_space -> void
#     (delayed extents come only from delalloc writes); ext4_mb_init's ext4_discard_work -> LDJ_NULL (only
#     queued from the jbd2 commit callback, NULL since final11).
#   (c) n_tty_ops read 40, receive_buf 96, receive_buf2 120, lookahead_buf 128 NULL (offs11_J.c): the serial
#     backend is -serial file: (output only, no input ever arrives), init.c never reads the console;
#     tty_read/tty_ldisc_receive_buf/tty_port_default_lookahead_buf all NULL-check.
#   (d) PCI: pci_vc_do_save_buffer -> 0 (VC is a PCIe extended capability; every device of the fixed qemu pc
#     machine is conventional PCI, cfg_size 256); PCI-to-PCI/CardBus bridge paths (pci_scan_bridge_extend,
#     pci_read_bridge_windows, pbus_size_mem, pci_setup_cardbus, pci_bridge_distribute_available_resources)
#     -> 0/void (no bridge header type on the fixed device list, LDJ_PCIDEV); pci_dev_str_match -> -ENOSYS
#     (only for pci=resource_alignment=/config_acs=, not on the cmdline); pci_proc as final12.
#   (e) serial8250_probe's serial8250_register_8250_port -> -ENOSYS (the only "serial8250" platform device is
#     the legacy one without platform data); seccomp_do_user_notification -> -ENOSYS (a listener needs
#     seccomp(2) NEW_LISTENER, not dispatched; with notif NULL it returns -1 after setting -ENOSYS, which is
#     already regs->ax); attach_recursive_mnt propagate_mnt/invent_group_ids -> 0 (no mount can become
#     shared: change_mnt_propagation is cut above, mount_setattr not dispatched).
#   (f) sysfs: sysfs_init's register_filesystem -> 0 and sysfs_fs_type -> LDJ_NULL ("sysfs" cannot be
#     mounted; init.c mounts proc and ext4 only); then every kernfs file op is dead, so the sysfs
#     kernfs_ops (sysfs_{file,prealloc,bin}_kfops_*) open/seq_show/read/write/mmap/llseek NULL (offs15_J.c).
#   (g) /proc entries never read: vmstat (buddyinfo, pagetypeinfo, vmstat, zoneinfo), vmallocinfo,
#     ioports/iomem, tty/ldiscs, tty/drivers: proc_create_* -> NULL and their ops -> LDJ_NULL; /proc/irq:
#     init_irq_proc -> void (root_irq_dir NULL; register_irq_proc tests it).
#   (h) prepare_namespace -> void and do_mounts.o .init.text's calls of its family (early_lookup_bdev,
#     init_mount/chdir/chroot/mknod/unlink, initrd_load, ...) -> -ENOSYS/0: init.cpio always has /init, so
#     kernel_init_freeable never calls prepare_namespace; fs/init.o path_umount -> -ENOSYS (init_umount has
#     no caller).
#   (i) ext4_force_shutdown bdev_freeze/bdev_thaw -> -ENOSYS (GOING_FLAGS_DEFAULT only from the ioctl, not
#     dispatched) and fs_holder_ops freeze/thaw NULL (bdev_freeze/thaw then not linked); def_blk_aops
#     readahead NULL (read_pages falls back to read_folio: always equivalent), write_begin/write_end NULL
#     (only generic_perform_write from blkdev_write_iter, NULL since final10) (offs12/13_J.c).
#   (j) mem chrdev: devlist zeroed (LDJ_ZEROTAB): memory_open returns -ENXIO for a NULL fops and the
#     class loop skips NULL names; no /dev/mem|null|zero|... node exists in the test.
#   (k) legacy fs_context: every file_system_type in the link has init_fs_context (checked in the image),
#     so alloc_fs_context's legacy_init_fs_context -> LDJ_NULL, finish_clean_context's -> -ENOSYS.
#   (l) fw_devlink: no fwnode can exist (no ACPI/OF, no software-node creator linked; device_set_node only
#     copies the parent's NULL fwnode) -> device_add / device_links_driver_bound fw_devlink calls -> void.
#   (m) ext4 xattr handlers .get NULL (offs8_J.c, get 32): getxattr is not dispatched, nothing is exec'd from
#     ext4 and no write/setattr can run on the ro mount; __vfs_getxattr returns -EOPNOTSUPP on NULL.
#   (n) virtio: virtio_pci_config_ops/_nodev_ops bus_name, set_vq_affinity, get_shm_region,
#     disable/enable_vq_after_reset NULL (every reader NULL-checks; their users are not built; offs16_J.c);
#     admin-vq (VIRTIO_F_ADMIN_VQ) and packed-ring (VIRTIO_F_RING_PACKED) paths -> 0/void (qemu 8.2 virtio-blk
#     offers neither); virtio_mq_ops.poll NULL (poll_queues=0: no POLL map, QUEUE_FLAG_POLL never set;
#     offs17_J.c); virtio_pci_err_handler zeroed (pci_dev_save_and_disable/restore and AER not linked).
#   (o) CONFIG_PM off: syscore_suspend/resume and the platform legacy suspend/resume path are not linked, so
#     i8259/ioapic/timekeeping/umwait syscore_ops suspend 0/resume 8 and serial8250_isa_driver suspend 24/
#     resume 32 NULL (offs18_J.c); clocksource_hpet resume 136 NULL (clocksource_resume not linked; hpet is
#     not SUSPEND_NONSTOP so the "Nonstop" warning cannot fire; offs19_J.c); ext4_sops freeze_fs 80 /
#     unfreeze_fs 96 NULL (freeze_super/thaw_super not linked: FIFREEZE ioctl not dispatched, bdev_freeze
#     cut in (i); offs20_J.c).
#   Considered and dropped: vsprintf %p-extension handlers -> 0 (the PRINTK=y check image has other format
#     strings, and a 0 return there is a NULL buffer: not robust); ext4 sync_fs NULL (no gain).
#   Offsets compiler-checked: offs11_J.c .. offs20_J.c (x/offs.sh with the build's own gcc flags).
#
# LD wrapper (agent J), final12 = final11 (ld_Jf11.sh, documented below) plus, all on test.sh's exact path
# (cmdline "console=ttyS0 panic=-1", test init.c: proc mounted, /proc/partitions read, /dev/vda mounted
# ext4 MS_RDONLY once, landlock+seccomp children, then sync(); reboot(RB_POWER_OFF) -- no umount, no
# remount, no file is ever unlinked or written on ext4; both disks are clean: no orphans, no fast_commit,
# no mmp, journal clean (start 0)):
#   final12_J.sed = final11_J.sed + initcall6 of drivers/pci/proc.o (/proc/bus/pci is never read).
#   LDJ_REDIR += R12 (stubs: __bpf_call_base = returns 0 / void; __x64_sys_ni_syscall = -ENOSYS, a
#   non-NULL ERR_PTR; LDJ_NULL* = absolute 0 for address constants):
#   jbd2: kjournald2 / jbd2_journal_destroy jbd2_journal_commit_transaction -> 0. No transaction can ever
#     exist: ext4_journal_check_start returns -EROFS on a ro sb, so no handle is started; the only other
#     jbd2_journal_start (update_super_work) is redirected to -ENOSYS (ERR_PTR -> its write_directly path,
#     which itself requires !sb_rdonly); j_commit_request == j_commit_sequence after journal_reset, and
#     destroy commits only a running transaction. __ext4_journal_start_sb's jbd2__journal_start and
#     __ext4_journal_start_reserved's jbd2_journal_start_reserved -> -ENOSYS (only after check_start, !ro).
#     jbd2_stats_proc_init: proc_mkdir/proc_create_data -> NULL, jbd2_info_proc_ops -> LDJ_NULL
#     (j_proc_entry stays NULL; the exit path tests it; /proc/fs/jbd2/* is never read).
#   ext4_evict_inode: ext4_truncate, ext4_xattr_delete_inode, ext4_free_inode, __ext4_mark_inode_dirty,
#     ext4_xattr_inode_array_free -> 0 (they follow a successful ext4_journal_start, impossible on ro).
#   ext4_register_sysfs: proc_mkdir/proc_create_single_data/proc_create_seq_private -> NULL and their
#     show/seq-op address constants -> LDJ_NULL (s_proc stays NULL; unregister tests it).
#   ext4_fill_super: ext4_orphan_cleanup (no orphans on either disk), ext4_multi_mount_protect (guarded by
#     !sb_rdonly), ext4_calculate_overhead (pure computation of s_overhead, read only by statfs/resize/ioctl,
#     none reachable) -> 0.
#   ext4_file_read_iter: iomap_dio_rw -> -ENOSYS (O_DIRECT is never used).
#   mm/memory.o fault_dirty_shared_page: balance_dirty_pages_ratelimited -> void (no VM_SHARED file map:
#     mmap is not dispatched). show_mem calls (initramfs, dump_header, warn_alloc) -> void (print-only;
#     PRINTK off). kernel/panic.o vpanic: sys_info -> void (panic_print = 0 with the fixed cmdline).
#   arch/x86/kernel/cpu/common.o .init.text: parse_set_clear_cpuid -> 0 (only for clearcpuid=/setcpuid=).
#   drivers/pci/bus.o pci_bus_add_device: pci_proc_attach_device -> 0 (return value ignored; with
#     pci_proc_init excluded it returns -EACCES anyway).
#   LSM: 37 security_* hooks that neither commoncap nor landlock implement (pure call_int_hook default 0
#     / void bodies, no blob allocation): all 59 call sites -> 0 (list generated from LSM_HOOK_INIT in
#     security/landlock and security/commoncap.c; blob alloc/free, fs_context_parse_param (-ENOPARAM),
#     inode_init_security and sb_set_mnt_opts kept).
#   LDJ_OPSNULL += uart_ops proc_show 264 (proc_tty_register_driver skips NULL proc_show; offs9_J.c).
#   Offsets compiler-checked: offs9_J.c (tty_operations 272/proc_show 264), offs10_J.c.
#   datafix_J.py: fix_redir accepts section symbols with addend 0 in target* mode and chains several
#     entries for the same relocation section.
#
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
  LDJ_SED="$H/final13_J.sed" LDJ_DATAFIX=1 LDJ_NONET=1 LDJ_EXTRA= LDJ_R= LDJ_LLD= \
  LDJ_SYSKEEP=$(cat $N/syskeep15_J.txt) LDJ_ZEROTAB=net/socket.o:.rodata.socket_file_ops,fs/ext4/super.o:.rodata.ext4_export_ops,fs/kernfs/mount.o:.rodata.kernfs_export_ops,fs/nsfs.o:.rodata.nsfs_export_operations,fs/pidfs.o:.rodata.pidfs_export_operations,fs/proc/base.o:.rodata.tgid_base_stuff,fs/proc/base.o:.rodata.tid_base_stuff \
  LDJ_FOPSNULL=$N/fops_J.txt LDJ_FOPSOFF=56,64,72,80,88,160,176,184,192,200,208,224,232,240,248,256 \
  LDJ_IOPSNULL=$N/iops_J.txt LDJ_IOPSOFF=96,120,128,160,168,176,184 \
  LDJ_OPSNULL="tops:$N/tops_J.txt:272:96,104,160,208,216,224,232,240,248;lops:$N/lops_J.txt:144:56,64,80;attr!:$N/attr_J.txt:32:16,24;qse!:$N/qse_J.txt:48:16,24,32,40;bin!:$N/bin_J.txt:72:32,40,48,56,64;sops:$N/sysfsops_J.txt:16:0,8;rtnlh:$N/rtnlh_J.txt:80:16,24,56,64;sbops:$N/sops2_J.txt:192:104;bdops:$N/bdops_J.txt:144:32,40,64,72;aops:$N/aops_J.txt:152:128,136,144;tops2:$N/tops_J.txt:272:112;lops2:$N/lops_J.txt:144:72;e4f:$N/e4f_J.txt:272:48,128;e4i:$N/e4i_J.txt:256:40,48,56,64,72,80,88,104,152;e4a:$N/e4a_J.txt:152:32,40;e4s:$N/e4s_J.txt:192:32,64;blkf:$N/blkf_J.txt:272:16,40,48,128,264;fctx:$N/fctx_J.txt:48:40;schedc:$N/schedc_J.txt:224:80;pipef:$N/pipef_J.txt:272:16,40,48,104,120;e4a2:$N/e4a_J.txt:152:8;e4v:$N/e4v_J.txt:104:72;e4x:$N/e4x_J.txt:48:40;e4s2:$N/e4s_J.txt:192:128" \
  LDJ_REDIR="net/core/filter.o|.text.bpf_convert_filter|bpf_get_raw_cpu_id,bpf_skb_get_nlattr,bpf_skb_get_nlattr_nest,bpf_skb_get_pay_offset,bpf_user_rnd_u32|__bpf_call_base*;net/core/net_namespace.o|.text.ops_undo_list.constprop.0|unregister_netdevice_many|__x64_sys_ni_syscall;kernel/fork.o|.text.copy_process|perf_event_init_task,perf_event_fork,perf_event_free_task|__bpf_call_base;kernel/exit.o|.text.do_exit|perf_event_exit_task,flush_ptrace_hw_breakpoint|__bpf_call_base;fs/exec.o|.text.begin_new_exec|perf_event_exec,perf_event_exit_task|__bpf_call_base;fs/exec.o|.text.__set_task_comm|perf_event_comm|__bpf_call_base;kernel/sched/core.o|.text.finish_task_switch.isra.0|__perf_event_task_sched_in,___perf_sw_event|__bpf_call_base;kernel/sched/core.o|.sched.text|___perf_sw_event,__perf_event_task_sched_out|__bpf_call_base;kernel/sched/core.o|.text.sched_tick|perf_event_task_tick|__bpf_call_base;mm/mmap.o|.text._install_special_mapping|perf_event_mmap|__bpf_call_base;mm/mprotect.o|.text.mprotect_fixup|perf_event_mmap|__bpf_call_base;mm/vma.o|.text.__mmap_region|perf_event_mmap|__bpf_call_base;mm/vma.o|.text.do_brk_flags|perf_event_mmap|__bpf_call_base;mm/vma.o|.text.expand_downwards|perf_event_mmap|__bpf_call_base;mm/memory.o|.text.handle_mm_fault|__perf_sw_event|__bpf_call_base;arch/x86/mm/fault.o|.noinstr.text|__perf_sw_event|__bpf_call_base;arch/x86/kernel/alternative.o|.text.smp_text_poke_batch_finish|perf_event_text_poke|__bpf_call_base;init/main.o|.init.text|perf_event_init|__bpf_call_base;arch/x86/kernel/process.o|.text.flush_thread|flush_ptrace_hw_breakpoint|__bpf_call_base;arch/x86/kernel/apic/apic.o|.text.setup_local_APIC|perf_events_lapic_init|__bpf_call_base;arch/x86/mm/tlb.o|.text.cr4_update_pce_mm|perf_clear_dirty_counters|__bpf_call_base;kernel/sys.o|.text.__x64_sys_prctl|perf_event_task_disable,perf_event_task_enable|__bpf_call_base;fs/ext4/super.o|.text.ext4_init_journal_params|ext4_fc_init|__bpf_call_base;net/netlink/af_netlink.o|.text.__netlink_sendskb|.text.netlink_deliver_tap.constprop.0|__bpf_call_base;net/netlink/af_netlink.o|.text.netlink_unicast|.text.netlink_deliver_tap.constprop.0|__bpf_call_base;fs/proc/root.o|.text.proc_root_lookup|proc_pid_lookup|__x64_sys_ni_syscall;fs/proc/root.o|.text.proc_root_readdir|proc_pid_readdir|__bpf_call_base;fs/ext4/super.o|.text.ext4_fill_super|.text.ext4_journal_submit_inode_data_buffers,.text.ext4_journal_finish_inode_data_buffers,.text.ext4_journal_commit_callback|LDJ_NULL*;fs/ext4/super.o|.text.ext4_fill_super|ext4_register_li_request|__bpf_call_base;fs/ext4/inode.o|.text.__ext4_mark_inode_dirty|.text.__ext4_expand_extra_isize|__bpf_call_base;lib/kobject_uevent.o|.text.kobject_uevent_env|netlink_broadcast,netlink_has_listeners,.text.alloc_uevent_skb,sk_skb_reason_drop|__bpf_call_base;net/core/dev.o|.text.netdev_run_todo|linkwatch_sync_dev,linkwatch_run_queue,call_netdevice_notifiers,free_netdev,.text.netdev_do_free_pcpu_stats,.text.net_unreg_done.constprop.0|__bpf_call_base;fs/exec.o|.text.bprm_execve|sched_exec|__bpf_call_base;kernel/sched/fair.o|.text.sched_balance_newidle|.text.sched_balance_rq|__bpf_call_base;kernel/sched/fair.o|.text.sched_balance_softirq|.text.sched_balance_rq|__bpf_call_base;fs/ext4/super.o|.text.ext4_fill_super|ext4_update_overhead|__bpf_call_base"
R12='fs/jbd2/journal.o|.text.kjournald2|jbd2_journal_commit_transaction|__bpf_call_base;fs/jbd2/journal.o|.text.jbd2_journal_destroy|jbd2_journal_commit_transaction|__bpf_call_base;fs/ext4/inode.o|.text.ext4_evict_inode|ext4_truncate,ext4_xattr_delete_inode,ext4_free_inode,__ext4_mark_inode_dirty,ext4_xattr_inode_array_free|__bpf_call_base;fs/ext4/sysfs.o|.text.ext4_register_sysfs|proc_mkdir,proc_create_single_data,proc_create_seq_private|__bpf_call_base;fs/ext4/sysfs.o|.text.ext4_register_sysfs|ext4_seq_options_show,ext4_seq_es_shrinker_info_show,ext4_fc_info_show,ext4_mb_seq_groups_ops,ext4_seq_mb_stats_show,ext4_mb_seq_structs_summary_ops|LDJ_NULL*;drivers/pci/pci-sysfs.o|.text.pci_mmap_resource.isra.0|security_locked_down|__bpf_call_base;drivers/pci/pci-sysfs.o|.text.pci_write_config|security_locked_down|__bpf_call_base;drivers/pci/pci-sysfs.o|.text.pci_write_resource_io|security_locked_down|__bpf_call_base;drivers/pci/proc.o|.text.proc_bus_pci_ioctl|security_locked_down|__bpf_call_base;drivers/pci/proc.o|.text.proc_bus_pci_mmap|security_locked_down|__bpf_call_base;drivers/pci/proc.o|.text.proc_bus_pci_write|security_locked_down|__bpf_call_base;drivers/tty/serial/serial_core.o|.text.uart_set_info_user|security_locked_down|__bpf_call_base;fs/anon_inodes.o|.text.anon_inode_make_secure_inode|security_inode_init_security_anon|__bpf_call_base;fs/attr.o|.text.notify_change|security_inode_post_setattr,security_inode_setattr|__bpf_call_base;fs/dcache.o|.text.__d_obtain_alias|security_d_instantiate|__bpf_call_base;fs/dcache.o|.text.d_add|security_d_instantiate|__bpf_call_base;fs/dcache.o|.text.d_instantiate|security_d_instantiate|__bpf_call_base;fs/dcache.o|.text.d_instantiate_new|security_d_instantiate|__bpf_call_base;fs/dcache.o|.text.d_splice_alias_ops|security_d_instantiate|__bpf_call_base;fs/exec.o|.text.begin_new_exec|security_bprm_committed_creds,security_bprm_committing_creds|__bpf_call_base;fs/exec.o|.text.bprm_execve|security_bprm_check|__bpf_call_base;fs/file.o|.text.receive_fd|security_file_receive|__bpf_call_base;fs/file.o|.text.receive_fd_replace|security_file_receive|__bpf_call_base;fs/file_table.o|.text.__fput|security_file_release|__bpf_call_base;fs/fs_context.o|.text.legacy_parse_monolithic|security_sb_eat_lsm_opts|__bpf_call_base;fs/fs_context.o|.text.put_fs_context|security_free_mnt_opts|__bpf_call_base;fs/fs_context.o|.text.vfs_clean_context|security_free_mnt_opts|__bpf_call_base;fs/fs_context.o|.text.vfs_parse_monolithic_sep|security_sb_eat_lsm_opts|__bpf_call_base;fs/fsopen.o|.text.vfs_cmd_create|security_sb_kern_mount|__bpf_call_base;fs/init.o|.init.text|security_path_chroot|__bpf_call_base;fs/kernfs/dir.o|.text.__kernfs_new_node|security_kernfs_init_security|__bpf_call_base;fs/namei.o|.text.do_mknodat|security_path_post_mknod|__bpf_call_base;fs/namei.o|.text.inode_permission|security_inode_permission|__bpf_call_base;fs/namei.o|.text.path_openat|security_file_post_open,security_inode_create|__bpf_call_base;fs/namei.o|.text.step_into|security_inode_follow_link|__bpf_call_base;fs/namei.o|.text.vfs_create|security_inode_create|__bpf_call_base;fs/namei.o|.text.vfs_get_link|security_inode_readlink|__bpf_call_base;fs/namei.o|.text.vfs_link|security_inode_link|__bpf_call_base;fs/namei.o|.text.vfs_mkdir|security_inode_mkdir|__bpf_call_base;fs/namei.o|.text.vfs_mknod|security_inode_mknod|__bpf_call_base;fs/namei.o|.text.vfs_mkobj|security_inode_create|__bpf_call_base;fs/namei.o|.text.vfs_rmdir|security_inode_rmdir|__bpf_call_base;fs/namei.o|.text.vfs_symlink|security_inode_symlink|__bpf_call_base;fs/namei.o|.text.vfs_tmpfile|security_inode_post_create_tmpfile|__bpf_call_base;fs/namei.o|.text.vfs_unlink|security_inode_unlink|__bpf_call_base;fs/namespace.o|.text.path_mount|security_sb_kern_mount|__bpf_call_base;fs/open.o|.text.__x64_sys_chroot|security_path_chroot|__bpf_call_base;fs/open.o|.text.chmod_common|security_path_chmod|__bpf_call_base;fs/open.o|.text.chown_common|security_path_chown|__bpf_call_base;fs/open.o|.text.vfs_fallocate|security_file_permission|__bpf_call_base;fs/read_write.o|.text.rw_verify_area|security_file_permission|__bpf_call_base;fs/readdir.o|.text.iterate_dir|security_file_permission|__bpf_call_base;fs/remap_range.o|.text.remap_verify_area|security_file_permission|__bpf_call_base;fs/stat.o|.text.do_readlinkat|security_inode_readlink|__bpf_call_base;fs/stat.o|.text.vfs_getattr|security_inode_getattr|__bpf_call_base;init/initramfs.o|.init.text|security_initramfs_populated|__bpf_call_base;kernel/events/core.o|.text.__do_sys_perf_event_open|security_locked_down|__bpf_call_base;kernel/params.o|.text.param_check_unsafe|security_locked_down|__bpf_call_base;kernel/sys.o|.text.__x64_sys_prlimit64|security_task_prlimit|__bpf_call_base;kernel/sys.o|.text.do_prlimit|security_task_setrlimit|__bpf_call_base;mm/mmap.o|.text.__do_sys_remap_file_pages|security_mmap_file|__bpf_call_base;mm/mprotect.o|.text.do_mprotect_pkey.constprop.0|security_file_mprotect|__bpf_call_base;mm/util.o|.text.vm_mmap_pgoff|security_mmap_file|__bpf_call_base;net/core/scm.o|.text.scm_recv_one_fd|security_file_receive|__bpf_call_base;fs/ext4/super.o|.text.ext4_fill_super|ext4_orphan_cleanup,ext4_multi_mount_protect|__bpf_call_base;fs/ext4/super.o|.text.update_super_work|jbd2_journal_start|__x64_sys_ni_syscall;fs/ext4/ext4_jbd2.o|.text.__ext4_journal_start_sb|jbd2__journal_start|__x64_sys_ni_syscall;kernel/panic.o|.text.vpanic|sys_info|__bpf_call_base;fs/ext4/file.o|.text.ext4_file_read_iter|iomap_dio_rw|__x64_sys_ni_syscall;mm/memory.o|.text.fault_dirty_shared_page|balance_dirty_pages_ratelimited|__bpf_call_base;fs/ext4/ext4_jbd2.o|.text.__ext4_journal_start_reserved|jbd2_journal_start_reserved|__x64_sys_ni_syscall;init/initramfs.o|.init.text|.text.show_mem|__bpf_call_base;mm/oom_kill.o|.text.dump_header|__show_mem|__bpf_call_base;mm/page_alloc.o|.text.warn_alloc|__show_mem|__bpf_call_base;fs/ext4/super.o|.text.ext4_fill_super|ext4_calculate_overhead|__bpf_call_base;arch/x86/kernel/cpu/common.o|.init.text|.text.parse_set_clear_cpuid|__bpf_call_base;drivers/pci/bus.o|.text.pci_bus_add_device|pci_proc_attach_device|__bpf_call_base;fs/jbd2/journal.o|.text.jbd2_stats_proc_init|proc_mkdir,proc_create_data|__bpf_call_base;fs/jbd2/journal.o|.text.jbd2_stats_proc_init|.rodata.jbd2_info_proc_ops|LDJ_NULL*'
O12='uartps:/home/user/j-dro-Linux/scripts/names_J/uartops_J.txt:272:264'
export LDJ_REDIR="$LDJ_REDIR;$R12" LDJ_OPSNULL="$LDJ_OPSNULL;$O12"
R13='kernel/sys.o|.text.__x64_sys_prctl|.text.prctl_set_mm,arch_prctl_spec_ctrl_get,arch_prctl_spec_ctrl_set,get_tsc_mode,set_tsc_mode,set_syscall_user_dispatch,prctl_get_seccomp|__x64_sys_ni_syscall;kernel/sys.o|.text.__x64_sys_prctl|walk_process_tree|__bpf_call_base;arch/x86/kernel/process.o|.text.__x64_sys_arch_prctl|fpu_xstate_prctl|__x64_sys_ni_syscall;kernel/nsproxy.o|.text.copy_namespaces|.text.create_new_namespaces|__x64_sys_ni_syscall;kernel/nsproxy.o|.text.exec_task_namespaces|.text.create_new_namespaces|__x64_sys_ni_syscall;fs/namespace.o|.text.path_mount|.text.__do_loopback,.text.do_move_mount,.text.invent_group_ids,reconfigure_super|__x64_sys_ni_syscall;fs/namespace.o|.text.path_mount|change_mnt_propagation|__bpf_call_base;fs/ext4/inode.o|.text.ext4_map_blocks|ext4_ext_map_blocks,ext4_ind_map_blocks|__x64_sys_ni_syscall;fs/ext4/extents.o|.text.ext4_ext_map_blocks|ext4_mb_new_blocks,.text.get_implied_cluster_alloc.isra.0,.text.ext4_ext_find_goal|__bpf_call_base;fs/ext4/extents.o|.text.ext4_ext_map_blocks|ext4_ext_insert_extent,.text.ext4_ext_search_right|__x64_sys_ni_syscall;fs/ext4/extents.o|.text.ext4_ext_map_blocks|ext4_free_blocks,ext4_discard_preallocations|__bpf_call_base;fs/ext4/indirect.o|.text.ext4_ind_map_blocks|ext4_mb_new_blocks,ext4_new_meta_blocks,ext4_free_blocks,ext4_inode_to_goal_block|__bpf_call_base;fs/ext4/file.o|.text.ext4_release_file|ext4_discard_preallocations|__bpf_call_base;fs/ext4/super.o|.text.ext4_clear_inode|ext4_discard_preallocations|__bpf_call_base;fs/ext4/extents.o|.text.ext4_ext_map_blocks|.text.ext4_split_convert_extents,.text.ext4_split_extent,.text.__ext4_ext_dirty,.text.ext4_ext_get_access,.text.ext4_ext_zeroout,.text.ext4_zeroout_es|__x64_sys_ni_syscall;fs/ext4/extents.o|.text.ext4_ext_map_blocks|.text.ext4_ext_try_to_merge,.text.ext4_update_inode_fsync_trans,.text.ext4_ext_mark_unwritten|__bpf_call_base;fs/ext4/extents_status.o|.text.ext4_es_insert_extent|ext4_da_update_reserve_space|__bpf_call_base;drivers/pci/vc.o|.text.pci_allocate_vc_save_buffers|.text.pci_vc_do_save_buffer|__bpf_call_base;drivers/pci/vc.o|.text.pci_save_vc_state|.text.pci_vc_do_save_buffer|__bpf_call_base;drivers/pci/vc.o|.text.pci_restore_vc_state|.text.pci_vc_do_save_buffer|__bpf_call_base;drivers/tty/serial/8250/8250_platform.o|.text.serial8250_probe|serial8250_register_8250_port|__x64_sys_ni_syscall;kernel/seccomp.o|.text.__seccomp_filter|.text.seccomp_do_user_notification.isra.0|__x64_sys_ni_syscall;fs/namespace.o|.text.attach_recursive_mnt|propagate_mnt,.text.invent_group_ids|__bpf_call_base;fs/sysfs/mount.o|.init.text|register_filesystem|__bpf_call_base;fs/sysfs/mount.o|.init.text|.data.sysfs_fs_type|LDJ_NULL*;init/main.o|.init.text|prepare_namespace|__bpf_call_base;fs/ext4/indirect.o|.text.ext4_ind_map_blocks|__ext4_mark_inode_dirty,__ext4_journal_get_write_access,__ext4_handle_dirty_metadata,__ext4_journal_get_create_access|__x64_sys_ni_syscall;fs/ext4/indirect.o|.text.ext4_ind_map_blocks|bdev_getblk|__bpf_call_base;fs/ext4/mballoc.o|.text.ext4_mb_init|.text.ext4_discard_work|LDJ_NULL*;fs/ext4/ioctl.o|.text.ext4_force_shutdown|bdev_freeze,bdev_thaw|__x64_sys_ni_syscall;mm/vmstat.o|.init.text|proc_create_seq_private|__bpf_call_base;mm/vmstat.o|.init.text|.rodata.fragmentation_op,.rodata.pagetypeinfo_op,.rodata.vmstat_op,.rodata.zoneinfo_op|LDJ_NULL*;init/main.o|.init.text|init_irq_proc|__bpf_call_base;fs/fs_context.o|.text.alloc_fs_context|.text.legacy_init_fs_context|LDJ_NULL*;fs/fs_context.o|.text.finish_clean_context|.text.legacy_init_fs_context|__x64_sys_ni_syscall;fs/namespace.o|.text.path_mount|fs_context_for_reconfigure|__x64_sys_ni_syscall;init/do_mounts.o|.init.text|early_lookup_bdev,init_chdir,init_chroot,init_mknod,init_mount,init_unlink|__x64_sys_ni_syscall;init/do_mounts.o|.init.text|initrd_load,wait_for_device_probe,async_synchronize_full,driver_probe_done,printk_all_partitions,list_bdev_fs_names,get_fs_type|__bpf_call_base;fs/init.o|.init.text|path_umount|__x64_sys_ni_syscall;drivers/pci/pci.o|.text.__pci_config_acs|.text.pci_dev_str_match|__x64_sys_ni_syscall;drivers/pci/pci.o|.text.pci_reassigndev_resource_alignment|.text.pci_dev_str_match|__x64_sys_ni_syscall;mm/vmalloc.o|.init.text|proc_create_single_data|__bpf_call_base;mm/vmalloc.o|.init.text|.text.vmalloc_info_show|LDJ_NULL*;kernel/resource.o|.init.text|proc_create_seq_private|__bpf_call_base;kernel/resource.o|.init.text|.rodata.resource_op|LDJ_NULL*;fs/proc/proc_tty.o|.init.text|proc_create_seq_private|__bpf_call_base;fs/proc/proc_tty.o|.init.text|tty_ldiscs_seq_ops,.rodata.tty_drivers_op|LDJ_NULL*;drivers/pci/probe.o|.text.pci_scan_child_bus_extend|.text.pci_scan_bridge_extend|__bpf_call_base;drivers/pci/probe.o|.text.pci_setup_device|.text.pci_read_bridge_windows|__bpf_call_base;drivers/pci/setup-bus.o|.text.__pci_bus_size_bridges|.text.pbus_size_mem|__bpf_call_base;drivers/pci/setup-bus.o|.text.__pci_bus_assign_resources|pci_setup_cardbus|__bpf_call_base;drivers/pci/setup-bus.o|.text.pci_root_bus_distribute_available_resources|.text.pci_bridge_distribute_available_resources|__bpf_call_base;drivers/base/core.o|.text.device_add|.text.__fw_devlink_link_to_consumers.isra.0,.text.__fw_devlink_link_to_suppliers,.text.fw_devlink_parse_fwtree|__bpf_call_base;drivers/base/core.o|.text.device_links_driver_bound|.text.fw_devlink_pickup_dangling_consumers|__bpf_call_base;drivers/virtio/virtio_pci_modern.o|.text.vp_set_status|.text.virtio_pci_admin_cmd_dev_parts_objects_enable,.text.virtio_pci_admin_cmd_list_init,vp_modern_admin_cmd_exec|__bpf_call_base;drivers/virtio/virtio_ring.o|.text.vring_create_virtqueue|.text.vring_create_virtqueue_packed.isra.0|__bpf_call_base;drivers/virtio/virtio_ring.o|.text.vring_create_virtqueue_map|.text.vring_create_virtqueue_packed.isra.0|__bpf_call_base;drivers/virtio/virtio_ring.o|.text.virtqueue_get_buf_ctx|.text.detach_buf_packed|__bpf_call_base'
O13='ntty:/home/user/j-dro-Linux/scripts/names_J/nttyops_J.txt:144:40,96,120,128;blkra:/home/user/j-dro-Linux/scripts/names_J/blkaops_J.txt:152:24;fshold:/home/user/j-dro-Linux/scripts/names_J/fsholder_J.txt:32:16,24;blkwb:/home/user/j-dro-Linux/scripts/names_J/blkaops_J.txt:152:32,40;sysfskf:/home/user/j-dro-Linux/scripts/names_J/sysfskf_J.txt:104:0,16,48,72,88,96;e4xg:/home/user/j-dro-Linux/scripts/names_J/e4x_J.txt:48:32;vpcfg:/home/user/j-dro-Linux/scripts/names_J/vpcfg_J.txt:144:96,104,120,128,136;vmqpoll:/home/user/j-dro-Linux/scripts/names_J/vmqops_J.txt:136:64;syscore:/home/user/j-dro-Linux/scripts/names_J/syscore_J.txt:24:0,8;s8250pm:/home/user/j-dro-Linux/scripts/names_J/s8250drv_J.txt:200:24,32;cshpet:/home/user/j-dro-Linux/scripts/names_J/cshpet_J.txt:200:128,136;e4sfrz:/home/user/j-dro-Linux/scripts/names_J/e4s_J.txt:192:80,96'
Z13='drivers/char/mem.o:.rodata.devlist,drivers/virtio/virtio_pci_common.o:.rodata.virtio_pci_err_handler'
export LDJ_REDIR="$LDJ_REDIR;$R13" LDJ_OPSNULL="$LDJ_OPSNULL;$O13" LDJ_ZEROTAB="$LDJ_ZEROTAB,$Z13"
R14='net/core/filter.o|.text.bpf_convert_filter|.text.convert_bpf_ld_abs,bpf_user_rnd_init_once|__bpf_call_base;drivers/tty/n_tty.o|.text.process_echoes|.text.__process_echoes|__bpf_call_base;drivers/tty/n_tty.o|.text.commit_echoes|.text.__process_echoes|__bpf_call_base;drivers/tty/serial/8250/8250_port.o|.text.serial8250_handle_irq_locked|serial8250_rx_chars|__bpf_call_base;kernel/fork.o|.text.copy_process|pidfd_prepare|__x64_sys_ni_syscall;kernel/fork.o|.text.copy_process|__ptrace_link|__bpf_call_base;lib/crypto/blake2s.o|.text.blake2s_compress|blake2s_compress_ssse3,blake2s_compress_avx512|blake2s_compress_generic;mm/filemap.o|.text.__generic_file_write_iter|generic_file_direct_write,direct_write_fallback|__x64_sys_ni_syscall;fs/ext4/super.o|.text.ext4_alloc_inode|ext4_end_io_rsv_work|__bpf_call_base*;block/genhd.o|.init.text|.rodata.diskstats_op|partitions_op*;fs/init.o|.init.text|vfs_symlink,vfs_link|__x64_sys_ni_syscall;drivers/pci/pci-sysfs.o|.text.pci_create_sysfs_dev_files|.text.pci_create_resource_files|__x64_sys_ni_syscall;drivers/pci/pci-sysfs.o|.text.__resource_resize_store|.text.pci_create_resource_files|__x64_sys_ni_syscall;drivers/pci/pci-sysfs.o|.text.__resource_resize_store|.text.pci_remove_resource_files|__bpf_call_base;drivers/pci/pci-sysfs.o|.text.pci_remove_sysfs_dev_files|.text.pci_remove_resource_files|__bpf_call_base;mm/backing-dev.o|.text.bdi_init|wb_workfn|__bpf_call_base*;drivers/tty/serial/8250/8250_port.o|.text.serial8250_config_port|probe_irq_on,probe_irq_off,.text.size_fifo,.text.autoconfig_read_divisor_id|__bpf_call_base;drivers/pci/pci.o|.text.pci_enable_acs|.text.__pci_config_acs|__bpf_call_base;drivers/pci/probe.o|.text.pci_read_bridge_bases|.text.pci_read_bridge_io,.text.pci_read_bridge_mmio,.text.pci_read_bridge_mmio_pref|__bpf_call_base;fs/file.o|.text.alloc_fd|.text.expand_files|__x64_sys_ni_syscall;kernel/exit.o|.text.do_exit|exit_ptrace|__bpf_call_base;kernel/entry/syscall-common.o|.text.syscall_trace_enter|syscall_user_dispatch|__bpf_call_base;fs/namei.o|.text.path_openat|vfs_tmpfile|__x64_sys_ni_syscall;fs/namei.o|.text.kernel_tmpfile_open|vfs_tmpfile|__x64_sys_ni_syscall;fs/ext4/inode.o|.text.ext4_getblk|__ext4_journal_get_create_access|__x64_sys_ni_syscall;fs/ext4/super.o|.text.ext4_parse_param|fs_lookup_param|__x64_sys_ni_syscall;block/disk-events.o|.text.disk_alloc_events|.text.disk_events_workfn|__bpf_call_base*;drivers/tty/tty_buffer.o|.text.tty_buffer_init|.text.flush_to_ldisc|__bpf_call_base*;kernel/time/ntp.o|.data.sync_work|.text.sync_hw_clock|__bpf_call_base*;drivers/tty/serial/8250/8250_core.o|.text.serial8250_setup_port|.text.serial8250_timeout|__bpf_call_base*;drivers/tty/serial/8250/8250_core.o|.text.univ8250_release_irq|.text.serial8250_timeout|__bpf_call_base*;drivers/tty/serial/8250/8250_core.o|.text.univ8250_setup_timer|.text.serial8250_backup_timeout|__bpf_call_base*;kernel/bpf/core.o|.text.bpf_prog_select_runtime|.text.__bpf_prog_map_compatible|__bpf_call_base;fs/file.o|.text.dup_fd|.text.alloc_fdtable|__x64_sys_ni_syscall;kernel/printk/printk.o|.text.register_console|.text.unregister_console_locked|__bpf_call_base;kernel/printk/printk.o|.init.text|.text.unregister_console_locked|__bpf_call_base;fs/stat.o|.text.do_readlinkat|vfs_readlink|__x64_sys_ni_syscall;fs/ext4/file.o|.text.ext4_file_read_iter|.text.ext4_should_use_dio|__bpf_call_base;fs/ext4/file.o|.text.ext4_file_write_iter|.text.ext4_should_use_dio|__bpf_call_base;kernel/exit.o|.text.release_task|__ptrace_unlink|__bpf_call_base;kernel/exit.o|.text.wait_consider_task|__ptrace_unlink|__bpf_call_base;drivers/tty/n_tty.o|.text.n_tty_write|tty_check_change|__bpf_call_base;fs/ext4/inode.o|.text.ext4_map_blocks|ext4_fc_track_range|__bpf_call_base;drivers/pci/pci.o|.text.pci_save_state|pci_save_aspm_l1ss_state|__bpf_call_base;mm/filemap.o|.text.filemap_read|.text.filemap_end_dropbehind|__bpf_call_base;fs/stat.o|.text.vfs_getattr_nosec|bdev_statx|__bpf_call_base'
O14='e4sput:/home/user/j-dro-Linux/scripts/names_J/e4s_J.txt:192:56;pidfsxs:/home/user/j-dro-Linux/scripts/names_J/pidfsx_J.txt:48:40;regsets:/home/user/j-dro-Linux/scripts/names_J/regsets_J.txt:256:0,8,16,64,72,80,128,136,144,192,200,208;pciphys:/home/user/j-dro-Linux/scripts/names_J/pciphys_J.txt:104:88;vpdrvrm:/home/user/j-dro-Linux/scripts/names_J/vpdrv_J.txt:272:24;vblkrm:/home/user/j-dro-Linux/scripts/names_J/vblkdrv_J.txt:264:208;s8250rm:/home/user/j-dro-Linux/scripts/names_J/s8250drv_J.txt:200:8;blkwp:/home/user/j-dro-Linux/scripts/names_J/blkaops_J.txt:152:8;uartwus:/home/user/j-dro-Linux/scripts/names_J/uartops_J.txt:272:192;devlinkintf:/home/user/j-dro-Linux/scripts/names_J/devlinkintf_J.txt:40:24,32;mntnsinst:/home/user/j-dro-Linux/scripts/names_J/mntnsops_J.txt:56:32;ramfsdir:/home/user/j-dro-Linux/scripts/names_J/ramfsdir_J.txt:256:64,152;fshmd:/home/user/j-dro-Linux/scripts/names_J/fsholder_J.txt:32:0;e4sdirty:/home/user/j-dro-Linux/scripts/names_J/e4s_J.txt:192:24,184;pidfsfd:/home/user/j-dro-Linux/scripts/names_J/pidfsfops_J.txt:272:216;dirllseek:/home/user/j-dro-Linux/scripts/names_J/dirllseek_J.txt:272:16;uarthup:/home/user/j-dro-Linux/scripts/names_J/uartops_J.txt:272:152;disktype:/home/user/j-dro-Linux/scripts/names_J/disktype_J.txt:56:32;nttyflush:/home/user/j-dro-Linux/scripts/names_J/nttyops_J.txt:144:32;pidfsxg:/home/user/j-dro-Linux/scripts/names_J/pidfsx_J.txt:48:32;pciconf2:/home/user/j-dro-Linux/scripts/names_J/pciconf2_J.txt:16:0,8;uartthr:/home/user/j-dro-Linux/scripts/names_J/uartops_J.txt:272:120,128;proclseek:/home/user/j-dro-Linux/scripts/names_J/procops_J.txt:88:40;vblkreset:/home/user/j-dro-Linux/scripts/names_J/vblkdrv_J.txt:264:240,248;busdrvattr:/home/user/j-dro-Linux/scripts/names_J/busdrvattr_J.txt:32:16,24'
Z14='drivers/base/swnode.o:.rodata.software_node_ops'
export LDJ_REDIR="$LDJ_REDIR;$R14" LDJ_OPSNULL="$LDJ_OPSNULL;$O14" LDJ_ZEROTAB="$LDJ_ZEROTAB,$Z14"
R15='arch/x86/kernel/signal.o|.text.arch_do_signal_or_restart|x64_setup_rt_frame|__x64_sys_ni_syscall'
O15='rtclass:/home/user/j-dro-Linux/scripts/names_J/rtclass_J.txt:224:0,8,16,32,64,72,80,96,128,136,168,184,200,208,216'
export LDJ_REDIR="$LDJ_REDIR;$R15" LDJ_OPSNULL="$LDJ_OPSNULL;$O15"
exec "$H/ld_J.sh" "$@"
