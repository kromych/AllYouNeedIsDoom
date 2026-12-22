// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::map;

const int UNIT = 65536;
const int STEP = 24 * UNIT;
const int MARGIN = 32 * UNIT;
const int BLOCK_SHIFT = 23;
const int FINE_SHIFT = 19;
const uint HALF_TURN = 0x80000000;

const int SPECIAL = 1;
const int SOLID = 2;
const int SHOOTABLE = 4;
const int DROPOFF = 0x400;
const int PICKUP = 0x800;
const int NOCLIP = 0x1000;
const int FLOATING = 0x4000;
const int TELEPORT = 0x8000;
const int MISSILE = 0x10000;
const int DROPPED = 0x20000;
const int NOBLOOD = 0x80000;
const int SKULLFLY = 0x1000000;
const int PLAYER = 0;
const int BRUISER = 15;
const int KNIGHT = 17;
const int SPIDER = 19;
const int CYBORG = 21;
const int BLOOD = 38;
const int GIBS = 895;
const int NOWAY = 81;
const short TWO_SIDED = 4;

struct Box { int top, bottom, left, right; }

// Sector, Info and Thing are pointer views. Line needs the full layout
// because its position in the array is the number used by line specials.
struct Origin { void*[3] thinker; int x, y, z; }
struct Sector
{
    int floor, ceiling;
    short floor_pic, ceiling_pic, light, special, tag;
    int sound_traversed;
    void* sound_target;
    Box blocks;
    Origin origin;
    int valid;
    void* things;
    void* action;
    int count;
    Line** lines;
}

struct Line
{
    void*[2] vertices;
    int dx, dy;
    short flags, special, tag;
    short[2] sides;
    Box bounds;
    int slope;
    Sector* front;
    Sector* back;
    int valid;
    void* special_data;
}

struct Info
{
    int number, spawn;
    int[17] states_and_sounds;
    int damage;
}

struct Thing
{
    void*[3] thinker;
    int x, y, z;
    void*[2] sector_links;
    uint angle;
    int sprite, frame;
    void*[2] block_links;
    Sector** subsector;
    int floor_z, ceiling_z, radius, height, mx, my, mz, valid, kind;
    Info* info;
    int tics;
    void* state;
    int flags, health, direction, move_count;
    Thing* target;
    int reaction, threshold;
    View* player;
}

union Object { Thing* thing; Line* line; }
struct Hit { int frac, is_line; Object object; }
struct Ray { int x, y, dx, dy; }

alias ThingVisitor = fn int(Thing*);
alias LineVisitor = fn int(Line*);
alias Traverser = fn int(Hit*);

extern fn int things(int x, int y, ThingVisitor visit) @cname("P_BlockThingsIterator");
extern fn int walls(int x, int y, LineVisitor visit) @cname("P_BlockLinesIterator");
extern fn int traverse(int x, int y, int x2, int y2, int flags, Traverser visit) @cname("P_PathTraverse");
extern fn Sector** subsector(int x, int y) @cname("R_PointInSubsector");
extern fn int side(int x, int y, Line* line) @cname("P_PointOnLineSide");
extern fn int box_side(Box* box, Line* line) @cname("P_BoxOnLineSide");
extern fn void opening(Line* line) @cname("P_LineOpening");
extern fn void unlink_thing(Thing* m) @cname("P_UnsetThingPosition");
extern fn void link_thing(Thing* m) @cname("P_SetThingPosition");
extern fn int set_state(Thing* m, int state) @cname("P_SetMobjState");
extern fn void damage(Thing* m, Thing* inflictor, Thing* origin, int amount) @cname("P_DamageMobj");
extern fn void touch(Thing* other, Thing* m) @cname("P_TouchSpecialThing");
extern fn void cross(int index, int from, Thing* m) @cname("P_CrossSpecialLine");
extern fn void shoot_special(Thing* m, Line* line) @cname("P_ShootSpecialLine");
extern fn int activate(Thing* m, Line* line, int from) @cname("P_UseSpecialLine");
extern fn void puff(int x, int y, int z) @cname("P_SpawnPuff");
extern fn void blood(int x, int y, int z, int amount) @cname("P_SpawnBlood");
extern fn Thing* spawn(int x, int y, int z, int kind) @cname("P_SpawnMobj");
extern fn void remove_thing(Thing* m) @cname("P_RemoveMobj");
extern fn Thing* substitute(Thing* m) @cname("P_SubstNullMobj");
extern fn int visible(Thing* a, Thing* b) @cname("P_CheckSight");
extern fn void sound(Thing* m, int id) @cname("S_StartSound");
extern fn int random() @cname("P_Random");
extern fn uint angle(int x, int y, int x2, int y2) @cname("R_PointToAngle2");
extern fn int distance(int x, int y) @cname("P_AproxDistance");
extern fn int mul(int x, int y) @cname("FixedMul");
extern fn int divide(int x, int y) @cname("FixedDiv");
extern fn int parameter(char* name, int n) @cname("M_CheckParmWithArgs");
extern fn int parse(char* value, int* result) @cname("M_StrToInt");
extern char** myargv;

