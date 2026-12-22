// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::thinkers;

alias Action = fn void(Thinker*);
struct Thinker
{
    Thinker* prev;
    Thinker* next;
    Action action;
}

// Only view_z matters here. The ABI test checks the player array stride.
struct Layer { void* state; int[3] values; }
struct Player
{
    void* actor;
    int state;
    char[16] command;
    int view_z;
    int[49] stats;
    char* message;
    int[2] counts;
    void* attacker;
    int[3] colors;
    Layer[2] layers;
    int secret;
}

extern Player[4] players;
extern int[4] playeringame;
extern int consoleplayer;
extern int paused;
extern int netgame;
extern int menuactive;
extern int demoplayback;
extern fn void player_think(Player* p) @cname("P_PlayerThink");
extern fn void update_specials() @cname("P_UpdateSpecials");
extern fn void respawn_specials() @cname("P_RespawnSpecials");
extern fn void release(void* ptr) @cname("Z_Free");

int leveltime @export("leveltime");
Thinker head @export("thinkercap");

fn void init() @export("P_InitThinkers")
{
    head.prev = head.next = &head;
}

fn void add(Thinker* node) @export("P_AddThinker")
{
    node.prev = head.prev;
    node.next = &head;
    head.prev.next = node;
    head.prev = node;
}

fn void remove(Thinker* node) @export("P_RemoveThinker")
{
    node.action = (Action)uptr::max;
}

fn void allocate(Thinker* node) @export("P_AllocateThinker") {}

fn void run() @export("P_RunThinkers")
{
    Thinker* node = head.next;
    while (node != &head)
    {
        if ((sz)node.action == -1)
        {
            Thinker* next = node.next;
            next.prev = node.prev;
            node.prev.next = next;
            release(node);
            node = next;
        }
        else
        {
            if (node.action) node.action(node);
            // A callback may just have appended the next node.
            node = node.next;
        }
    }
}

fn void tick() @export("P_Ticker")
{
    if (paused) return;
    if (!netgame && menuactive && !demoplayback && players[consoleplayer].view_z != 1) return;
    for (usz i = 0; i < players.len; i++)
    {
        if (playeringame[i]) player_think(&players[i]);
    }
    run();
    update_specials();
    respawn_specials();
    leveltime++;
}
