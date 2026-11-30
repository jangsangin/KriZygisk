#pragma once

#include <dlfcn.h>

#include "zkd_misc.h"

// C++ callers may leave out the display name.
inline void *DlopenMem(int memfd, int flags) { return DlopenMem(memfd, flags, nullptr); }
