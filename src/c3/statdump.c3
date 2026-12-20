// Copyright (C) 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::statistics;

struct Player
{
    int active, kills, items, secrets, time;
    int[4] frags;
    int score;
}

struct Level
{
    int episode, secret, last, next;
    int kills, items, secrets, frags;
    int par, local;
    Player[4] players;
}

Level[32] captures;
uint count;
extern fn int has_option(char* key) @cname("M_ParmExists");

fn void capture(Level* stats) @export("StatCopy")
{
    if (has_option("-statdump") && count < captures.len) captures[count++] = *stats;
}

fn Level* snapshot(uint index) @export("DoomStatAt")
{
    return index < count ? &captures[index] : null;
}

// The pinned build captures levels in memory with text output disabled.
fn void dump() @export("StatDump") {}