extern int gamemap;
extern int leveltime;
extern int bmaporgx;
extern int bmaporgy;
extern int validcount;
extern int opentop;
extern int openbottom;
extern int openrange;
extern int lowfloor;
extern int topslope;
extern int bottomslope;
extern int skyflatnum;
extern int* finecosine;
extern int[10240] finesine;
extern Ray trace;
extern Line* lines;

int tmfloorz @export("tmfloorz");
int tmceilingz @export("tmceilingz");
int floatok @export("floatok");
Line* ceilingline @export("ceilingline");
Line*[20] spechit @export("spechit");
int numspechit @export("numspechit");

struct Move
{
    Thing* mover;
    Box bounds;
    int x, y, flags, drop;
}

Move move;
int crush, nofit;

fn int magnitude(int n) => n < 0 ? -n : n;
fn int smaller(int a, int b) => a < b ? a : b;
fn int larger(int a, int b) => a > b ? a : b;
fn int block_x(int x) => (x - bmaporgx) >> BLOCK_SHIFT;
fn int block_y(int y) => (y - bmaporgy) >> BLOCK_SHIFT;

fn void begin_move(Thing* m, int x, int y)
{
    Box bounds = { y + m.radius, y - m.radius, x - m.radius, x + m.radius };
    Sector* area = *subsector(x, y);
    move = { m, bounds, x, y, m.flags, area.floor };
    ceilingline = null;
    tmfloorz = area.floor;
    tmceilingz = area.ceiling;
    validcount++;
    numspechit = 0;
}

fn void place(Thing* m, int x, int y)
{
    unlink_thing(m);
    m.floor_z = tmfloorz;
    m.ceiling_z = tmceilingz;
    m.x = x;
    m.y = y;
    link_thing(m);
}

fn bool scan(ThingVisitor visit)
{
    int right = block_x(move.bounds.right + MARGIN);
    int bottom = block_y(move.bounds.bottom - MARGIN);
    int top = block_y(move.bounds.top + MARGIN);
    for (int x = block_x(move.bounds.left - MARGIN); x <= right; x++)
    {
        for (int y = bottom; y <= top; y++)
        {
            if (!things(x, y, visit)) return false;
        }
    }
    return true;
}

fn bool overlaps(Thing* other)
{
    int reach = other.radius + move.mover.radius;
    return other != move.mover && magnitude(other.x - move.x) < reach &&
        magnitude(other.y - move.y) < reach;
}

fn int stomp(Thing* other)
{
    if (!(other.flags & SHOOTABLE) || !overlaps(other)) return 1;
    if (!move.mover.player && gamemap != 30) return 0;
    damage(other, move.mover, move.mover, 10000);
    return 1;
}

fn int teleport(Thing* m, int x, int y) @export("P_TeleportMove")
{
    begin_move(m, x, y);
    if (!scan(&stomp)) return 0;
    place(m, x, y);
    return 1;
}

// Emulate the six DOS words after the original eight special-line slots.
fn void overrun(Line* line)
{
    static int magic;
    if (!magic)
    {
        int p = parameter("-spechit", 1);
        if (p > 0) { parse(myargv[p+1], &magic); }
        else { magic = 0x01c09c98; }
    }
    int address = magic + (int)(line - lines) * 62;
    switch (numspechit)
    {
        case 9: move.bounds.top = address;
        case 10: move.bounds.bottom = address;
        case 11: move.bounds.left = address;
        case 12: move.bounds.right = address;
        case 13: crush = address;
        case 14: nofit = address;
        default: break;
    }
}

