// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::actors;

const int UNIT = 65536;
const int FLOOR = -2147483647-1;
const int CEILING = 2147483647;
const int LIMIT = 30 * UNIT;
const int FRICTION = 0xe800;
const int HANGING = 256;
const int NO_GRAVITY = 512;
const int NO_CLIP = 0x1000;
const int FLOATING = 0x4000;
const int MISSILE = 0x10000;
const int DROPPED = 0x20000;
const int SHADOW = 0x40000;
const int CORPSE = 0x100000;
const int IN_FLOAT = 0x200000;
const int COUNT_KILL = 0x400000;
const int COUNT_ITEM = 0x800000;
const int SKULL_FLY = 0x1000000;
const int NOT_DM = 0x2000000;

struct Point { short x, y, angle, kind, options; }
struct Sector { int floor, ceiling; short flat, sky; }
struct Line
{
    void*[2] vertices;
    int dx, dy;
    short[5] data;
    int[4] bounds;
    int slope;
    Sector* front, back;
}
struct Info
{
    int id, spawn, health, see, greeting, wait, attack, pain, chance, hurt;
    int melee, missile, death, extreme, cry, speed, radius, height, mass;
    int damage, active_sound, flags, raise;
}
alias Action = fn void(Actor*);
struct State { int sprite, frame, tics; Action action; int next, x, y; }
struct Actor
{
    Actor* prev, next;
    Action action;
    int x, y, z;
    Actor* snext, sprev;
    uint angle;
    int sprite, frame;
    Actor* bnext, bprev;
    Sector** area;
    int floor, ceiling, radius, height, mx, my, mz, valid, kind;
    Info* stats;
    int tics;
    State* state;
    int flags, health, direction, moves;
    Actor* target;
    int reaction, threshold;
    Player* player;
    int last_look;
    Point start;
    Actor* tracer;
}
struct Layer { void* state; int[3] values; }
struct Player
{
    Actor* body;
    int life;
    char[16] command;
    int view, height, delta, bob, health, armor, protection;
    int[6] powers, keys;
    int[26] inventory;
    int cheats, refire, kills, items, secrets;
    char* message;
    int damage, bonus;
    Actor* attacker;
    int extra, color, map;
    Layer[2] layers;
    int secret;
}

extern State[967] states;
extern Info[137] mobjinfo;
extern Player[4] players;
extern int[4] playeringame;
extern Point[4] playerstarts;
extern Point[10] deathmatchstarts;
extern Point* deathmatch_p;
extern int consoleplayer;
extern int gameskill;
extern int gameversion;
extern int deathmatch;
extern int netgame;
extern int nomonsters;
extern int respawnmonsters;
extern int totalkills;
extern int totalitems;
extern int leveltime;
extern int skyflatnum;
extern Line* ceilingline;
extern int[10240] finesine;
extern int attackrange;
extern Actor* linetarget;
int iquehead @export("iquehead");
int iquetail @export("iquetail");
Point[128] itemrespawnque @export("itemrespawnque");
int[128] itemrespawntime @export("itemrespawntime");
Actor dummy;

extern fn Actor* zone(int n, int tag, void* owner) @cname("Z_Malloc");
extern fn void* memset(void* p, int value, usz n);
extern fn void link(Actor* m) @cname("P_SetThingPosition");
extern fn void unlink(Actor* m) @cname("P_UnsetThingPosition");
extern fn void add(Actor* m) @cname("P_AddThinker");
extern fn void retire(Actor* m) @cname("P_RemoveThinker");
extern fn int try_move(Actor* m, int x, int y) @cname("P_TryMove");
extern fn void slide(Actor* m) @cname("P_SlideMove");
extern fn int check(Actor* m, int x, int y) @cname("P_CheckPosition");
extern fn int distance(int dx, int dy) @cname("P_AproxDistance");
extern fn Sector** subsector(int x, int y) @cname("R_PointInSubsector");
extern fn uint bearing(int x, int y, int x2, int y2) @cname("R_PointToAngle2");
extern fn int mul(int x, int y) @cname("FixedMul");
extern fn int random() @cname("P_Random");
extern fn void sound(Actor* m, int id) @cname("S_StartSound");
extern fn void silence(Actor* m) @cname("S_StopSound");
extern fn void reborn(int id) @cname("G_PlayerReborn");
extern fn void setup(Player* p) @cname("P_SetupPsprites");
extern fn void bar() @cname("ST_Start");
extern fn void hud() @cname("HU_Start");
extern fn int aim(Actor* m, uint angle, int reach) @cname("P_AimLineAttack");
extern fn void report(char* msg, int id, int x, int y) @cname("DoomErrorXYZ");

