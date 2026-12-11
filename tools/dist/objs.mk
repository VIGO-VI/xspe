# SPDX-License-Identifier: GPL-3.0-or-later
# objs.mk - read with tools/gui/Makefile (make -f Makefile -f objs.mk ...), so that tools/dist/dist.sh takes the
# xmb GUI's objects and flags from the Makefile itself, not from a copy of them.
dist-objs:
	@echo $(XMBOBJS)
dist-cflags:
	@echo $(CFLAGS)
