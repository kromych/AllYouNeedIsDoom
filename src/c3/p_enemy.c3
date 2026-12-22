// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::enemies;

const int UNIT = 65536;
const int FLOATING = 0x4000;
const int SHADOW = 0x40000;
const int CORPSE = 0x100000;
const int IN_FLOAT = 0x200000;
const int SKULL_FLY = 0x1000000;
struct Point { short x, y, angle, kind, options; }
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

extern Info[137] mobjinfo;
extern Player[4] players;
extern int[4] playeringame;
extern int gameskill;
extern int gameversion;
extern int netgame;
extern int[10240] finesine;
extern fn void link(Actor* m) @cname("P_SetThingPosition");
extern fn void unlink(Actor* m) @cname("P_UnsetThingPosition");
extern fn int try_move(Actor* m, int x, int y) @cname("P_TryMove");
extern fn int check(Actor* m, int x, int y) @cname("P_CheckPosition");
extern fn int distance(int dx, int dy) @cname("P_AproxDistance");
extern fn uint bearing(int x, int y, int x2, int y2) @cname("R_PointToAngle2");
extern fn int mul(int x, int y) @cname("FixedMul");
extern fn int random() @cname("P_Random");
extern fn void sound(Actor* m, int id) @cname("S_StartSound");
extern fn int aim(Actor* m, uint angle, int reach) @cname("P_AimLineAttack");
struct Line
{
    void*[2] vertices;
    int dx, dy;
    short flags, special, tag;
    short[2] faces;
    int[4] bounds;
    int slope;
    Sector* front, back;
    int valid;
    void* data;
}
struct Side { int dx, dy; short top, bottom, middle; Sector* area; }
extern fn void fail(char* s, ...) @cname("I_Error");
extern fn int door(Line* w, int kind) @cname("EV_DoDoor");
extern fn int floor(Line* w, int kind) @cname("EV_DoFloor");
extern fn void leave() @cname("G_ExitLevel");
extern fn void hurt(Actor* m, Actor* cause, Actor* source, int amount) @cname("P_DamageMobj");

struct Origin { void*[3] thinker; int x, y, z; }
struct Sector
{
    int[2] heights;
    short[5] data;
    int heard;
    Actor* target;
    int[4] bounds;
    Origin origin;
    int valid;
    void* things;
    void* action;
    int count;
    Line** walls;
}
struct Node { Node* prev, next; Action action; }
alias Visitor = fn int(Actor*);
extern Node thinkercap;
extern int gametic;
extern int gamemode;
extern int gameepisode;
extern int gamemap;
extern int fastparm;
extern int validcount;
extern int openrange;
extern int tmfloorz;
extern int floatok;
extern int numspechit;
extern Line*[20] spechit;
extern int bmaporgx;
extern int bmaporgy;
extern Side* sides;
extern fn void opening(Line* w) @cname("P_LineOpening");
extern fn int sees(Actor* m, Actor* t) @cname("P_CheckSight");
extern fn int activate(Actor* m, Line* w, int from) @cname("P_UseSpecialLine");
extern fn int visit(int x, int y, Visitor f) @cname("P_BlockThingsIterator");
extern fn void tick(Actor* m) @cname("P_MobjThinker");
extern fn int change(Actor* m, int state) @cname("P_SetMobjState");
extern fn void shoot(Actor* m, uint a, int reach, int slope, int damage) @cname("P_LineAttack");
extern fn Actor* missile(Actor* m, Actor* t, int kind) @cname("P_SpawnMissile");
extern fn Actor* spawn(int x, int y, int z, int kind) @cname("P_SpawnMobj");
extern fn void remove(Actor* m) @cname("P_RemoveMobj");
extern fn void puff(int x, int y, int z) @cname("P_SpawnPuff");
extern fn void blast(Actor* m, Actor* source, int amount) @cname("P_RadiusAttack");
extern fn Actor* subst(Actor* m) @cname("P_SubstNullMobj");
extern fn int teleport(Actor* m, int x, int y) @cname("P_TeleportMove");
extern fn void refire(Player* p, void* layer) @cname("A_ReFire");
extern fn int abs(int n);

