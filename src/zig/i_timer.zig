// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
extern fn DG_GetTicksMs() u32;
extern fn DG_SleepMs(ms: u32) void;

const tic_rate = 35;
var base: u32 = 0;

fn elapsed() u32 {
    const now = DG_GetTicksMs();
    if (base == 0) base = now;
    return now -% base;
}

export fn I_GetTicks() i32 {
    return @bitCast(DG_GetTicksMs());
}

export fn I_GetTime() i32 {
    return @intCast((elapsed() *% tic_rate) / 1000);
}

export fn I_GetTimeMS() i32 {
    return @bitCast(elapsed());
}

export fn I_Sleep(ms: i32) void {
    DG_SleepMs(@bitCast(ms));
}

export fn I_WaitVBL(_: i32) void {}
export fn I_InitTimer() void {}
