// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::bbox;

struct Box
{
    int top, bottom, left, right;
}

fn void clear(Box* box) @export("M_ClearBox")
{
    *box = { int::min, int::max, int::max, int::min };
}

fn void add(Box* box, int x, int y) @export("M_AddToBox")
{
    if (x < box.left) { box.left = x; }
    else if (x > box.right) { box.right = x; }

    if (y < box.bottom) { box.bottom = y; }
    else if (y > box.top) { box.top = y; }
}