const int NONE = 8;
const int REACH = 2048*UNIT;
const int VILE = 3;
const int REVENANT = 5;
const int BARON = 15;
const int SKULL = 18;
const int SPIDER = 19;
const int CYBER = 21;
const uint QUARTER = 0x40000000;
const uint HALF = 0x80000000;
int[8] xs = {UNIT,47000,0,-47000,-UNIT,-47000,0,47000};
int[8] ys = {0,47000,UNIT,47000,0,-47000,-UNIT,-47000};
Actor* source;

fn void spread(Sector* s, int blocks) @export("P_RecursiveSound")
{
    if (s.valid == validcount && s.heard <= blocks+1) return;
    s.valid = validcount;
    s.heard = blocks+1;
    s.target = source;
    for (int i = 0; i < s.count; i++)
    {
        Line* w = s.walls[i];
        if (!(w.flags & 4)) continue;
        opening(w);
        if (openrange <= 0) continue;
        Sector* other = sides[w.faces[0]].area;
        if (other == s) other = sides[w.faces[1]].area;
        if (!(w.flags & 64)) { spread(other, blocks); }
        else if (!blocks) { spread(other, 1); }
    }
}

fn void alert(Actor* t, Actor* emitter) @export("P_NoiseAlert")
{
    source = t;
    validcount++;
    spread(*emitter.area, 0);
}

fn int close(Actor* m) @export("P_CheckMeleeRange")
{
    Actor* t = m.target;
    if (!t || distance(t.x-m.x, t.y-m.y) >= 44*UNIT+t.stats.radius) return 0;
    return sees(m, t);
}

fn int can_fire(Actor* m) @export("P_CheckMissileRange")
{
    Actor* t = m.target;
    if (!sees(m, t)) return 0;
    if (m.flags & 64)
    {
        m.flags &= ~64;
        return 1;
    }
    if (m.reaction) return 0;
    int d = distance(m.x-t.x, m.y-t.y) - 64*UNIT;
    if (!m.stats.melee) d -= 128*UNIT;
    d >>= 16;
    switch (m.kind)
    {
        case VILE: if (d > 896) return 0;
        case REVENANT:
            if (d < 196) return 0;
            d >>= 1;
        case SPIDER:
        case CYBER:
        case SKULL: d >>= 1;
        default: break;
    }
    int limit = m.kind == CYBER ? 160 : 200;
    return random() >= (d > limit ? limit : d) ? 1 : 0;
}

fn int advance(Actor* m) @export("P_Move")
{
    int dir = m.direction;
    if (dir == NONE) return 0;
    if ((uint)dir >= 8) fail("Weird actor->movedir!");
    int speed = m.stats.speed;
    if (try_move(m, m.x+speed*xs[dir], m.y+speed*ys[dir]))
    {
        m.flags &= ~IN_FLOAT;
        if (!(m.flags & FLOATING)) m.z = m.floor;
        return 1;
    }
    if ((m.flags & FLOATING) && floatok)
    {
        m.z += m.z < tmfloorz ? 4*UNIT : -4*UNIT;
        m.flags |= IN_FLOAT;
        return 1;
    }
    if (numspechit <= 0) return 0;
    m.direction = NONE;
    int opened = 0;
    while (numspechit > 0)
    {
        numspechit--;
        if (activate(m, spechit[numspechit], 0)) opened = 1;
    }
    numspechit = -1;
    return opened;
}

fn int walk(Actor* m) @export("P_TryWalk")
{
    if (!advance(m)) return 0;
    m.moves = random() & 15;
    return 1;
}

fn bool attempt(Actor* m, int dir, int avoid)
{
    if (dir == NONE || dir == avoid) return false;
    m.direction = dir;
    return walk(m) != 0;
}

