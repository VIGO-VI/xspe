#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Fetches the public SUBLEQ programs of [MZSQ] (docs/refs.md) to DIR (default
# ~/.cache/subleq), from the Wayback Machine's copies, and checks their SHA-256.
# They are not in git: their pages give no licence. tests/sys/subleq/tests.cmake
# runs them when they are there (XSPE_SUBLEQ_CACHE).
set -eu
dir=${1:-$HOME/.cache/subleq}
mkdir -p "$dir"
wb=https://web.archive.org/web
mz=http://mazonka.com/subleq
# name  wayback-time  file  sha-256
while read -r name when file sum; do
	if [ ! -f "$dir/$name" ]; then
		fetch -q -o "$dir/$name.part" "$wb/${when}id_/$mz/$file" 2>/dev/null ||
			curl -sfL -o "$dir/$name.part" "$wb/${when}id_/$mz/$file"
		mv "$dir/$name.part" "$dir/$name"
	fi
	got=$( (sha256 -q "$dir/$name" 2>/dev/null) || sha256sum "$dir/$name" | cut -d' ' -f1)
	if [ "$got" != "$sum" ]; then
		echo "fetch.sh: $name: SHA-256 $got, not $sum" >&2
		exit 1
	fi
	echo "$name ok"
done <<EOF
mz_hw3 20230604122504 hw3 deafece5f4b554825459eeb91f9abe50909539f4ccff1ce7be292122f646675d
mz_si 20230607075751 si b18dfae859ccde42ef2c912f5d8c22508c6b912050550d6e04a3816fbe1354aa
mz_hw3.sq 20230914065203 hw3.sq fec836ad39c6e6635d7a802d3051854bf61550ad7ccb2778045e76050fd3b11c
mz_siout.sq 20230914065203 siout.sq 0d9f28a918a72bad27867cb791802329481f46b04583d2d6aa58fe5377dfd94a
mz_si.sq 20230604123952 si.sq 4aba96ed2dfb15d31c49f47107446c6c45c851da89b2648a0db9a99b7c033cab
EOF
