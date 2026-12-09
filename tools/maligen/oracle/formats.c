/* SPDX-License-Identifier: GPL-3.0-or-later */
/* Mesa's pan_format.c tables of one architecture (formats-oracle.sh builds it with -DPAN_ARCH=N): "F index hw bind" for
   pan_pipe_format, "B index internal writeback pu au" for pan_blendable_formats, each non-empty entry. */
#include <stdio.h>
#include "pan_format.h"
#include "genxml/gen_macros.h"
int main(void) {
  for (unsigned i = 0; i < PIPE_FORMAT_COUNT; i++) {
    const struct pan_format *f = &GENX(pan_pipe_format)[i];
    if (f->hw || f->bind) printf("F %u %x %x\n", i, f->hw, f->bind);
    const struct pan_blendable_format *b = &GENX(pan_blendable_formats)[i];
    if (b->internal || b->writeback) printf("B %u %x %x %x %x\n", i, b->internal, b->writeback, b->bifrost[0], b->bifrost[1]);
  }
  return 0;
}
