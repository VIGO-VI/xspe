#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# A cbcaot for tests/xcc/cclink.cmake: it takes the arguments of L1,
# "cbcaot --exec OUT IMAGE" (tools/xcc/README.md, "The link"), and copies the
# image to OUT, so that the test reads what xcc's link gave cbcaot.
# CBCSTUB_FAIL=N: it ends with N and writes nothing.
if [ "$#" -ne 3 ] || [ "$1" != "--exec" ]; then
	echo "cbcstub: not cbcaot --exec OUT IMAGE: $*" >&2
	exit 2
fi
if [ -n "$CBCSTUB_FAIL" ]; then
	exit "$CBCSTUB_FAIL"
fi
cp "$3" "$2"