fn int check_wall(Line* w)
{
    Box b = move.bounds;
    if (b.right <= w.bounds.left || b.left >= w.bounds.right ||
        b.top <= w.bounds.bottom || b.bottom >= w.bounds.top ||
        box_side(&move.bounds, w) != -1) return 1;
    if (!w.back) return 0;
    if (!(move.mover.flags & MISSILE))
    {
        if (w.flags & 1) return 0;
        if (!move.mover.player && (w.flags & 2)) return 0;
    }
    opening(w);
    if (opentop < tmceilingz)
    {
        tmceilingz = opentop;
        ceilingline = w;
    }
    tmfloorz = larger(tmfloorz, openbottom);
    move.drop = smaller(move.drop, lowfloor);
    if (w.special)
    {
        spechit[numspechit++] = w;
        if (numspechit > 8) overrun(w);
    }
    return 1;
}

fn bool same_species(int a, int b) =>
    a == b || (a == BRUISER && b == KNIGHT) || (a == KNIGHT && b == BRUISER);

fn int check_thing(Thing* other)
{
    if (!(other.flags & (SOLID | SPECIAL | SHOOTABLE)) || !overlaps(other)) return 1;
    Thing* m = move.mover;
    if (m.flags & SKULLFLY)
    {
        damage(other, m, m, (1 + random() % 8) * m.info.damage);
        m.flags &= ~SKULLFLY;
        m.mx = m.my = m.mz = 0;
        set_state(m, m.info.spawn);
        return 0;
    }
    bool solid = (other.flags & SOLID) != 0;
    if (m.flags & MISSILE)
    {
        if (m.z > other.z + other.height || m.z + m.height < other.z) return 1;
        if (m.target == other) return 1;
        if (m.target && other.kind != PLAYER && same_species(m.target.kind, other.kind)) return 0;
        if (other.flags & SHOOTABLE)
        {
            damage(other, m, m.target, (1 + random() % 8) * m.info.damage);
            return 0;
        }
    }
    else if ((other.flags & SPECIAL) && (move.flags & PICKUP))
    {
        touch(other, m);
    }
    return solid ? 0 : 1;
}

fn int check(Thing* m, int x, int y) @export("P_CheckPosition")
{
    begin_move(m, x, y);
    if (move.flags & NOCLIP) return 1;
    if (!scan(&check_thing)) return 0;
    int right = block_x(move.bounds.right);
    int bottom = block_y(move.bounds.bottom);
    int top = block_y(move.bounds.top);
    for (int bx = block_x(move.bounds.left); bx <= right; bx++)
    {
        for (int by = bottom; by <= top; by++)
        {
            if (!walls(bx, by, &check_wall)) return 0;
        }
    }
    return 1;
}

fn int try_move(Thing* m, int x, int y) @export("P_TryMove")
{
    floatok = 0;
    if (!check(m, x, y)) return 0;
    if (!(m.flags & NOCLIP))
    {
        if (tmceilingz - tmfloorz < m.height) return 0;
        floatok = 1;
        if (!(m.flags & TELEPORT) && (tmceilingz - m.z < m.height || tmfloorz - m.z > STEP)) return 0;
        if (!(m.flags & (DROPOFF | FLOATING)) && tmfloorz - move.drop > STEP) return 0;
    }
    int old_x = m.x;
    int old_y = m.y;
    place(m, x, y);
    if (!(m.flags & (TELEPORT | NOCLIP)))
    {
        while (numspechit--)
        {
            Line* w = spechit[numspechit];
            int before = side(old_x, old_y, w);
            if (before != side(m.x, m.y, w) && w.special) cross((int)(w - lines), before, m);
        }
    }
    return 1;
}

fn int clip(Thing* m) @export("P_ThingHeightClip")
{
    bool on_floor = m.z == m.floor_z;
    check(m, m.x, m.y);
    m.floor_z = tmfloorz;
    m.ceiling_z = tmceilingz;
    if (on_floor) { m.z = m.floor_z; }
    else if (m.z + m.height > m.ceiling_z) { m.z = m.ceiling_z - m.height; }
    return m.ceiling_z - m.floor_z >= m.height ? 1 : 0;
}

// Three corner traces select the first wall in the way of a sliding player.
struct Slide
{
    Thing* actor;
    Line* wall;
    int nearest;
}
Slide slide;

