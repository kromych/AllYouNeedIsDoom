// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::interaction;

const int UNIT = 65536;
const int BONUS = 6;
const int SHOOTABLE = 4;
const int DROPPED = 0x20000;
const int SHADOW = 0x40000;
const int COUNT_KILL = 0x400000;
const int COUNT_ITEM = 0x800000;
const int SKULL_FLY = 0x1000000;
struct Sector { int floor, ceiling; short floor_pic, ceiling_pic, light, special; }
struct Info
{
    int id, spawn, health, see, greeting, wait, attack, pain, chance, hurt;
    int melee, missile, death, extreme, cry, speed, radius, height, mass;
}
struct Actor
{
    void*[3] thinker;
    int x, y, z;
    Actor* next, prev;
    uint angle;
    int sprite, frame;
    Actor* block_next, block_prev;
    Sector** area;
    int floor, ceiling, radius, height, mx, my, mz, valid, kind;
    Info* stats;
    int tics;
    void* state;
    int flags, health, direction, moves;
    Actor* target;
    int reaction, threshold;
    Player* player;
}
struct Layer { void* state; int[3] values; }
struct Player
{
    Actor* body;
    int life;
    char[16] command;
    int view, height, delta, bob, health, armor, protection;
    int[6] powers, keys;
    int backpack;
    int[4] frags;
    int ready, pending;
    int[9] owned;
    int[4] ammo, limits;
    int attack, used, cheats, refire, kills, items, secrets;
    char* message;
    int damage, bonus;
    Actor* attacker;
    int[3] colors;
    Layer[2] layers;
    int secret;
}
struct Weapon { int ammo, up, down, ready, attack, flash; }
struct State
{
    int sprite, frame, tics;
    void* action;
    int next, x, y;
}
extern Player[4] players;
extern Weapon[9] weaponinfo;
extern State[967] states;
extern int[10240] finesine;
extern char*[40] notices @cname("DoomPickupText");
extern int gameskill;
extern int gamemode;
extern int gameversion;
extern int netgame;
extern int deathmatch;
extern int consoleplayer;
extern int automapactive;
int[4] maxammo @export("maxammo") = { 200, 50, 300, 50 };
int[4] clipammo @export("clipammo") = { 10, 4, 20, 1 };

extern fn void sound(Actor* from, int id) @cname("S_StartSound");
extern fn int animate(Actor* m, int state) @cname("P_SetMobjState");
extern fn Actor* spawn(int x, int y, int z, int kind) @cname("P_SpawnMobj");
extern fn void remove(Actor* m) @cname("P_RemoveMobj");
extern fn void drop(Player* p) @cname("P_DropWeapon");
extern fn int random() @cname("P_Random");
extern fn uint bearing(int x, int y, int x2, int y2) @cname("R_PointToAngle2");
extern fn int mul(int a, int b) @cname("FixedMul");
extern fn void tactile(int on, int off, int power) @cname("I_Tactile");
extern fn void close_map() @cname("AM_Stop");
extern fn void fail(char* msg, ...) @cname("I_Error");
extern fn void report_int(char* format, int n) @cname("DoomErrorInt");

fn int ammo(Player* p, int kind, int clips) @export("P_GiveAmmo")
{
    if (kind == 5) return 0;
    if (kind < 0 || kind >= 4)
    {
        report_int("P_GiveAmmo: bad type %i", kind);
        return 0;
    }
    int old = p.ammo[kind];
    if (old == p.limits[kind]) return 0;
    int n = clips ? clips * clipammo[kind] : clipammo[kind] / 2;
    if (gameskill == 0 || gameskill == 4) n *= 2;
    p.ammo[kind] = old + n;
    if (p.ammo[kind] > p.limits[kind]) p.ammo[kind] = p.limits[kind];
    if (old) return 1;
    switch (kind)
    {
        case 0: if (p.ready == 0) p.pending = p.owned[3] ? 3 : 1;
        case 1: if (p.ready <= 1 && p.owned[2]) p.pending = 2;
        case 2: if (p.ready <= 1 && p.owned[5]) p.pending = 5;
        case 3: if (p.ready == 0 && p.owned[4]) p.pending = 4;
    }
    return 1;
}

