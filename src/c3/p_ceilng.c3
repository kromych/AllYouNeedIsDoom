// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::movers;

const int UNIT = 65536;
const int WAIT_TIME = 3 * 35;
const int LEVEL_SPECIAL = 6;
const int START = 18;
const int STOP = 19;
const int STONE = 22;

struct Origin { void*[3] thinker; int x, y, z; }
struct Sector
{
    int floor, ceiling;
    short picture, ceiling_pic, light, special, tag;
    int traversed;
    void* target;
    int[4] bounds;
    Origin origin;
    int valid;
    void* things;
    void* action;
    int count;
    void** lines;
}
struct Line
{
    usz[2] vertices;
    int dx, dy;
    short flags, special, tag;
    short[2] sides;
}
struct Side { int[2] offsets; short[3] textures; Sector* area; }
enum Result : int { MOVING, CRUSHED, PAST }
enum Motion : int { LOWER, RAISE, PRESS, CRUSH, FAST_CRUSH, SILENT }
enum Lift : int { CYCLE, RETURN_LIFT, CHANGE, NEAREST, EXPRESS }
enum Status : int { UP, DOWN, WAITING, STOPPED }
alias Tick = fn void(void*);
struct Thinker { void* prev; void* next; Tick tick; }
struct Ceiling
{
    Thinker node;
    Motion kind;
    Sector* area;
    int low, high, speed, crush, direction, tag, saved;
}
struct Platform
{
    Thinker node;
    Sector* area;
    int speed, low, high, wait, count;
    Status status, saved;
    int crush, tag;
    Lift kind;
}

extern int leveltime;
extern Sector* sectors;
extern Side* sides;
Ceiling*[30] ceilings @export("activeceilings");
Platform*[30] platforms @export("activeplats");
extern fn void add(Thinker* node) @cname("P_AddThinker");
extern fn void remove(Thinker* node) @cname("P_RemoveThinker");
extern fn int tagged(Line* w, int after) @cname("P_FindSectorFromLineTag");
extern fn int highest(Sector* s) @cname("P_FindHighestCeilingSurrounding");
extern fn int lowest(Sector* s) @cname("P_FindLowestFloorSurrounding");
extern fn int highest_floor(Sector* s) @cname("P_FindHighestFloorSurrounding");
extern fn int next_floor(Sector* s, int start) @cname("P_FindNextHighestFloor");
extern fn int random() @cname("P_Random");
extern fn void play(void* origin, int id) @cname("S_StartSound");
extern fn void* alloc(int bytes, int tag, void* owner) @cname("Z_Malloc");
extern fn void fail(char* fmt, ...) @cname("I_Error");
extern fn Result move(Sector* s, int speed, int dest, int crush, int plane, int dir) @cname("T_MovePlane");

fn void Sector.sound(&self, int id) => play(&self.origin, id);

fn void track(Ceiling* c) @export("P_AddActiveCeiling")
{
    for (usz i = 0; i < ceilings.len; i++)
    {
        if (ceilings[i]) continue;
        ceilings[i] = c;
        return;
    }
}

fn void untrack(Ceiling* c) @export("P_RemoveActiveCeiling")
{
    for (usz i = 0; i < ceilings.len; i++)
    {
        if (ceilings[i] != c) continue;
        c.area.action = null;
        remove(&c.node);
        ceilings[i] = null;
        return;
    }
}

fn int pause_ceilings(Line* w) @export("EV_CeilingCrushStop")
{
    int changed = 0;
    foreach (c : ceilings)
    {
        if (!c || c.tag != w.tag || !c.direction) continue;
        c.saved = c.direction;
        c.direction = 0;
        c.node.tick = null;
        changed = 1;
    }
    return changed;
}

fn void resume_ceilings(Line* w) @export("P_ActivateInStasisCeiling")
{
    foreach (c : ceilings)
    {
        if (!c || c.tag != w.tag || c.direction) continue;
        c.direction = c.saved;
        c.node.tick = (Tick)&tick_ceiling;
    }
}