fn int slide_hit(Hit* hit)
{
    Line* w = hit.object.line;
    Thing* m = slide.actor;
    if (!(w.flags & TWO_SIDED))
    {
        if (side(m.x, m.y, w)) return 1;
    }
    else
    {
        opening(w);
        if (openrange >= m.height && opentop - m.z >= m.height && openbottom - m.z <= STEP) return 1;
    }
    if (hit.frac < slide.nearest)
    {
        slide.nearest = hit.frac;
        slide.wall = w;
    }
    return 0;
}

fn void probe(int x, int y)
{
    traverse(x, y, x + slide.actor.mx, y + slide.actor.my, 1, &slide_hit);
}

fn void project(Thing* m, Line* w, int dx, int dy)
{
    if (w.slope == 0)
    {
        m.mx = dx;
        m.my = 0;
        return;
    }
    if (w.slope == 1)
    {
        m.mx = 0;
        m.my = dy;
        return;
    }
    uint along = angle(0, 0, w.dx, w.dy);
    if (side(m.x, m.y, w) == 1) along += HALF_TURN;
    uint delta = angle(0, 0, dx, dy) - along;
    if (delta > HALF_TURN) delta += HALF_TURN;
    int length = mul(distance(dx, dy), finecosine[delta >> FINE_SHIFT]);
    m.mx = mul(length, finecosine[along >> FINE_SHIFT]);
    m.my = mul(length, finesine[along >> FINE_SHIFT]);
}

fn void slide_move(Thing* m) @export("P_SlideMove")
{
    slide.actor = m;
    for (int attempt = 0; attempt < 2; attempt++)
    {
        int rx = m.mx > 0 ? m.radius : -m.radius;
        int ry = m.my > 0 ? m.radius : -m.radius;
        slide.nearest = UNIT + 1;
        probe(m.x + rx, m.y + ry);
        probe(m.x - rx, m.y + ry);
        probe(m.x + rx, m.y - ry);
        if (slide.nearest == UNIT + 1) break;

        int advance = slide.nearest - 0x800;
        if (advance > 0 && !try_move(m, m.x + mul(m.mx, advance), m.y + mul(m.my, advance))) break;
        int rest = smaller(UNIT, UNIT - slide.nearest);
        if (rest <= 0) return;
        project(m, slide.wall, mul(m.mx, rest), mul(m.my, rest));
        if (try_move(m, m.x + m.mx, m.y + m.my)) return;
    }
    if (!try_move(m, m.x, m.y + m.my)) try_move(m, m.x + m.mx, m.y);
}

Thing* linetarget @export("linetarget");
int attackrange @export("attackrange");

struct Shot
{
    Thing* shooter;
    int z, slope, power;
}
Shot shot;

fn bool floor_changes(Line* w) => !w.back || w.front.floor != w.back.floor;
fn bool ceiling_changes(Line* w) => !w.back || w.front.ceiling != w.back.ceiling;

fn int aim_hit(Hit* hit)
{
    int dist = mul(attackrange, hit.frac);
    if (hit.is_line)
    {
        Line* w = hit.object.line;
        if (!(w.flags & TWO_SIDED)) return 0;
        opening(w);
        if (openbottom >= opentop) return 0;
        if (floor_changes(w)) bottomslope = larger(bottomslope, divide(openbottom - shot.z, dist));
        if (ceiling_changes(w)) topslope = smaller(topslope, divide(opentop - shot.z, dist));
        return topslope > bottomslope ? 1 : 0;
    }

    Thing* m = hit.object.thing;
    if (m == shot.shooter || !(m.flags & SHOOTABLE)) return 1;
    int top = divide(m.z + m.height - shot.z, dist);
    if (top < bottomslope) return 1;
    int bottom = divide(m.z - shot.z, dist);
    if (bottom > topslope) return 1;
    shot.slope = (smaller(top, topslope) + larger(bottom, bottomslope)) / 2;
    linetarget = m;
    return 0;
}

fn bool passes(Line* w, int dist)
{
    if (!(w.flags & TWO_SIDED)) return false;
    opening(w);
    if (floor_changes(w) && divide(openbottom - shot.z, dist) > shot.slope) return false;
    if (ceiling_changes(w) && divide(opentop - shot.z, dist) < shot.slope) return false;
    return true;
}