fn void steer(Actor* m) @export("P_NewChaseDir")
{
    if (!m.target) fail("P_NewChaseDir: called with no target");
    int old = m.direction;
    int back = old == NONE ? NONE : old ^ 4;
    int dx = m.target.x - m.x;
    int dy = m.target.y - m.y;
    int x = dx > 10*UNIT ? 0 : (dx < -10*UNIT ? 4 : NONE);
    int y = dy > 10*UNIT ? 2 : (dy < -10*UNIT ? 6 : NONE);
    if (x != NONE && y != NONE)
    {
        int diagonal = x == 0 && y == 6 ? 7 : (x+y)/2;
        if (attempt(m, diagonal, back)) return;
    }
    if (random() > 200 || abs(dy) > abs(dx))
    {
        int tmp = x;
        x = y;
        y = tmp;
    }
    if (attempt(m, x, back) || attempt(m, y, back) || attempt(m, old, NONE)) return;
    int mask = random() & 1 ? 0 : 7;
    for (int i = 0; i < 8; i++)
    {
        if (attempt(m, i ^ mask, back)) return;
    }
    if (!attempt(m, back, NONE)) m.direction = NONE;
}

fn bool visible(Actor* m, Actor* t, int around)
{
    if (!sees(m, t)) return false;
    if (around) return true;
    uint angle = bearing(m.x, m.y, t.x, t.y) - m.angle;
    return angle <= QUARTER || angle >= 0xc0000000 || distance(t.x-m.x, t.y-m.y) <= 64*UNIT;
}

fn int scan(Actor* m, int around) @export("P_LookForPlayers")
{
    int stop = (m.last_look-1) & 3;
    int seen = 0;
    for (int n = 0; n < 12; n++)
    {
        int i = m.last_look;
        if (playeringame[i])
        {
            if (seen == 2 || i == stop) return 0;
            seen++;
            Player* p = &players[i];
            if (p.health > 0 && visible(m, p.body, around))
            {
                m.target = p.body;
                return 1;
            }
        }
        m.last_look = (i+1) & 3;
    }
    return 0;
}

fn void voice(Actor* m, int id, int base)
{
    if (!id) return;
    if (id >= base && id < base+3) { id = base + random()%3; }
    else if (id >= base+3 && id < base+5) { id = base+3 + random()%2; }
    sound(m.kind == CYBER || m.kind == SPIDER ? null : m, id);
}

fn void look(Actor* m) @export("A_Look")
{
    m.threshold = 0;
    Actor* t = (*m.area).target;
    bool heard = false;
    if (t && (t.flags & 4))
    {
        m.target = t;
        heard = !(m.flags & 32) || sees(m, t);
    }
    if (!heard && !scan(m, 0)) return;
    voice(m, m.stats.greeting, 36);
    change(m, m.stats.see);
}

fn void chase(Actor* m) @export("A_Chase")
{
    if (m.reaction) m.reaction--;
    if (m.threshold) m.threshold = !m.target || m.target.health <= 0 ? 0 : m.threshold-1;
    if (m.direction < 8)
    {
        m.angle &= 0xe0000000;
        int turn = (int)(m.angle-((uint)m.direction << 29));
        if (turn > 0) { m.angle -= QUARTER/2; }
        else if (turn < 0) { m.angle += QUARTER/2; }
    }
    if (!m.target || !(m.target.flags & 4))
    {
        if (!scan(m, 1)) change(m, m.stats.spawn);
        return;
    }
    if (m.flags & 128)
    {
        m.flags &= ~128;
        if (gameskill != 4 && !fastparm) steer(m);
        return;
    }
    if (m.stats.melee && close(m))
    {
        if (m.stats.attack) sound(m, m.stats.attack);
        change(m, m.stats.melee);
        return;
    }
    if (m.stats.missile && (gameskill >= 4 || fastparm || !m.moves) && can_fire(m))
    {
        change(m, m.stats.missile);
        m.flags |= 128;
        return;
    }
    if (netgame && !m.threshold && !sees(m, m.target) && scan(m, 1)) return;
    m.moves--;
    if (m.moves < 0 || !advance(m)) steer(m);
    if (m.stats.active_sound && random() < 3) sound(m, m.stats.active_sound);
}

