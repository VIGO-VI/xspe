#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# xvfb.sh DIR COMMAND...: COMMAND run against an Xvfb of its own (never the user's display): the first free display
# number from 90, its authority file (a fresh cookie) in DIR, TCP off; Xvfb stopped after. Exit 77 (skipped) when
# there is no Xvfb or xauth, else COMMAND's status.
# XSPE_XVFB_SCREEN: its screen, WxHxD (default 1280x720x24).
dir=$1
shift
xvfb=$(command -v Xvfb) || { echo "skipped: no Xvfb"; exit 77; }
xauth=$(command -v xauth) || { echo "skipped: no xauth"; exit 77; }
mkdir -p "$dir" || exit 1
auth=$dir/xauth
n=90
while [ -e /tmp/.X11-unix/X$n ] || [ -e /tmp/.X$n-lock ]; do
	n=$((n + 1))
	[ $n -lt 140 ] || { echo "xvfb.sh: no free display from :90 to :139"; exit 1; }
done
rm -f "$auth"
: > "$auth"
"$xauth" -q -f "$auth" add ":$n" . "$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')" || exit 1
"$xvfb" ":$n" -auth "$auth" -nolisten tcp -screen 0 "${XSPE_XVFB_SCREEN:-1280x720x24}" > "$dir/xvfb.log" 2>&1 &
pid=$!
trap 'kill $pid 2> /dev/null; wait $pid 2> /dev/null' EXIT INT TERM
k=0
while [ ! -e /tmp/.X11-unix/X$n ]; do
	k=$((k + 1))
	if [ $k -gt 100 ] || ! kill -0 $pid 2> /dev/null; then
		echo "xvfb.sh: Xvfb :$n did not start"; cat "$dir/xvfb.log"
		exit 1
	fi
	sleep 0.1
done
DISPLAY=:$n XAUTHORITY=$auth "$@"