fn int shoot_hit(Hit* hit)
{
    int dist = mul(attackrange, hit.frac);
    if (hit.is_line)
    {
        Line* w = hit.object.line;
        if (w.special) shoot_special(shot.shooter, w);
        if (passes(w, dist)) return 1;
    }
    else
    {
        Thing* m = hit.object.thing;
        if (m == shot.shooter || !(m.flags & SHOOTABLE)) return 1;
        if (divide(m.z + m.height - shot.z, dist) < shot.slope) return 1;
        if (divide(m.z - shot.z, dist) > shot.slope) return 1;
    }

    // Draw the impact a little closer to the shooter than the actual hit.
    int setback = hit.is_line ? 4 : 10;
    int frac = hit.frac - divide(setback * UNIT, attackrange);
    int x = trace.x + mul(trace.dx, frac);
    int y = trace.y + mul(trace.dy, frac);
    int z = shot.z + mul(shot.slope, mul(frac, attackrange));
    if (hit.is_line)
    {
        Line* w = hit.object.line;
        if (w.front.ceiling_pic == skyflatnum)
        {
            if (z > w.front.ceiling) return 0;
            if (w.back && w.back.ceiling_pic == skyflatnum) return 0;
        }
        puff(x, y, z);
    }
    else
    {
        Thing* m = hit.object.thing;
        if (m.flags & NOBLOOD) { puff(x, y, z); }
        else { blood(x, y, z, shot.power); }
        if (shot.power) damage(m, shot.shooter, shot.shooter, shot.power);
    }
    return 0;
}

fn void fire(Thing* m, uint direction, int reach, Traverser visit)
{
    uint a = direction >> FINE_SHIFT;
    shot.shooter = m;
    shot.z = m.z + (m.height >> 1) + 8 * UNIT;
    attackrange = reach;
    int x = m.x + (reach >> 16) * finecosine[a];
    int y = m.y + (reach >> 16) * finesine[a];
    traverse(m.x, m.y, x, y, 3, visit);
}

fn int aim(Thing* m, uint direction, int reach) @export("P_AimLineAttack")
{
    topslope = 100 * UNIT / 160;
    bottomslope = -topslope;
    linetarget = null;
    fire(substitute(m), direction, reach, &aim_hit);
    return linetarget ? shot.slope : 0;
}

fn void shoot(Thing* m, uint direction, int reach, int slope, int amount) @export("P_LineAttack")
{
    shot.slope = slope;
    shot.power = amount;
    fire(m, direction, reach, &shoot_hit);
}

Thing* user;

fn int use_hit(Hit* hit)
{
    Line* w = hit.object.line;
    if (!w.special)
    {
        opening(w);
        if (openrange > 0) return 1;
        sound(user, NOWAY);
    }
    else
    {
        activate(user, w, side(user.x, user.y, w));
    }
    return 0;
}

fn void use_lines(Thing** player) @export("P_UseLines")
{
    user = *player;
    uint a = user.angle >> FINE_SHIFT;
    traverse(user.x, user.y, user.x + 64 * finecosine[a], user.y + 64 * finesine[a], 1, &use_hit);
}

struct Blast
{
    Thing* spot;
    Thing* owner;
    int power;
}
Blast blast;

fn int blast_hit(Thing* m)
{
    if (!(m.flags & SHOOTABLE) || m.kind == CYBORG || m.kind == SPIDER) return 1;
    int d = larger(magnitude(m.x - blast.spot.x), magnitude(m.y - blast.spot.y));
    int dist = larger(0, (d - m.radius) >> 16);
    if (dist < blast.power && visible(m, blast.spot)) damage(m, blast.spot, blast.owner, blast.power - dist);
    return 1;
}

fn void explode(Thing* spot, Thing* owner, int amount) @export("P_RadiusAttack")
{
    blast = { spot, owner, amount };
    int reach = amount << 16;
    int left = block_x(spot.x - reach);
    int right = block_x(spot.x + reach);
    int top = block_y(spot.y + reach);
    for (int y = block_y(spot.y - reach); y <= top; y++)
    {
        for (int x = left; x <= right; x++) things(x, y, &blast_hit);
    }
}

fn int scatter()
{
    int first = random();
    return (first - random()) << 12;
}

fn int change_hit(Thing* m)
{
    if (clip(m)) return 1;
    if (m.health <= 0)
    {
        set_state(m, GIBS);
        m.flags &= ~SOLID;
        m.height = m.radius = 0;
    }
    else if (m.flags & DROPPED)
    {
        remove_thing(m);
    }
    else if (m.flags & SHOOTABLE)
    {
        nofit = 1;
        if (crush && !(leveltime & 3))
        {
            damage(m, null, null, 10);
            Thing* spray = spawn(m.x, m.y, m.z + m.height / 2, BLOOD);
            spray.mx = scatter();
            spray.my = scatter();
        }
    }
    return 1;
}

