// Host shim for Dobby: inline hooks are out of scope for this harness.
#pragma once
#ifdef __cplusplus
extern "C" {
#endif
typedef void (*dobby_dummy_func_t)();
#define RT_SUCCESS 0
#define RT_FAILED -1
int DobbyHook(void* address, dobby_dummy_func_t replace, dobby_dummy_func_t* origin);
int DobbyDestroy(void* address);
#ifdef __cplusplus
}
#endif
