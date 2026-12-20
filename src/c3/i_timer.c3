// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::timer;

extern fn uint now() @cname("DG_GetTicksMs");
extern fn void delay(uint ms) @cname("DG_SleepMs");

const uint TICRATE = 35;
uint base;

fn uint elapsed()
{
    uint ticks = now();
    if (!base) base = ticks;
    return ticks - base;
}

fn int ticks() @export("I_GetTicks") => (int)now();
fn int time() @export("I_GetTime") => (int)(elapsed() * TICRATE / 1000);
fn int time_ms() @export("I_GetTimeMS") => (int)elapsed();
fn void sleep(int ms) @export("I_Sleep") => delay((uint)ms);
fn void wait_vbl(int count) @export("I_WaitVBL") {}
fn void init() @export("I_InitTimer") {}