fn int equip(Player* p, int w, int dropped) @export("P_GiveWeapon")
{
    int fuel = weaponinfo[w].ammo;
    if (netgame && deathmatch != 2 && !dropped)
    {
        if (p.owned[w]) return 0;
        p.bonus += BONUS;
        p.owned[w] = 1;
        ammo(p, fuel, deathmatch ? 5 : 2);
        p.pending = w;
        if (p == &players[consoleplayer]) sound(null, 33);
        return 0; // The weapon stays for the other players.
    }
    int more = ammo(p, fuel, dropped ? 1 : 2);
    if (p.owned[w]) return more;
    p.owned[w] = 1;
    p.pending = w;
    return 1;
}

fn int heal(Player* p, int n) @export("P_GiveBody")
{
    if (p.health >= 100) return 0;
    p.health += n;
    if (p.health > 100) p.health = 100;
    p.body.health = p.health;
    return 1;
}
fn int armor(Player* p, int kind) @export("P_GiveArmor")
{
    if (p.armor >= kind*100) return 0;
    p.protection = kind;
    p.armor = kind*100;
    return 1;
}
fn void card(Player* p, int key) @export("P_GiveCard")
{
    if (p.keys[key]) return;
    p.bonus = BONUS;
    p.keys[key] = 1;
}
fn int power(Player* p, int i) @export("P_GivePower")
{
    switch (i)
    {
        case 0: p.powers[i] = 30*35;
        case 1: heal(p, 100); p.powers[i] = 1;
        case 2: p.powers[i] = 60*35; p.body.flags |= SHADOW;
        case 3: p.powers[i] = 60*35;
        case 4:
            if (p.powers[i]) return 0;
            p.powers[i] = 1;
        case 5: p.powers[i] = 120*35;
        default: return 0;
    }
    return 1;
}

fn void touch(Actor* item, Actor* m) @export("P_TouchSpecialThing")
{
    int dz = item.z - m.z;
    if (dz > m.height || dz < -8*UNIT || m.health <= 0 || !m.player) return;
    Player* p = m.player;
    int s = item.sprite;
    bool dropped = (item.flags & DROPPED) != 0;
    int effect = 32;
    int msg = s-55;
    switch (s)
    {
        case 55..56:
            if (!armor(p, s-54)) return;
        case 60:
        case 70:
            p.health += s == 60 ? 1 : 100;
            if (p.health > 200) p.health = 200;
            p.body.health = p.health;
            if (s == 70) effect = 93;
        case 61:
            if (++p.armor > 200) p.armor = 200;
            if (!p.protection) p.protection = 1;
        case 62..67:
            const int[6] KEYS = { 0, 2, 1, 3, 5, 4 };
            int key = KEYS[s-62];
            if (!p.keys[key]) p.message = notices[msg];
            card(p, key);
            if (netgame) return;
            msg = -1;
        case 68..69:
            if (!heal(p, s == 68 ? 10 : 25)) return;
            if (s == 69 && p.health < 25) msg = 39;
        case 74:
            if (gamemode != 2) return;
            p.body.health = p.health = 200;
            armor(p, 2);
            effect = 93;
        case 71..73:
        case 75..77:
            if (!power(p, s < 74 ? s-71 : s-72)) return;
            if (s == 72 && p.ready) p.pending = 0;
            effect = 93;
        case 78..85:
            const int[4] KINDS = { 0, 3, 2, 1 };
            int n = s % 2 ? 5 : 1;
            if (s == 78 && dropped) n = 0;
            if (!ammo(p, KINDS[(s-78)/2], n)) return;
        case 86:
            for (int i = 0; i < 4; ++i)
            {
                if (!p.backpack) p.limits[i] *= 2;
                ammo(p, i, 1);
            }
            p.backpack = 1;
        case 87..93:
            const int[7] GUNS = { 6, 3, 7, 4, 5, 2, 8 };
            bool found = dropped && (s == 88 || s >= 92);
            if (!equip(p, GUNS[s-87], (int)found)) return;
            effect = 33;
        default:
            fail("P_SpecialThing: Unknown gettable thing");
            return;
    }
    if (msg >= 0) p.message = notices[msg];
    if (item.flags & COUNT_ITEM) ++p.items;
    remove(item);
    p.bonus += BONUS;
    if (p == &players[consoleplayer]) sound(null, effect);
}

