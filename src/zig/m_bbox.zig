// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Box = extern struct {
    top: i32 = -0x80000000,
    bottom: i32 = 0x7fffffff,
    left: i32 = 0x7fffffff,
    right: i32 = -0x80000000,
};

export fn M_ClearBox(box: *Box) void {
    box.* = .{};
}

export fn M_AddToBox(box: *Box, x: i32, y: i32) void {
    if (x < box.left) {
        box.left = x;
    } else if (x > box.right) {
        box.right = x;
    }
    if (y < box.bottom) {
        box.bottom = y;
    } else if (y > box.top) {
        box.top = y;
    }
}