fn int jitter()
{
    int first = random();
    return first-random();
}

fn void face(Actor* m) @export("A_FaceTarget")
{
    Actor* t = m.target;
    if (!t) return;
    m.flags &= ~32;
    m.angle = bearing(m.x, m.y, t.x, t.y);
    if (t.flags & SHADOW) m.angle += (uint)jitter() << 21;
}

fn void fire_gun(Actor* m, int shots, bool pistol)
{
    if (!m.target) return;
    if (!pistol) sound(m, 2);
    face(m);
    uint base = m.angle;
    int slope = aim(m, base, REACH);
    if (pistol) sound(m, 1);
    for (int i = 0; i < shots; i++)
    {
        uint angle = base + ((uint)jitter() << 20);
        shoot(m, angle, REACH, slope, (random()%5+1)*3);
    }
}
fn void pistol(Actor* m) @export("A_PosAttack") { fire_gun(m, 1, true); }
fn void shotgun(Actor* m) @export("A_SPosAttack") { fire_gun(m, 3, false); }
fn void chaingun(Actor* m) @export("A_CPosAttack") { fire_gun(m, 1, false); }

fn void repeat(Actor* m, int limit)
{
    face(m);
    if (random() < limit) return;
    if (!m.target || m.target.health <= 0 || !sees(m, m.target)) change(m, m.stats.see);
}
fn void again(Actor* m) @export("A_CPosRefire") { repeat(m, 40); }
fn void spider_again(Actor* m) @export("A_SpidRefire") { repeat(m, 10); }

fn void strike(Actor* m, int projectile, int die, int scale, int cue)
{
    if (!m.target) return;
    if (projectile != 16) face(m);
    if (die && close(m))
    {
        if (cue) sound(m, cue);
        hurt(m.target, m, m, (random()%die+1)*scale);
    }
    else if (projectile) { missile(m, m.target, projectile); }
}
fn void plasma(Actor* m) @export("A_BspiAttack") { strike(m, 36, 0, 0, 0); }
fn void imp(Actor* m) @export("A_TroopAttack") { strike(m, 31, 8, 3, 55); }
fn void bite(Actor* m) @export("A_SargAttack") { strike(m, 0, 10, 4, 0); }
fn void head(Actor* m) @export("A_HeadAttack") { strike(m, 32, 6, 10, 0); }
fn void rocket(Actor* m) @export("A_CyberAttack") { strike(m, 33, 0, 0, 0); }
fn void baron(Actor* m) @export("A_BruisAttack") { strike(m, 16, 8, 10, 55); }
fn void punch(Actor* m) @export("A_SkelFist") { strike(m, 0, 10, 6, 53); }
fn void swing(Actor* m) @export("A_SkelWhoosh")
{
    if (!m.target) return;
    face(m);
    sound(m, 56);
}

fn void launch(Actor* m) @export("A_SkelMissile")
{
    if (!m.target) return;
    face(m);
    m.z += 16*UNIT;
    Actor* shot = missile(m, m.target, 6);
    m.z -= 16*UNIT;
    shot.x += shot.mx;
    shot.y += shot.my;
    shot.tracer = m.target;
}

fn void fly(Actor* m, int speed)
{
    uint i = m.angle >> 19;
    m.mx = mul(speed, finesine[i+2048]);
    m.my = mul(speed, finesine[i]);
}

fn int flight(Actor* m, Actor* t, int speed)
{
    int n = distance(t.x-m.x, t.y-m.y)/speed;
    return n < 1 ? 1 : n;
}

fn void shorten(Actor* m, int mask)
{
    m.tics -= random() & mask;
    if (m.tics < 1) m.tics = 1;
}