fn void tick_ceiling(Ceiling* c) @export("T_MoveCeiling")
{
    if (!c.direction) return;
    bool up = c.direction > 0;
    Result result = move(c.area, c.speed, up ? c.high : c.low, up ? 0 : c.crush, 1, c.direction);
    if (!(leveltime & 7) && c.kind != SILENT) c.area.sound(STONE);
    if (result == PAST)
    {
        if (c.kind < CRUSH) return untrack(c);
        if (c.kind == SILENT) c.area.sound(STOP);
        if (!up && c.kind != FAST_CRUSH) c.speed = UNIT;
        c.direction = -c.direction;
    }
    else if (!up && result == CRUSHED && c.kind != LOWER && c.kind != FAST_CRUSH)
    {
        c.speed = UNIT / 8;
    }
}

fn int start_ceilings(Line* w, Motion kind) @export("EV_DoCeiling")
{
    bool repeats = kind >= CRUSH;
    if (repeats) resume_ceilings(w);
    int added = 0;
    for (int i = tagged(w, -1); i >= 0; i = tagged(w, i))
    {
        Sector* s = &sectors[i];
        if (s.action) continue;
        Ceiling* c = alloc(Ceiling.sizeof, LEVEL_SPECIAL, null);
        add(&c.node);
        c.node.tick = (Tick)&tick_ceiling;
        s.action = c;
        c.area = s;
        c.kind = kind;
        c.tag = s.tag;
        c.crush = (int)repeats;
        c.speed = kind == FAST_CRUSH ? 2 * UNIT : UNIT;
        if (kind == RAISE)
        {
            c.direction = 1;
            c.high = highest(s);
        }
        else
        {
            c.direction = -1;
            if (repeats) c.high = s.ceiling;
            c.low = s.floor + (kind == LOWER ? 0 : 8 * UNIT);
        }
        track(c);
        added = 1;
    }
    return added;
}

fn void track_lift(Platform* p) @export("P_AddActivePlat")
{
    for (usz i = 0; i < platforms.len; i++)
    {
        if (platforms[i]) continue;
        platforms[i] = p;
        return;
    }
    fail("P_AddActivePlat: no more plats!");
}

fn void untrack_lift(Platform* p) @export("P_RemoveActivePlat")
{
    for (usz i = 0; i < platforms.len; i++)
    {
        if (platforms[i] != p) continue;
        p.area.action = null;
        remove(&p.node);
        platforms[i] = null;
        return;
    }
    fail("P_RemoveActivePlat: can't find plat!");
}

fn void stop_lift(Line* w) @export("EV_StopPlat")
{
    foreach (p : platforms)
    {
        if (!p || p.tag != w.tag || p.status == STOPPED) continue;
        p.saved = p.status;
        p.status = STOPPED;
        p.node.tick = null;
    }
}

fn void resume_lift(int tag) @export("P_ActivateInStasis")
{
    foreach (p : platforms)
    {
        if (!p || p.tag != tag || p.status != STOPPED) continue;
        p.status = p.saved;
        p.node.tick = (Tick)&tick_lift;
    }
}

fn void tick_lift(Platform* p) @export("T_PlatRaise")
{
    Sector* s = p.area;
    switch (p.status)
    {
        case STOPPED: return;
        case WAITING:
            if (!--p.count)
            {
                p.status = s.floor == p.low ? UP : DOWN;
                s.sound(START);
            }
            return;
        case UP:
            Result result = move(s, p.speed, p.high, p.crush, 0, 1);
            if ((p.kind == CHANGE || p.kind == NEAREST) && !(leveltime & 7)) s.sound(STONE);
            if (result == CRUSHED && !p.crush)
            {
                p.count = p.wait;
                p.status = DOWN;
                s.sound(START);
            }
            if (result != PAST) return;
        case DOWN:
            if (move(s, p.speed, p.low, 0, 0, -1) != PAST) return;
    }
    bool finished = p.status == UP && p.kind != CYCLE;
    p.count = p.wait;
    p.status = WAITING;
    s.sound(STOP);
    if (finished) untrack_lift(p);
}

