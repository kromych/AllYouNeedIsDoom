// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Cheat = extern struct {
    sequence: [25]u8,
    original_len: usize,
    parameters: c_int,
    matched: usize,
    read: c_int,
    buffer: [5]u8,
};

export fn cht_CheckCheat(code: *Cheat, key: u8) c_int {
    var n: usize = 0;
    while (n < code.sequence.len and code.sequence[n] != 0) : (n += 1) {}
    if (code.parameters > 0 and n < code.original_len) return 0;

    if (code.matched < n) {
        code.matched = if (code.sequence[code.matched] == key) code.matched + 1 else 0;
        code.read = 0;
    } else if (code.read < code.parameters) {
        code.buffer[@intCast(code.read)] = key;
        code.read += 1;
    }

    if (code.matched < n or code.read < code.parameters) return 0;
    code.matched = 0;
    code.read = 0;
    return 1;
}

export fn cht_GetParam(code: *const Cheat, dest: [*]u8) void {
    const n: usize = @intCast(code.parameters);
    @memcpy(dest[0..n], code.buffer[0..n]);
}