fn void track(Actor* m) @export("A_Tracer")
{
    if (gametic & 3) return;
    puff(m.x, m.y, m.z);
    Actor* smoke = spawn(m.x-m.mx, m.y-m.my, m.z, 7);
    smoke.mz = UNIT;
    shorten(smoke, 3);
    Actor* t = m.tracer;
    if (!t || t.health <= 0) return;
    uint exact = bearing(m.x, m.y, t.x, t.y);
    if (exact-m.angle > HALF)
    {
        m.angle -= 0xc000000;
        if (exact-m.angle < HALF) m.angle = exact;
    }
    else if (exact != m.angle)
    {
        m.angle += 0xc000000;
        if (exact-m.angle > HALF) m.angle = exact;
    }
    fly(m, m.stats.speed);
    int slope = (t.z+40*UNIT-m.z)/flight(m, t, m.stats.speed);
    m.mz += slope < m.mz ? -UNIT/8 : UNIT/8;
}

Actor* corpse;
int next_x;
int next_y;

fn int raiseable(Actor* m) @export("PIT_VileCheck")
{
    if (!(m.flags & CORPSE) || m.tics != -1 || !m.stats.raise) return 1;
    int reach = m.stats.radius+mobjinfo[VILE].radius;
    if (abs(m.x-next_x) > reach || abs(m.y-next_y) > reach) return 1;
    corpse = m;
    m.mx = 0;
    m.my = 0;
    m.height <<= 2;
    int fits = check(m, m.x, m.y);
    m.height >>= 2;
    return fits ? 0 : 1;
}

fn void revive(Actor* m, Actor* body)
{
    Actor* old = m.target;
    m.target = body;
    face(m);
    m.target = old;
    change(m, 266);
    sound(body, 31);
    Info* stats = body.stats;
    change(body, stats.raise);
    body.height <<= 2;
    body.flags = stats.flags;
    body.health = stats.health;
    body.target = null;
}

fn void vile_chase(Actor* m) @export("A_VileChase")
{
    if (m.direction != NONE)
    {
        next_x = m.x + m.stats.speed*xs[m.direction];
        next_y = m.y + m.stats.speed*ys[m.direction];
        int x = next_x-bmaporgx;
        int y = next_y-bmaporgy;
        for (int i = (x-64*UNIT)>>23; i <= ((x+64*UNIT)>>23); i++)
        {
            for (int j = (y-64*UNIT)>>23; j <= ((y+64*UNIT)>>23); j++)
            {
                if (!visit(i, j, &raiseable))
                {
                    revive(m, corpse);
                    return;
                }
            }
        }
    }
    chase(m);
}

fn void fire(Actor* m) @export("A_Fire")
{
    Actor* t = m.tracer;
    if (!t || !sees(subst(m.target), t)) return;
    uint i = t.angle >> 19;
    unlink(m);
    m.x = t.x + mul(24*UNIT, finesine[i+2048]);
    m.y = t.y + mul(24*UNIT, finesine[i]);
    m.z = t.z;
    link(m);
}
fn void start(Actor* m) @export("A_VileStart") { sound(m, 54); }
fn void ignite(Actor* m) @export("A_StartFire") { sound(m, 92); fire(m); }
fn void crackle(Actor* m) @export("A_FireCrackle") { sound(m, 91); fire(m); }
fn void kindle(Actor* m) @export("A_VileTarget")
{
    Actor* t = m.target;
    if (!t) return;
    face(m);
    // Preserve the original x,x spawn before repositioning the flame.
    Actor* f = spawn(t.x, t.x, t.z, 4);
    m.tracer = f;
    f.target = m;
    f.tracer = t;
    fire(f);
}

fn void burn(Actor* m) @export("A_VileAttack")
{
    Actor* t = m.target;
    if (!t) return;
    face(m);
    if (!sees(m, t)) return;
    sound(m, 82);
    hurt(t, m, m, 20);
    t.mz = 1000*UNIT/t.stats.mass;
    Actor* f = m.tracer;
    if (!f) return;
    uint i = m.angle >> 19;
    f.x = t.x - mul(24*UNIT, finesine[i+2048]);
    f.y = t.y - mul(24*UNIT, finesine[i]);
    blast(f, m, 70);
}