fn int change(Sector* area, int crunch) @export("P_ChangeSector")
{
    nofit = 0;
    crush = crunch;
    for (int x = area.blocks.left; x <= area.blocks.right; x++)
    {
        for (int y = area.blocks.bottom; y <= area.blocks.top; y++)
        {
            things(x, y, &change_hit);
        }
    }
    return nofit;
}

// p_telept. Try only the first matching destination, even if blocked.
struct Command
{
    ichar forward, side;
    short turn;
    char chat, buttons, check, buttons2;
    int inventory;
    char look, item;
}
struct View
{
    Thing* actor;
    int state;
    Command cmd;
    int z, height, delta, bob, health, armor, protection;
    int[6] powers;
    int[6] keys;
    int backpack;
    int[4] frags;
    int ready, pending;
    int[9] owned;
    int[4] ammo;
    int[4] limits;
    int attack, used, cheats, refire, kills, items, secrets;
    char* message;
    int damage, bonus;
    Thing* attacker;
    int extra, light;
}
alias Action = fn void(Thing*);
struct Node { Node* prev; Node* next; Action action; }
extern Node thinkercap;
extern Sector* sectors;
extern int gameversion;
extern fn void tick_actor(Thing* m) @cname("P_MobjThinker");
extern fn int tagged(Line* line, int after) @cname("P_FindSectorFromLineTag");

const int FINAL = 7;
const int DESTINATION = 41;
const int FOG = 39;
const int TELEPORT_SOUND = 35;

fn void fog(int x, int y, int z)
{
    sound(spawn(x, y, z, FOG), TELEPORT_SOUND);
}

fn int Thing.arrive(&self, Thing* dest)
{
    int x = self.x;
    int y = self.y;
    int z = self.z;
    if (!teleport(self, dest.x, dest.y)) return 0;
    if (gameversion != FINAL) self.z = self.floor_z;
    if (self.player) self.player.z = self.z + self.player.height;
    fog(x, y, z);
    uint a = dest.angle >> FINE_SHIFT;
    fog(dest.x + 20 * finecosine[a], dest.y + 20 * finesine[a], self.z);
    if (self.player) self.reaction = 18;
    self.angle = dest.angle;
    self.mx = self.my = self.mz = 0;
    return 1;
}

fn int cross_teleporter(Line* w, int from, Thing* m) @export("EV_Teleport")
{
    if ((m.flags & MISSILE) || from == 1) return 0;
    for (int i = tagged(w, -1); i >= 0; i = tagged(w, i))
    {
        for (Node* t = thinkercap.next; t != &thinkercap; t = t.next)
        {
            if (t.action != &tick_actor) continue;
            Thing* dest = (Thing*)t;
            if (dest.kind == DESTINATION && *dest.subsector == &sectors[i])
            {
                return m.arrive(dest);
            }
        }
    }
    return 0;
}

// Player commands, view motion and power timers.
struct Animation
{
    int sprite, frame, tics;
    void* action;
    int next, arg1, arg2;
}
extern Animation[967] states;
extern int gamemode;
extern fn void animate(View* p) @cname("P_MovePsprites");
extern fn void special_floor(View* p) @cname("P_PlayerInSpecialSector");
int onground @export("onground");

const int EYE = 41 * UNIT;
const uint QUARTER_TURN = 0x40000000;
const uint FIVE_DEGREES = QUARTER_TURN / 18;
const int IDLE = 149;
const int RUN = 150;
const int JUST_ATTACKED = 128;
const int SHADOW = 0x40000;
const int USE = 2;
const int CHANGE = 4;

fn void thrust(View* p, uint dir, int amount) @export("P_Thrust")
{
    uint a = dir >> FINE_SHIFT;
    p.actor.mx += mul(amount, finecosine[a]);
    p.actor.my += mul(amount, finesine[a]);
}

