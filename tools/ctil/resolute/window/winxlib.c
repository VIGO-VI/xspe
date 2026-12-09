/* winxlib.c - the x11_xlib window back end (XSPE_WINDOW_HOST=x11_xlib, or x11 without x11_raw and XCB's own
 * connection): winx11.c on Xlib's connection.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * XOpenDisplay makes the connection; XGetXCBConnection gives the XCB connection under it, and XSetEventQueueOwner
 * (XCBOwnsEventQueue) leaves its events to XCB, so the pump, the pictures (MIT-SHM, Present), RandR and the input
 * back ends' (hidxcb.c) paths are x11_xcb's, unchanged: nothing is copied into an XEvent, and Xlib's own queue
 * stays empty. Vulkan's surface is VK_KHR_xlib_surface on the Display. For a program that must hold an Xlib
 * Display (a library that takes one); otherwise x11_raw or x11_xcb [XLIB-XCB].
 */
#define CTIL_WINDOW_X11_XLIB 1
#include "winx11.c"
