/* SPDX-License-Identifier: GPL-3.0-or-later */
/* tools/xcc's cc command line (tests/xcc/ccline.cmake): -std= gives
 * __STDC_VERSION__, -D and -U act in their order, -I finds ccline.h, which
 * -MD names, and the built-in <stdint.h> stays built in through an object */
#include <stdint.h>
#include "ccline.h"

long ccline_version = __STDC_VERSION__;
#ifdef CCLINE_A
int32_t ccline_a = CCLINE_A;
#endif
int32_t ccline_b = CCLINE_B;