fn void fireball(Actor* m, Actor* t, int offset)
{
    Actor* shot = missile(m, t, 9);
    if (!offset) return;
    shot.angle += (uint)offset << 26;
    fly(shot, shot.stats.speed);
}
fn void volley(Actor* m, int turn, int left, int right)
{
    face(m);
    m.angle += (uint)turn << 26;
    Actor* t = subst(m.target);
    fireball(m, t, left);
    fireball(m, t, right);
}
fn void raise(Actor* m) @export("A_FatRaise") { face(m); sound(m, 99); }
fn void first(Actor* m) @export("A_FatAttack1") { volley(m, 2, 0, 2); }
fn void second(Actor* m) @export("A_FatAttack2") { volley(m, -2, 0, -4); }
fn void third(Actor* m) @export("A_FatAttack3") { volley(m, 0, -1, 1); }

fn void charge(Actor* m) @export("A_SkullAttack")
{
    Actor* t = m.target;
    if (!t) return;
    m.flags |= SKULL_FLY;
    sound(m, m.stats.attack);
    face(m);
    fly(m, 20*UNIT);
    m.mz = (t.z+(t.height>>1)-m.z)/flight(m, t, 20*UNIT);
}

fn void skull(Actor* m, uint angle) @export("A_PainShootSkull")
{
    int count = 0;
    for (Node* n = thinkercap.next; n != &thinkercap; n = n.next)
    {
        if (n.action == &tick && ((Actor*)n).kind == SKULL) count++;
    }
    if (count > 20) return;
    int d = 4*UNIT+3*(m.stats.radius+mobjinfo[SKULL].radius)/2;
    uint i = angle >> 19;
    int x = m.x+mul(d, finesine[i+2048]);
    int y = m.y+mul(d, finesine[i]);
    Actor* s = spawn(x, y, m.z+8*UNIT, SKULL);
    if (!try_move(s, x, y))
    {
        hurt(s, m, m, 10000);
        return;
    }
    s.target = m.target;
    charge(s);
}

fn void spit_skull(Actor* m) @export("A_PainAttack")
{
    if (!m.target) return;
    face(m);
    skull(m, m.angle);
}
fn void release(Actor* m) @export("A_PainDie")
{
    fall(m);
    skull(m, m.angle+QUARTER);
    skull(m, m.angle+HALF);
    skull(m, m.angle-QUARTER);
}
fn void scream(Actor* m) @export("A_Scream") { voice(m, m.stats.cry, 59); }
fn void splat(Actor* m) @export("A_XScream") { sound(m, 31); }
fn void pain(Actor* m) @export("A_Pain") { if (m.stats.hurt) sound(m, m.stats.hurt); }
fn void fall(Actor* m) @export("A_Fall") { m.flags &= ~2; }
fn void explode(Actor* m) @export("A_Explode") { blast(m, m.target, 128); }

fn bool last(Actor* m)
{
    for (Node* n = thinkercap.next; n != &thinkercap; n = n.next)
    {
        if (n.action != &tick) continue;
        Actor* other = (Actor*)n;
        if (other != m && other.kind == m.kind && other.health > 0) return false;
    }
    return true;
}

fn void keen(Actor* m) @export("A_KeenDie")
{
    fall(m);
    Line w;
    w.tag = 666;
    if (last(m)) door(&w, 3);
}

fn bool end_boss(int kind)
{
    if (gamemode == 2) return gamemap == 7 && (kind == 8 || kind == 20);
    if (gameversion < 6) return gamemap == 8 && (kind != BARON || gameepisode == 1);
    switch (gameepisode)
    {
        case 1: return gamemap == 8 && kind == BARON;
        case 2: return gamemap == 8 && kind == CYBER;
        case 3: return gamemap == 8 && kind == SPIDER;
        case 4: return (gamemap == 6 && kind == CYBER) || (gamemap == 8 && kind == SPIDER);
        default: return gamemap == 8;
    }
}

