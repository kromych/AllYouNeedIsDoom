// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Event = extern struct {
    kind: c_int,
    data: [4]c_int,
};

var events: [64]Event = undefined;
var head: u6 = 0;
var tail: u6 = 0;

export fn D_PostEvent(event: *const Event) void {
    events[head] = event.*;
    head +%= 1;
}

export fn D_PopEvent() ?*Event {
    if (head == tail) return null;
    defer tail +%= 1;
    return &events[tail];
}

extern fn DG_GetKey(pressed: *c_int, key: *u8) c_int;
extern fn DesktopInputText() i32;
export var vanilla_keyboard_mapping: c_int = 1;
const right_shift = 0xb6;
var shifts: i32 = 0;

fn shifted(key: u8) u8 {
    return switch (key) {
        'a'...'z' => key - 'a' + 'A',
        '0'...'9' => ")!@#$%^&*("[key - '0'],
        39, '^' => '"',
        ',' => '<',
        '-' => '_',
        '.' => '>',
        '/' => '?',
        ';' => ':',
        '=' => '+',
        92 => '!',
        96 => 39,
        128...255 => 0,
        else => key,
    };
}

export fn I_InitInput() void {}

export fn I_GetEvent() void {
    var pressed: c_int = undefined;
    var key: u8 = undefined;
    while (DG_GetKey(&pressed, &key) != 0) {
        const down = pressed != 0;
        if (key == right_shift) shifts += if (down) @as(i32, 1) else -1;
        if (key != 0) {
            // A bound letter is still part of a typed cheat sequence.
            const raw = DesktopInputText();
            const ch: u8 = if (raw < 0) key else @intCast(raw);
            const text = if (!down) 0 else if (shifts > 0) shifted(ch) else ch;
            D_PostEvent(&.{ .kind = @intFromBool(!down), .data = .{ key, text, 0, 0 } });
        }
        if (!down) break;
    }
}
