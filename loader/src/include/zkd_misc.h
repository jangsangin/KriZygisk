// Small helpers shared by the injector and the ptracer (C API).
#pragma once

#include <stdbool.h>
#include <stdio.h>

#ifdef __cplusplus
extern "C" {
#endif

// Nothing clears task->ptrace_message before Linux 5.3, so the pid a ptrace event stores there
// stays readable through PTRACE_GETEVENTMSG, in that task and in every child forked from it.
// From 5.3 ptrace_report_syscall() zeroes it when the tracee resumes, and 5.19 every stop does.
bool kernel_keeps_ptrace_message(void);

/// Calls `fn(line, len, ctx)` for each line of `fp` until it returns false. With `trim`, trailing
/// "\n", "\r" and " " and leading " " are removed; without it the line keeps its newline.
void zkd_file_readline(bool trim, FILE *fp, bool (*fn)(const char *line, size_t len, void *ctx),
                       void *ctx);

/// dlopen()s a library from a memory-backed descriptor (android_dlopen_ext with
/// ANDROID_DLEXT_USE_LIBRARY_FD). `name` may be NULL or "" for "/jit-cache-zygisk".
void *DlopenMem(int memfd, int flags, const char *name);

#ifdef __cplusplus
}
#endif