fn void boss(Actor* m) @export("A_BossDeath")
{
    if (!end_boss(m.kind)) return;
    bool alive = false;
    for (int i = 0; i < 4; i++)
    {
        if (playeringame[i] && players[i].health > 0) alive = true;
    }
    if (!alive || !last(m)) return;
    Line w;
    w.tag = 666;
    if (gamemode == 2 && m.kind == 20)
    {
        w.tag = 667;
        floor(&w, 5);
    }
    else if (gamemode == 2 || gameepisode == 1 || (gameepisode == 4 && gamemap == 8))
    {
        floor(&w, 1);
    }
    else if (gameepisode == 4 && gamemap == 6) { door(&w, 6); }
    else { leave(); }
}

fn void hoof(Actor* m) @export("A_Hoof") { sound(m, 84); chase(m); }
fn void metal(Actor* m) @export("A_Metal") { sound(m, 85); chase(m); }
fn void small_step(Actor* m) @export("A_BabyMetal") { sound(m, 79); chase(m); }
fn void open_gun(Player* p, void* layer) @export("A_OpenShotgun2") { sound(p.body, 5); }
fn void load_gun(Player* p, void* layer) @export("A_LoadShotgun2") { sound(p.body, 7); }
fn void shut_gun(Player* p, void* layer) @export("A_CloseShotgun2")
{
    sound(p.body, 6);
    refire(p, layer);
}

Actor*[32] spots;
int count;
int current;
bool easy;

fn void awake(Actor* m) @export("A_BrainAwake")
{
    count = 0;
    current = 0;
    for (Node* n = thinkercap.next; n != &thinkercap && count < 32; n = n.next)
    {
        if (n.action != &tick) continue;
        Actor* t = (Actor*)n;
        if (t.kind == 27) spots[count++] = t;
    }
    sound(null, 96);
}
fn void brain_pain(Actor* m) @export("A_BrainPain") { sound(null, 97); }
fn void brain_die(Actor* m) @export("A_BrainDie") { leave(); }

fn void burst(int x, int y)
{
    Actor* part = spawn(x, y, 128+random()*2*UNIT, 33);
    part.mz = random()*512;
    change(part, 799);
    shorten(part, 7);
}
fn void finale(Actor* m) @export("A_BrainScream")
{
    for (int x = -196; x < 320; x += 8) burst(m.x+x*UNIT, m.y-320*UNIT);
    sound(null, 98);
}
fn void debris(Actor* m) @export("A_BrainExplode") { burst(m.x+jitter()*2048, m.y); }

fn void spit(Actor* m) @export("A_BrainSpit")
{
    easy = !easy;
    if ((gameskill <= 1 && !easy) || !count) return;
    Actor* t = spots[current];
    current = (current+1)%count;
    Actor* cube = missile(m, t, 28);
    cube.target = t;
    if (cube.my) cube.reaction = (t.y-m.y)/cube.my/cube.state.tics;
    sound(null, 94);
}

fn int reinforcement(int r)
{
    if (r < 50) return 11;
    if (r < 90) return 12;
    if (r < 120) return 13;
    if (r < 130) return 22;
    if (r < 160) return 14;
    if (r < 162) return VILE;
    if (r < 172) return REVENANT;
    if (r < 192) return 20;
    if (r < 222) return 8;
    if (r < 246) return 17;
    return BARON;
}
fn void cube_sound(Actor* m) @export("A_SpawnSound") { sound(m, 95); arrive(m); }
fn void arrive(Actor* m) @export("A_SpawnFly")
{
    if (--m.reaction) return;
    Actor* t = subst(m.target);
    sound(spawn(t.x, t.y, t.z, 29), 35);
    Actor* a = spawn(t.x, t.y, t.z, reinforcement(random()));
    if (scan(a, 1)) change(a, a.stats.see);
    teleport(a, a.x, a.y);
    remove(m);
}
fn void player_cry(Actor* m) @export("A_PlayerScream")
{
    sound(m, gamemode == 2 && m.health < -50 ? 58 : 57);
}
