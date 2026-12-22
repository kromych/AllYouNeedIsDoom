// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::floors;

const int UNIT = 65536;
const int LEVEL_SPECIAL = 6;
const int STONE = 22;
const int STOP = 19;
const short TWO_SIDED = 4;
enum Result : int { MOVING, CRUSHED, PAST }
enum Motion : int
{
    LOWER, LOWEST, QUICK_DOWN, RAISE, NEAREST, TEXTURE, REPLACE,
    STEP, COPY, CRUSH, QUICK_UP, DONUT, LARGE
}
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
    Line** lines;
}
struct Line
{
    usz[2] vertices;
    int dx, dy;
    short flags, special, tag;
    short[2] sides;
    int[4] bounds;
    int slope;
    Sector* front;
    Sector* back;
}
struct Side { int[2] offsets; short top, bottom, middle; Sector* area; }
alias Tick = fn void(Floor*);
struct Floor
{
    void* prev;
    void* next;
    Tick tick;
    Motion kind;
    int crush;
    Sector* area;
    int direction, special;
    short picture;
    int dest, speed;
}

extern Sector* sectors;
extern int leveltime;
extern int* textureheight;
extern fn void add(Floor* f) @cname("P_AddThinker");
extern fn void remove(Floor* f) @cname("P_RemoveThinker");
extern fn int adjust(Sector* s, int crush) @cname("P_ChangeSector");
extern fn int tagged(Line* w, int after) @cname("P_FindSectorFromLineTag");
extern fn int ceiling(Sector* s) @cname("P_FindLowestCeilingSurrounding");
extern fn int highest(Sector* s) @cname("P_FindHighestFloorSurrounding");
extern fn int lowest(Sector* s) @cname("P_FindLowestFloorSurrounding");
extern fn int nearest(Sector* s, int h) @cname("P_FindNextHighestFloor");
extern fn Side* face(int area, int wall, int which) @cname("getSide");
extern fn int paired(int area, int wall) @cname("twoSided");
extern fn void sound(void* origin, int id) @cname("S_StartSound");
extern fn Floor* alloc(int bytes, int tag, void* owner) @cname("Z_Malloc");

fn Result move(Sector* s, int speed, int dest, int crush, int plane, int dir) @export("T_MovePlane")
{
    int* height = plane ? &s.ceiling : &s.floor;
    int old = *height;
    int next = old + dir * speed;
    bool past = dir < 0 ? next < dest : next > dest;
    *height = past ? dest : next;
    bool blocked = (bool)adjust(s, crush);
    // A rising ceiling ignores collisions until it overshoots.
    if (blocked && (past || !plane || dir < 0))
    {
        if (past || !crush || (!plane && dir < 0))
        {
            *height = old;
            adjust(s, crush);
        }
        if (!past) return CRUSHED;
    }
    return past ? PAST : MOVING;
}

fn void tick(Floor* f) @export("T_MoveFloor")
{
    Sector* s = f.area;
    Result result = move(s, f.speed, f.dest, f.crush, 0, f.direction);
    if (!(leveltime & 7)) sound(&s.origin, STONE);
    if (result != PAST) return;
    s.action = null;
    if ((f.direction == 1 && f.kind == DONUT) || (f.direction == -1 && f.kind == REPLACE))
    {
        s.special = (short)f.special;
        s.picture = f.picture;
    }
    remove(f);
    sound(&s.origin, STOP);
}

fn Floor* Sector.attach(&self)
{
    Floor* f = alloc(Floor.sizeof, LEVEL_SPECIAL, null);
    add(f);
    self.action = f;
    f.tick = &tick;
    f.area = self;
    f.direction = 1;
    return f;
}

fn int shortest(int i, int count)
{
    int height = int.max;
    for (int j = 0; j < count; j++)
    {
        if (!paired(i, j)) continue;
        for (int k = 0; k < 2; k++)
        {
            int texture = face(i, j, k).bottom;
            if (texture >= 0 && textureheight[texture] < height) height = textureheight[texture];
        }
    }
    return height;
}

fn void Floor.replacement(&self, int i)
{
    Sector* s = self.area;
    self.picture = s.picture;
    // Vanilla reads the next bound from the last sector visited.
    for (int j = 0; j < s.count; j++)
    {
        if (!paired(i, j)) continue;
        Sector* first = face(i, j, 0).area;
        s = first == self.area ? face(i, j, 1).area : first;
        if (s.floor != self.dest) continue;
        self.picture = s.picture;
        self.special = s.special;
        return;
    }
}

fn int start(Line* w, Motion kind) @export("EV_DoFloor")
{
    int added = 0;
    for (int i = tagged(w, -1); i >= 0; i = tagged(w, i))
    {
        Sector* s = &sectors[i];
        if (s.action) continue;
        Floor* f = s.attach();
        f.kind = kind;
        f.crush = 0;
        f.speed = UNIT;
        switch (kind)
        {
            case LOWER:
            case QUICK_DOWN:
                f.direction = -1;
                f.dest = highest(s);
                if (kind == QUICK_DOWN)
                {
                    f.speed *= 4;
                    if (f.dest != s.floor) f.dest += 8 * UNIT;
                }
            case LOWEST:
            case REPLACE:
                f.direction = -1;
                f.dest = lowest(s);
                if (kind == REPLACE) f.replacement(i);
            case RAISE:
            case CRUSH:
                f.dest = ceiling(s);
                if (f.dest > s.ceiling) f.dest = s.ceiling;
                if (kind == CRUSH)
                {
                    f.crush = 1;
                    f.dest -= 8 * UNIT;
                }
            case QUICK_UP:
            case NEAREST:
                f.dest = nearest(s, s.floor);
                if (kind == QUICK_UP) f.speed *= 4;
            case STEP:
            case COPY:
                f.dest = s.floor + 24 * UNIT;
                if (kind == COPY)
                {
                    s.picture = w.front.picture;
                    s.special = w.front.special;
                }
            case LARGE: f.dest = s.floor + 512 * UNIT;
            case TEXTURE: f.dest = s.floor + shortest(i, s.count);
            case DONUT: break; // set up separately by EV_DoDonut
        }
        added = 1;
    }
    return added;
}

fn Sector* Sector.next_step(&self, short picture, int step, int* height)
{
    for (int j = 0; j < self.count; j++)
    {
        Line* edge = self.lines[j];
        if (!(edge.flags & TWO_SIDED) || edge.front != self || edge.back.picture != picture) continue;
        *height += step;
        if (!edge.back.action) return edge.back;
    }
    return null;
}

fn int stairs(Line* w, int fast) @export("EV_BuildStairs")
{
    int speed = fast ? 4 * UNIT : UNIT / 4;
    int step = fast ? 16 * UNIT : 8 * UNIT;
    int added = 0;
    for (int i = tagged(w, -1); i >= 0; i = tagged(w, i))
    {
        Sector* s = &sectors[i];
        if (s.action) continue;
        added = 1;
        short picture = s.picture;
        int height = s.floor + step;
        while (s)
        {
            i = (int)(s - sectors);
            Floor* f = s.attach();
            f.speed = speed;
            f.dest = height;
            s = s.next_step(picture, step, &height);
        }
    }
    return added;
}