fn void kill(Actor* source, Actor* t) @export("P_KillMobj")
{
    t.flags &= ~(SHOOTABLE | 0x4000 | SKULL_FLY);
    if (t.kind != 18) t.flags &= ~512;
    t.flags |= 0x100000 | 0x400;
    t.height >>= 2;
    Player* victim = t.player;
    bool counts = (t.flags & COUNT_KILL) != 0;
    if (source && source.player)
    {
        if (counts) ++source.player.kills;
        if (victim) ++source.player.frags[victim - &players[0]];
    }
    else if (!netgame && counts) { ++players[0].kills; }
    if (victim)
    {
        if (!source) ++victim.frags[victim - &players[0]];
        t.flags &= ~2;
        victim.life = 1;
        drop(victim);
        if (victim == &players[consoleplayer] && automapactive) close_map();
    }
    bool extreme = t.health < -t.stats.health && t.stats.extreme;
    animate(t, extreme ? t.stats.extreme : t.stats.death);
    t.tics -= random() & 3;
    if (t.tics < 1) t.tics = 1;
    if (gameversion == 9) return;
    int kind;
    switch (t.kind)
    {
        case 1:
        case 23: kind = 63;
        case 2: kind = 77;
        case 10: kind = 73;
        default: return;
    }
    Actor* item = spawn(t.x, t.y, -2147483648, kind);
    item.flags |= DROPPED;
}

fn void knockback(Actor* t, Actor* from, Actor* source, int amount)
{
    if ((t.flags & 0x1000) || (source && source.player && source.player.ready == 7)) return;
    uint angle = bearing(from.x, from.y, t.x, t.y);
    int thrust = amount*(UNIT/8)*100 / t.stats.mass;
    if (amount < 40 && amount > t.health && t.z-from.z > 64*UNIT && (random() & 1))
    {
        angle += 0x80000000;
        thrust *= 4;
    }
    uint i = angle >> 19;
    t.mx += mul(thrust, finesine[i+2048]);
    t.my += mul(thrust, finesine[i]);
}

fn void damage(Actor* t, Actor* inflictor, Actor* source, int amount) @export("P_DamageMobj")
{
    if (!(t.flags & SHOOTABLE) || t.health <= 0) return;
    if (t.flags & SKULL_FLY) t.mx = t.my = t.mz = 0;
    Player* p = t.player;
    if (p && gameskill == 0) amount >>= 1;
    if (inflictor) knockback(t, inflictor, source, amount);
    if (p)
    {
        if ((*t.area).special == 11 && amount >= t.health) amount = t.health-1;
        if (amount < 1000 && ((p.cheats & 2) || p.powers[0])) return;
        if (p.protection)
        {
            int saved = p.protection == 1 ? amount/3 : amount/2;
            if (p.armor <= saved)
            {
                saved = p.armor;
                p.protection = 0;
            }
            p.armor -= saved;
            amount -= saved;
        }
        p.health -= amount;
        if (p.health < 0) p.health = 0;
        p.attacker = source;
        p.damage += amount;
        if (p.damage > 100) p.damage = 100;
        if (p == &players[consoleplayer]) tactile(40, 10, 40 + 2*(amount < 100 ? amount : 100));
    }
    t.health -= amount;
    if (t.health <= 0)
    {
        kill(source, t);
        return;
    }
    if (random() < t.stats.chance && !(t.flags & SKULL_FLY))
    {
        t.flags |= 64;
        animate(t, t.stats.pain);
    }
    t.reaction = 0;
    if ((!t.threshold || t.kind == 3) && source && source != t && source.kind != 3)
    {
        t.target = source;
        t.threshold = 100;
        if (t.state == &states[t.stats.spawn] && t.stats.see) animate(t, t.stats.see);
    }
}