fn int start_lift(Line* w, Lift kind, int amount) @export("EV_DoPlat")
{
    if (kind == CYCLE) resume_lift(w.tag);
    int added = 0;
    for (int i = tagged(w, -1); i >= 0; i = tagged(w, i))
    {
        Sector* s = &sectors[i];
        if (s.action) continue;
        Platform* p = alloc(Platform.sizeof, LEVEL_SPECIAL, null);
        add(&p.node);
        p.node.tick = (Tick)&tick_lift;
        s.action = p;
        p.area = s;
        p.kind = kind;
        p.tag = w.tag;
        p.crush = 0;
        if (kind == CHANGE || kind == NEAREST)
        {
            s.picture = sides[w.sides[0]].area.picture;
            p.speed = UNIT / 2;
            p.wait = 0;
            p.status = UP;
            if (kind == NEAREST)
            {
                p.high = next_floor(s, s.floor);
                s.special = 0;
            }
            else
            {
                p.high = s.floor + amount * UNIT;
            }
            s.sound(STONE);
        }
        else
        {
            p.low = lowest(s);
            if (p.low > s.floor) p.low = s.floor;
            p.wait = WAIT_TIME;
            if (kind == CYCLE)
            {
                p.speed = UNIT;
                p.high = highest_floor(s);
                if (p.high < s.floor) p.high = s.floor;
                p.status = (Status)(random() & 1);
            }
            else
            {
                p.speed = kind == EXPRESS ? 8 * UNIT : 4 * UNIT;
                p.high = s.floor;
                p.status = DOWN;
            }
            s.sound(START);
        }
        track_lift(p);
        added = 1;
    }
    return added;
}

// Vertical doors. The trigger can refer to a platform in vanilla maps.
enum DoorKind : int { NORMAL, REOPEN, CLOSE, OPEN, DELAY, FAST_RAISE, FAST_OPEN, FAST_CLOSE }
struct Door
{
    Thinker node;
    DoorKind kind;
    Sector* area;
    int top, speed, direction, wait, count;
}
struct Inventory
{
    void* body;
    int[18] before_keys;
    int[6] keys;
    int[31] before_message;
    char* message;
}
struct Actor
{
    void*[3] thinker;
    int x, y, z;
    void*[2] links;
    uint angle;
    int sprite, frame;
    void*[2] block;
    void* area;
    int[9] motion;
    void* info;
    int tics;
    void* state;
    int[4] status;
    void* target;
    int[2] reaction;
    Inventory* player;
}

extern fn int low_ceiling(Sector* s) @cname("P_FindLowestCeilingSurrounding");
extern fn isz write(int fd, char* data, usz size);
const int OPEN_SOUND = 20;
const int CLOSE_SOUND = 21;
const int OOF = 34;
const int FAST_OPEN_SOUND = 88;
const int FAST_CLOSE_SOUND = 89;

fn Door* make_door(Sector* s, DoorKind kind, int dir)
{
    Door* d = alloc(Door.sizeof, LEVEL_SPECIAL, null);
    add(&d.node);
    s.action = d;
    d.node.tick = (Tick)&tick_door;
    d.kind = kind;
    d.area = s;
    d.speed = kind >= FAST_RAISE ? 8 * UNIT : 2 * UNIT;
    d.direction = dir;
    d.wait = 150;
    return d;
}

fn void Door.finish(&self)
{
    self.area.action = null;
    remove(&self.node);
}

fn void tick_door(Door* d) @export("T_VerticalDoor")
{
    Sector* s = d.area;
    switch (d.direction)
    {
        case 0:
            if (--d.count) return;
            switch (d.kind)
            {
                case NORMAL:
                case FAST_RAISE:
                    d.direction = -1;
                    s.sound(d.kind == NORMAL ? CLOSE_SOUND : FAST_CLOSE_SOUND);
                case REOPEN:
                    d.direction = 1;
                    s.sound(OPEN_SOUND);
                default: return;
            }
        case 2:
            if (--d.count || d.kind != DELAY) return;
            d.direction = 1;
            d.kind = NORMAL;
            s.sound(OPEN_SOUND);
        case -1:
            Result result = move(s, d.speed, s.floor, 0, 1, -1);
            if (result == PAST)
            {
                switch (d.kind)
                {
                    case FAST_RAISE:
                    case FAST_CLOSE:
                        d.finish();
                        s.sound(FAST_CLOSE_SOUND);
                    case NORMAL:
                    case CLOSE: d.finish();
                    case REOPEN:
                        d.direction = 0;
                        d.count = 30 * 35;
                    default: return;
                }
            }
            else if (result == CRUSHED && d.kind != CLOSE && d.kind != FAST_CLOSE)
            {
                d.direction = 1;
                s.sound(OPEN_SOUND);
            }
        case 1:
            if (move(s, d.speed, d.top, 0, 1, 1) != PAST) return;
            switch (d.kind)
            {
                case FAST_RAISE:
                case NORMAL:
                    d.direction = 0;
                    d.count = d.wait;
                case REOPEN:
                case FAST_OPEN:
                case OPEN: d.finish();
                default: return;
            }
        default: return;
    }
}