fn void install(Actor* m, State* s)
{
    m.state = s;
    m.tics = s.tics;
    m.sprite = s.sprite;
    m.frame = s.frame;
}

fn int set_state(Actor* m, int n) @export("P_SetMobjState")
{
    while (n)
    {
        State* s = &states[n];
        install(m, s);
        if (s.action) s.action(m);
        if (m.tics) return 1;
        n = s.next;
    }
    m.state = null;
    remove(m);
    return 0;
}

fn void shorten(Actor* m)
{
    m.tics -= random() & 3;
    if (m.tics < 1) m.tics = 1;
}

fn void explode(Actor* m) @export("P_ExplodeMissile")
{
    m.mx = m.my = m.mz = 0;
    set_state(m, mobjinfo[m.kind].death);
    shorten(m);
    m.flags &= ~MISSILE;
    if (m.stats.cry) sound(m, m.stats.cry);
}

fn int clamp(int v) => v < -LIMIT ? -LIMIT : v > LIMIT ? LIMIT : v;

fn void horizontal(Actor* m) @export("P_XYMovement")
{
    if (!m.mx && !m.my)
    {
        if (m.flags & SKULL_FLY)
        {
            m.flags &= ~SKULL_FLY;
            m.mz = 0;
            set_state(m, m.stats.spawn);
        }
        return;
    }
    Player* p = m.player;
    int dx = m.mx = clamp(m.mx);
    int dy = m.my = clamp(m.my);
    while (dx || dy)
    {
        int x = m.x;
        int y = m.y;
        // Only a positive component triggers the split. The two halves
        // round differently for a negative odd component.
        if (dx > LIMIT/2 || dy > LIMIT/2)
        {
            x += dx / 2;
            y += dy / 2;
            dx >>= 1;
            dy >>= 1;
        }
        else
        {
            x += dx;
            y += dy;
            dx = dy = 0;
        }
        if (try_move(m, x, y)) continue;
        if (m.player) { slide(m); }
        else if (m.flags & MISSILE)
        {
            if (ceilingline && ceilingline.back && ceilingline.back.sky == skyflatnum)
            {
                remove(m);
                return;
            }
            explode(m);
        }
        else { m.mx = m.my = 0; }
    }
    if (p && (p.cheats & 4))
    {
        m.mx = m.my = 0;
        return;
    }
    if ((m.flags & (MISSILE | SKULL_FLY)) || m.z > m.floor) return;
    if ((m.flags & CORPSE) && (m.mx > UNIT/4 || m.mx < -UNIT/4 ||
        m.my > UNIT/4 || m.my < -UNIT/4) && m.floor != (*m.area).floor) return;
    if (m.mx > -4096 && m.mx < 4096 && m.my > -4096 && m.my < 4096 &&
        (!p || (!p.command[0] && !p.command[1])))
    {
        if (p && p.body.state >= &states[150] && p.body.state < &states[154])
        {
            set_state(p.body, 149);
        }
        m.mx = m.my = 0;
    }
    else
    {
        m.mx = mul(m.mx, FRICTION);
        m.my = mul(m.my, FRICTION);
    }
}

fn void vertical(Actor* m) @export("P_ZMovement")
{
    Player* p = m.player;
    if (p && m.z < m.floor)
    {
        p.height -= m.floor - m.z;
        p.delta = (41*UNIT - p.height) >> 3;
    }
    m.z += m.mz;
    Actor* t = m.target;
    if (t && (m.flags & (FLOATING | SKULL_FLY | IN_FLOAT)) == FLOATING)
    {
        int dist = distance(m.x - t.x, m.y - t.y);
        int dz = t.z + (m.height >> 1) - m.z;
        if (dz < 0 && dist < -3*dz) { m.z -= 4*UNIT; }
        else if (dz > 0 && dist < 3*dz) { m.z += 4*UNIT; }
    }
    if (m.z <= m.floor)
    {
        bool bounce = (m.flags & SKULL_FLY) != 0;
        if (gameversion >= 6 && bounce) m.mz = -m.mz;
        if (m.mz < 0)
        {
            if (p && m.mz < -8*UNIT)
            {
                p.delta = m.mz >> 3;
                sound(m, 34);
            }
            m.mz = 0;
        }
        m.z = m.floor;
        if (gameversion < 6 && bounce) m.mz = -m.mz;
        if ((m.flags & (MISSILE | NO_CLIP)) == MISSILE)
        {
            explode(m);
            return;
        }
    }
    else if (!(m.flags & NO_GRAVITY)) { m.mz = m.mz ? m.mz - UNIT : -2*UNIT; }
    if (m.z + m.height > m.ceiling)
    {
        if (m.mz > 0) m.mz = 0;
        m.z = m.ceiling - m.height;
        if (m.flags & SKULL_FLY) m.mz = -m.mz;
        if ((m.flags & (MISSILE | NO_CLIP)) == MISSILE) explode(m);
    }
}

