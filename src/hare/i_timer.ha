// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
@symbol("DG_GetTicksMs") fn ticks_ms() u32;
@symbol("DG_SleepMs") fn sleep_ms(ms: u32) void;

def TICRATE: u32 = 35;
let base: u32 = 0;

fn elapsed() u32 = {
	const now = ticks_ms();
	if (base == 0) base = now;
	return now - base;
};

export @symbol("I_GetTicks") fn ticks() int = ticks_ms(): int;
export @symbol("I_GetTime") fn time() int = (elapsed() * TICRATE / 1000): int;
export @symbol("I_GetTimeMS") fn time_ms() int = elapsed(): int;
export @symbol("I_Sleep") fn sleep(ms: int) void = sleep_ms(ms: u32);
export @symbol("I_WaitVBL") fn wait_vbl(count: int) void = { _ = count; };
export @symbol("I_InitTimer") fn init() void = void;
