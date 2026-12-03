// ==============================================================================
// assembly-ui: Linux AArch64 Syscall Numbers (src/aarch64/linux/linux_defs.inc)
// (asm-generic/unistd.h)
// ==============================================================================
.equ SYS_FTRUNCATE,    46
.equ SYS_OPENAT,       56
.equ SYS_CLOSE,        57
.equ SYS_READ,         63
.equ SYS_WRITE,        64
.equ SYS_PPOLL,        73
.equ SYS_EXIT,         93
.equ SYS_SOCKET,       198
.equ SYS_CONNECT,      203
.equ SYS_SENDMSG,      211
.equ SYS_RECVMSG,      212
.equ SYS_MMAP,         222
.equ SYS_MEMFD_CREATE, 279

.equ AT_FDCWD,         -100