fn void tick(Actor* m) @export("P_MobjThinker")
{
    if (m.mx || m.my || (m.flags & SKULL_FLY))
    {
        horizontal(m);
        if (m.action == (Action)uptr::max) return;
    }
    if (m.z != m.floor || m.mz)
    {
        vertical(m);
        if (m.action == (Action)uptr::max) return;
    }
    if (m.tics != -1)
    {
        if (!--m.tics) set_state(m, m.state.next);
    }
    else if ((m.flags & COUNT_KILL) && respawnmonsters)
    {
        if (++m.moves >= 12*35 && !(leveltime & 31) && random() <= 4) nightmare(m);
    }
}

fn Actor* spawn(int x, int y, int z, int kind) @export("P_SpawnMobj")
{
    Actor* m = zone(Actor::size, 5, null);
    memset(m, 0, Actor::size);
    Info* stats = &mobjinfo[kind];
    m.kind = kind;
    m.stats = stats;
    m.x = x;
    m.y = y;
    m.radius = stats.radius;
    m.height = stats.height;
    m.flags = stats.flags;
    m.health = stats.health;
    if (gameskill != 4) m.reaction = stats.wait;
    m.last_look = random() % 4;
    install(m, &states[stats.spawn]);
    link(m);
    m.floor = (*m.area).floor;
    m.ceiling = (*m.area).ceiling;
    m.z = z == FLOOR ? m.floor : z == CEILING ? m.ceiling - m.height : z;
    m.action = &tick;
    add(m);
    return m;
}

fn void remove(Actor* m) @export("P_RemoveMobj")
{
    if ((m.flags & (1 | DROPPED)) == 1 && m.kind != 56 && m.kind != 58)
    {
        itemrespawnque[iquehead] = m.start;
        itemrespawntime[iquehead] = leveltime;
        iquehead = (iquehead+1) & 127;
        if (iquehead == iquetail) iquetail = (iquetail+1) & 127;
    }
    unlink(m);
    silence(m);
    retire(m);
}

fn int lookup(Point* at)
{
    for (int i = 0; i < 137; i++)
    {
        if (mobjinfo[i].id == at.kind) return i;
    }
    report("P_SpawnMapThing: Unknown type %i at (%i, %i)", at.kind, at.x, at.y);
    return 0;
}

fn uint facing(Point* at) => (uint)((int)at.angle / 45) * 0x20000000u;

fn Actor* place(Point* at, int kind)
{
    int z = mobjinfo[kind].flags & HANGING ? CEILING : FLOOR;
    Actor* m = spawn((int)at.x*UNIT, (int)at.y*UNIT, z, kind);
    m.start = *at;
    m.angle = facing(at);
    return m;
}

fn void nightmare(Actor* old) @export("P_NightmareRespawn")
{
    Point* at = &old.start;
    int x = (int)at.x*UNIT;
    int y = (int)at.y*UNIT;
    if (!check(old, x, y)) return;
    sound(spawn(old.x, old.y, (*old.area).floor, 39), 35);
    sound(spawn(x, y, (*subsector(x, y)).floor, 39), 35);
    Actor* m = place(at, old.kind);
    if (at.options & 8) m.flags |= 32;
    m.reaction = 18;
    remove(old);
}

fn void respawn() @export("P_RespawnSpecials")
{
    if (deathmatch != 2 || iquehead == iquetail) return;
    if (leveltime - itemrespawntime[iquetail] < 30*35) return;
    Point* at = &itemrespawnque[iquetail];
    int x = (int)at.x*UNIT;
    int y = (int)at.y*UNIT;
    sound(spawn(x, y, (*subsector(x, y)).floor, 40), 90);
    place(at, lookup(at));
    iquetail = (iquetail+1) & 127;
}

