	.arch armv8-a+crc
	.file	"bounds.c"
// GNU C89 (Buildroot 2021.11-12449-g1bef613319) version 13.3.0 (aarch64-buildroot-linux-gnu)
//	compiled by GNU C version 10.2.1 20210110, GMP version 6.3.0, MPFR version 4.1.1, MPC version 1.3.1, isl version none
// GGC heuristics: --param ggc-min-expand=100 --param ggc-min-heapsize=131072
// options passed: -mlittle-endian -mgeneral-regs-only -mpc-relative-literal-loads -mcpu=cortex-a53 -mabi=lp64 -O3 -std=gnu90 -fstack-protector-strong -fno-strict-aliasing -fno-common -fno-asynchronous-unwind-tables -fno-pic -fno-delete-null-pointer-checks -fno-signed-zeros -fassociative-math -fno-trapping-math -freciprocal-math -fno-math-errno -fno-allow-store-data-races -fstack-protector-strong -fno-omit-frame-pointer -fno-optimize-sibling-calls -fno-var-tracking-assignments -fno-inline-functions-called-once -ffunction-sections -fdata-sections -fno-strict-overflow -fno-merge-all-constants -fmerge-constants -fstack-check=no
	.text
	.section	.text.startup.main,"ax",@progbits
	.align	2
	.p2align 4,,15
	.global	main
	.type	main, %function
main:
.LFB263:
	.cfi_startproc
// kernel/bounds.c:18: 	DEFINE(NR_PAGEFLAGS, __NR_PAGEFLAGS);
#APP
// 18 "kernel/bounds.c" 1
	
.ascii "->NR_PAGEFLAGS 21 __NR_PAGEFLAGS"	//
// 0 "" 2
// kernel/bounds.c:19: 	DEFINE(MAX_NR_ZONES, __MAX_NR_ZONES);
// 19 "kernel/bounds.c" 1
	
.ascii "->MAX_NR_ZONES 2 __MAX_NR_ZONES"	//
// 0 "" 2
// kernel/bounds.c:21: 	DEFINE(NR_CPUS_BITS, ilog2(CONFIG_NR_CPUS));
// 21 "kernel/bounds.c" 1
	
.ascii "->NR_CPUS_BITS 3 ilog2(CONFIG_NR_CPUS)"	//
// 0 "" 2
// kernel/bounds.c:23: 	DEFINE(SPINLOCK_SIZE, sizeof(spinlock_t));
// 23 "kernel/bounds.c" 1
	
.ascii "->SPINLOCK_SIZE 4 sizeof(spinlock_t)"	//
// 0 "" 2
// kernel/bounds.c:27: }
#NO_APP
	mov	w0, 0	//,
	ret	
	.cfi_endproc
.LFE263:
	.size	main, .-main
	.ident	"GCC: (Buildroot 2021.11-12449-g1bef613319) 13.3.0"
	.section	.note.GNU-stack,"",@progbits