fn int trigger_door(Line* w, DoorKind kind) @export("EV_DoDoor")
{
    int started = 0;
    for (int i = tagged(w, -1); i >= 0; i = tagged(w, i))
    {
        Sector* s = &sectors[i];
        if (s.action) continue;
        bool closing = kind == CLOSE || kind == FAST_CLOSE || kind == REOPEN;
        Door* d = make_door(s, kind, closing ? -1 : 1);
        d.top = kind == REOPEN ? s.ceiling : low_ceiling(s) - 4 * UNIT;
        if (closing)
        {
            s.sound(kind == FAST_CLOSE ? FAST_CLOSE_SOUND : CLOSE_SOUND);
        }
        else if (d.top != s.ceiling)
        {
            s.sound(kind >= FAST_RAISE ? FAST_OPEN_SOUND : OPEN_SOUND);
        }
        started = 1;
    }
    return started;
}

fn bool has_key(Inventory* p, int color, char* message)
{
    if (!p) return false;
    if (p.keys[color] || p.keys[color + 3]) return true;
    p.message = message;
    play(null, OOF);
    return false;
}

fn int locked(Line* w, DoorKind kind, Actor* m) @export("EV_DoLockedDoor")
{
    Inventory* p = m.player;
    if (!p) return 0;
    switch (w.special)
    {
        case 99:
        case 133: if (!has_key(p, 0, "You need a blue key to activate this object")) return 0;
        case 134:
        case 135: if (!has_key(p, 2, "You need a red key to activate this object")) return 0;
        case 136:
        case 137: if (!has_key(p, 1, "You need a yellow key to activate this object")) return 0;
        default: break;
    }
    return trigger_door(w, kind);
}

fn void manual(Line* w, Actor* m) @export("EV_VerticalDoor")
{
    Inventory* p = m.player;
    switch (w.special)
    {
        case 26:
        case 32: if (!has_key(p, 0, "You need a blue key to open this door")) return;
        case 27:
        case 34: if (!has_key(p, 1, "You need a yellow key to open this door")) return;
        case 28:
        case 33: if (!has_key(p, 2, "You need a red key to open this door")) return;
        default: break;
    }
    DoorKind kind;
    switch (w.special)
    {
        case 31..34: kind = OPEN;
        case 117: kind = FAST_RAISE;
        case 118: kind = FAST_OPEN;
        default: kind = NORMAL;
    }
    Sector* s = sides[w.sides[1]].area;
    bool once = kind == OPEN || kind == FAST_OPEN;
    if (s.action && !once)
    {
        Door* old = s.action;
        if (old.direction == -1)
        {
            old.direction = 1;
        }
        else if (p)
        {
            if (old.node.tick == (Tick)&tick_lift)
            {
                Platform* lift = s.action;
                lift.wait = -1;
            }
            else
            {
                if (old.node.tick != (Tick)&tick_door)
                {
                    const WARNING = "EV_VerticalDoor: Tried to close something that wasn't a door.\n";
                    write(2, WARNING, WARNING.len);
                }
                old.direction = -1;
            }
        }
        return;
    }
    s.sound(kind >= FAST_RAISE ? FAST_OPEN_SOUND : OPEN_SOUND);
    Door* d = make_door(s, kind, 1);
    if (once) w.special = 0;
    d.top = low_ceiling(s) - 4 * UNIT;
}

fn void close_later(Sector* s) @export("P_SpawnDoorCloseIn30")
{
    Door* d = make_door(s, NORMAL, 0);
    s.special = 0;
    d.count = 30 * 35;
}

fn void open_later(Sector* s, int index) @export("P_SpawnDoorRaiseIn5Mins")
{
    Door* d = make_door(s, DELAY, 2);
    s.special = 0;
    d.top = low_ceiling(s) - 4 * UNIT;
    d.count = 5 * 60 * 35;
}