fn void join(Point* at) @export("P_SpawnPlayer")
{
    int id = (int)at.kind-1;
    if (id < 0 || id >= 4 || !playeringame[id]) return;
    Player* p = &players[id];
    if (p.life == 2) reborn(id);
    Actor* m = spawn((int)at.x*UNIT, (int)at.y*UNIT, FLOOR, 0);
    m.flags |= id << 26;
    m.angle = facing(at);
    m.player = p;
    m.health = p.health;
    p.body = m;
    p.life = p.refire = 0;
    p.message = null;
    p.damage = p.bonus = p.extra = p.color = 0;
    p.height = 41*UNIT;
    setup(p);
    if (deathmatch)
    {
        for (int i = 0; i < 6; i++) p.keys[i] = 1;
    }
    if (id == consoleplayer)
    {
        bar();
        hud();
    }
}

fn void populate(Point* at) @export("P_SpawnMapThing")
{
    int id = at.kind;
    if (id == 11)
    {
        if (deathmatch_p < &deathmatchstarts[0]+10)
        {
            *deathmatch_p = *at;
            deathmatch_p++;
        }
        return;
    }
    if (id <= 0) return;
    if (id <= 4)
    {
        playerstarts[id-1] = *at;
        if (!deathmatch) join(at);
        return;
    }
    if ((!netgame && (at.options & 16)) || gameskill < 0) return;
    int mask = gameskill <= 1 ? 1 : gameskill >= 3 ? 4 : 2;
    if (!(at.options & mask)) return;
    int kind = lookup(at);
    int flags = mobjinfo[kind].flags;
    if (deathmatch && (flags & NOT_DM)) return;
    if (nomonsters && (kind == 18 || (flags & COUNT_KILL))) return;
    Actor* m = place(at, kind);
    if (m.tics > 0) m.tics = 1 + random() % m.tics;
    if (m.flags & COUNT_KILL) totalkills++;
    if (m.flags & COUNT_ITEM) totalitems++;
    if (at.options & 8) m.flags |= 32;
}

fn int spread()
{
    int first = random();
    return first - random();
}

fn void puff(int x, int y, int z) @export("P_SpawnPuff")
{
    Actor* m = spawn(x, y, z + (spread() << 10), 37);
    m.mz = UNIT;
    shorten(m);
    if (attackrange == 64*UNIT) set_state(m, 95);
}

fn void blood(int x, int y, int z, int damage) @export("P_SpawnBlood")
{
    Actor* m = spawn(x, y, z + (spread() << 10), 38);
    m.mz = 2*UNIT;
    shorten(m);
    if (damage < 9) { set_state(m, 92); }
    else if (damage <= 12) { set_state(m, 91); }
}

fn void launch(Actor* m) @export("P_CheckMissileSpawn")
{
    shorten(m);
    m.x += m.mx >> 1;
    m.y += m.my >> 1;
    m.z += m.mz >> 1;
    if (!try_move(m, m.x, m.y)) explode(m);
}

fn Actor* subst(Actor* m) @export("P_SubstNullMobj")
{
    if (m) return m;
    dummy.x = dummy.y = dummy.z = dummy.flags = 0;
    return &dummy;
}

fn Actor* projectile(Actor* src, int kind)
{
    Actor* m = spawn(src.x, src.y, src.z + 32*UNIT, kind);
    if (m.stats.greeting) sound(m, m.stats.greeting);
    m.target = src;
    return m;
}

fn void steer(Actor* m, uint angle)
{
    m.angle = angle;
    uint i = angle >> 19;
    m.mx = mul(m.stats.speed, finesine[i+2048]);
    m.my = mul(m.stats.speed, finesine[i]);
}

fn Actor* missile(Actor* src, Actor* dest, int kind) @export("P_SpawnMissile")
{
    Actor* m = projectile(src, kind);
    uint angle = bearing(src.x, src.y, dest.x, dest.y);
    if (dest.flags & SHADOW) angle += (uint)spread() << 20;
    steer(m, angle);
    int time = distance(dest.x - src.x, dest.y - src.y) / m.stats.speed;
    m.mz = (dest.z - src.z) / (time < 1 ? 1 : time);
    launch(m);
    return m;
}

fn void fire(Actor* src, int kind) @export("P_SpawnPlayerMissile")
{
    uint angle = src.angle;
    int slope = aim(src, angle, 1024*UNIT);
    if (!linetarget)
    {
        angle += 1u << 26;
        slope = aim(src, angle, 1024*UNIT);
    }
    if (!linetarget)
    {
        angle -= 2u << 26;
        slope = aim(src, angle, 1024*UNIT);
    }
    if (!linetarget)
    {
        angle = src.angle;
        slope = 0;
    }
    Actor* m = projectile(src, kind);
    steer(m, angle);
    m.mz = mul(m.stats.speed, slope);
    launch(m);
}