fn void calc_height(View* p) @export("P_CalcHeight")
{
    Thing* m = p.actor;
    int speed = mul(m.mx, m.mx) + mul(m.my, m.my);
    p.bob = smaller(speed >> 2, 16 * UNIT);
    if ((p.cheats & 4) || !onground)
    {
        p.z = m.z + p.height;
        return;
    }
    int swing = mul(p.bob / 2, finesine[(409 * leveltime) & 8191]);
    if (!p.state)
    {
        p.height += p.delta;
        if (p.height > EYE)
        {
            p.height = EYE;
            p.delta = 0;
        }
        if (p.height < EYE / 2)
        {
            p.height = EYE / 2;
            if (p.delta <= 0) p.delta = 1;
        }
        if (p.delta)
        {
            p.delta += UNIT / 4;
            if (!p.delta) p.delta = 1;
        }
    }
    p.z = smaller(m.z + p.height + swing, m.ceiling_z - 4 * UNIT);
}

fn void move_player(View* p) @export("P_MovePlayer")
{
    Thing* m = p.actor;
    m.angle += (uint)p.cmd.turn << 16;
    onground = (int)(m.z <= m.floor_z);
    if (onground)
    {
        if (p.cmd.forward) thrust(p, m.angle, p.cmd.forward * 2048);
        if (p.cmd.side) thrust(p, m.angle - QUARTER_TURN, p.cmd.side * 2048);
    }
    if ((p.cmd.forward || p.cmd.side) && m.state == &states[IDLE]) set_state(m, RUN);
}

fn void death(View* p) @export("P_DeathThink")
{
    animate(p);
    Thing* m = p.actor;
    p.height = larger(6 * UNIT, p.height - UNIT);
    p.delta = 0;
    onground = (int)(m.z <= m.floor_z);
    calc_height(p);
    bool fade = true;
    Thing* enemy = p.attacker;
    if (enemy && enemy != m)
    {
        uint facing = angle(m.x, m.y, enemy.x, enemy.y);
        uint delta = facing - m.angle;
        if (delta < FIVE_DEGREES || delta > 0u - FIVE_DEGREES)
        {
            m.angle = facing;
        }
        else
        {
            fade = false;
            m.angle += delta < HALF_TURN ? FIVE_DEGREES : 0u - FIVE_DEGREES;
        }
    }
    if (fade && p.damage) p.damage--;
    if (p.cmd.buttons & USE) p.state = 2;
}

const int FIST = 0;
const int SHOTGUN = 2;
const int PLASMA = 5;
const int BFG = 6;
const int SAW = 7;
const int DOUBLE_GUN = 8;

fn void View.select_weapon(&self)
{
    int w = (self.cmd.buttons >> 3) & 7;
    if (w == FIST && self.owned[SAW] && !(self.ready == SAW && self.powers[1])) w = SAW;
    if (gamemode == 2 && w == SHOTGUN && self.owned[DOUBLE_GUN] && self.ready != DOUBLE_GUN)
    {
        w = DOUBLE_GUN;
    }
    if (gamemode == 0 && (w == PLASMA || w == BFG)) return;
    if (self.owned[w] && self.ready != w) self.pending = w;
}

fn void View.fade_powers(&self)
{
    if (self.powers[1]) self.powers[1]++;
    if (self.powers[0]) self.powers[0]--;
    if (self.powers[2] && !--self.powers[2]) self.actor.flags &= ~SHADOW;
    if (self.powers[5]) self.powers[5]--;
    if (self.powers[3]) self.powers[3]--;
    if (self.damage) self.damage--;
    if (self.bonus) self.bonus--;

    int remaining = self.powers[0] ? self.powers[0] : self.powers[5];
    self.light = 0;
    if (remaining > 128 || (remaining & 8)) self.light = self.powers[0] ? 32 : 1;
}

fn void think_player(View* p) @export("P_PlayerThink")
{
    Thing* m = p.actor;
    if (p.cheats & 1) { m.flags |= NOCLIP; }
    else { m.flags &= ~NOCLIP; }
    if (m.flags & JUST_ATTACKED)
    {
        p.cmd.turn = 0;
        p.cmd.forward = 100;
        p.cmd.side = 0;
        m.flags &= ~JUST_ATTACKED;
    }
    if (p.state == 1) return death(p);
    if (m.reaction) { m.reaction--; }
    else { move_player(p); }
    calc_height(p);
    if ((*m.subsector).special) special_floor(p);
    if (p.cmd.buttons & 128) p.cmd.buttons = 0;
    if (p.cmd.buttons & CHANGE) p.select_weapon();
    if (p.cmd.buttons & USE)
    {
        if (!p.used)
        {
            use_lines(&p.actor);
            p.used = 1;
        }
    }
    else
    {
        p.used = 0;
    }
    animate(p);
    p.fade_powers();
}
