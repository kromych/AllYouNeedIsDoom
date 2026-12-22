// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::paths;

const int UNIT = 65536;
const int BLOCK_SHIFT = 23;
const int NO_SECTOR = 8;
const int NO_BLOCKMAP = 16;
const int INFINITY = 0x7fffffff;

struct Vertex { int x, y; }
struct Box { int top, bottom, left, right; }
struct Ray { int x, y, dx, dy; }
struct Origin { void*[3] thinker; int x, y, z; }
struct Sector
{
    int floor, ceiling;
    short[5] data;
    int heard;
    void* target;
    int[4] bounds;
    Origin origin;
    int valid;
    Actor* things;
}
struct Line
{
    Vertex* a;
    Vertex* b;
    int dx, dy;
    short flags, special, tag;
    short[2] sides;
    Box bounds;
    int slope;
    Sector* front;
    Sector* back;
    int valid;
    void* data;
}
struct Actor
{
    void*[3] thinker;
    int x, y, z;
    Actor* snext;
    Actor* sprev;
    uint angle;
    int sprite, frame;
    Actor* bnext;
    Actor* bprev;
    Sector** leaf;
    int floor, ceiling, radius;
    int height;
    int[5] motion;
    void* info;
    int tics;
    void* state;
    int flags;
}
struct Hit { int fraction, wall; void* object; }
alias LineVisitor = fn int(Line*);
alias ActorVisitor = fn int(Actor*);
alias Traverser = fn int(Hit*);

extern fn int mul(int x, int y) @cname("FixedMul");
extern fn int divide(int x, int y) @cname("FixedDiv");
extern fn Sector** leaf(int x, int y) @cname("R_PointInSubsector");
extern int bmaporgx;
extern int bmaporgy;
extern int bmapwidth;
extern int bmapheight;
extern Actor** blocklinks;
extern short* blockmap;
extern short* blockmaplump;
extern Line* lines;
extern int validcount;
extern int bulletslope;
extern short[20] playerstarts;

int opentop @export("opentop");
int openbottom @export("openbottom");
int lowfloor @export("lowfloor");
int openrange @export("openrange");
Ray trace @export("trace");
Hit[189] intercepts @export("intercepts");
Hit* intercept_p @export("intercept_p");
int earlyout @export("earlyout");
int ptflags @export("ptflags");

fn int abs(int n) => n < 0 ? -n : n;

fn int distance(int dx, int dy) @export("P_AproxDistance")
{
    int x = abs(dx);
    int y = abs(dy);
    return x + y - ((x < y ? x : y) >> 1);
}

fn void make_ray(Line* w, Ray* d) @export("P_MakeDivline")
{
    *d = { w.a.x, w.a.y, w.dx, w.dy };
}

fn int classify(int x, int y, Ray* d, bool partition)
{
    if (!d.dx) return (int)(x <= d.x ? d.dy > 0 : d.dy < 0);
    if (!d.dy) return (int)(y <= d.y ? d.dx < 0 : d.dx > 0);

    int a = x - d.x;
    int b = y - d.y;
    if (!partition) return (int)(mul(b, d.dx >> 16) >= mul(d.dy >> 16, a));
    if ((d.dy ^ d.dx ^ a ^ b) < 0) return (int)((d.dy ^ a) < 0);
    return (int)(mul(b >> 8, d.dx >> 8) >= mul(d.dy >> 8, a >> 8));
}

fn int side(int x, int y, Line* w) @export("P_PointOnLineSide")
{
    Ray d;
    make_ray(w, &d);
    return classify(x, y, &d, false);
}

fn int partition_side(int x, int y, Ray* d) @export("P_PointOnDivlineSide") =>
    classify(x, y, d, true);

fn int box_side(Box* b, Line* w) @export("P_BoxOnLineSide")
{
    int first, last;
    switch (w.slope)
    {
        case 0:
            first = (int)(b.top > w.a.y) ^ (int)(w.dx < 0);
            last = (int)(b.bottom > w.a.y) ^ (int)(w.dx < 0);
        case 1:
            first = (int)(b.right < w.a.x) ^ (int)(w.dy < 0);
            last = (int)(b.left < w.a.x) ^ (int)(w.dy < 0);
        case 2:
            first = side(b.left, b.top, w);
            last = side(b.right, b.bottom, w);
        case 3:
            first = side(b.right, b.top, w);
            last = side(b.left, b.bottom, w);
        default: return 0;
    }
    return first == last ? first : -1;
}

fn int fraction(Ray* path, Ray* edge) @export("P_InterceptVector")
{
    int den = mul(edge.dy >> 8, path.dx) - mul(edge.dx >> 8, path.dy);
    if (!den) return 0;
    int num = mul((edge.x - path.x) >> 8, edge.dy) + mul((path.y - edge.y) >> 8, edge.dx);
    return divide(num, den);
}

fn void opening(Line* w) @export("P_LineOpening")
{
    if (w.sides[1] == -1)
    {
        openrange = 0;
        return;
    }
    Sector* a = w.front;
    Sector* b = w.back;
    opentop = a.ceiling < b.ceiling ? a.ceiling : b.ceiling;
    openbottom = a.floor > b.floor ? a.floor : b.floor;
    lowfloor = a.floor < b.floor ? a.floor : b.floor;
    openrange = opentop - openbottom;
}

fn int block(int x, int y)
{
    if (x < 0 || y < 0 || x >= bmapwidth || y >= bmapheight) return -1;
    return y * bmapwidth + x;
}

fn int location(Actor* a) =>
    block((a.x-bmaporgx) >> BLOCK_SHIFT, (a.y-bmaporgy) >> BLOCK_SHIFT);

fn void unlink_actor(Actor* a) @export("P_UnsetThingPosition")
{
    if (!(a.flags & NO_SECTOR))
    {
        if (a.snext) a.snext.sprev = a.sprev;
        if (a.sprev) { a.sprev.snext = a.snext; }
        else { (*a.leaf).things = a.snext; }
    }
    if (!(a.flags & NO_BLOCKMAP))
    {
        if (a.bnext) a.bnext.bprev = a.bprev;
        if (a.bprev) { a.bprev.bnext = a.bnext; }
        else
        {
            int i = location(a);
            if (i >= 0) blocklinks[i] = a.bnext;
        }
    }
}

fn void link_actor(Actor* a) @export("P_SetThingPosition")
{
    a.leaf = leaf(a.x, a.y);
    if (!(a.flags & NO_SECTOR))
    {
        Sector* s = *a.leaf;
        a.sprev = null;
        a.snext = s.things;
        if (a.snext) a.snext.sprev = a;
        s.things = a;
    }
    if (!(a.flags & NO_BLOCKMAP))
    {
        int i = location(a);
        a.bprev = null;
        a.bnext = null;
        if (i < 0) return;
        a.bnext = blocklinks[i];
        if (a.bnext) a.bnext.bprev = a;
        blocklinks[i] = a;
    }
}

fn int walls(int x, int y, LineVisitor visit) @export("P_BlockLinesIterator")
{
    int i = block(x, y);
    if (i < 0) return 1;
    for (int j = blockmap[i]; blockmaplump[j] != -1; j++)
    {
        Line* w = &lines[blockmaplump[j]];
        if (w.valid == validcount) continue;
        w.valid = validcount;
        if (!visit(w)) return 0;
    }
    return 1;
}

fn int actors(int x, int y, ActorVisitor visit) @export("P_BlockThingsIterator")
{
    int i = block(x, y);
    if (i < 0) return 1;
    for (Actor* a = blocklinks[i]; a; a = a.bnext)
    {
        if (!visit(a)) return 0;
    }
    return 1;
}

// The original DOS layout used three words per intercept.
fn void legacy_word(int pos, int value)
{
    switch (pos)
    {
        case 3: lowfloor = value;
        case 4: openbottom = value;
        case 5: opentop = value;
        case 6: openrange = value;
        case 40: bulletslope = value;
        case 44..53:
            int i = (pos - 44) * 2;
            playerstarts[i] = (short)value;
            playerstarts[i+1] = (short)(value >> 16);
        case 55: bmapwidth = value;
        case 57: bmaporgx = value;
        case 58: bmaporgy = value;
        case 60: bmapheight = value;
        default: break;
    }
}

fn int count() => (int)(intercept_p - &intercepts[0]);

fn int record(int frac, int wall, void* object)
{
    if (frac < 0) return 1;
    int i = count();
    if (i >= intercepts.len) return 0;
    *intercept_p = { frac, wall, object };
    if (i > 128)
    {
        int pos = (i-129)*3;
        legacy_word(pos, frac);
        legacy_word(pos+1, wall);
        legacy_word(pos+2, (int)(usz)object);
    }
    intercept_p++;
    return 1;
}

fn int add_wall(Line* w) @export("PIT_AddLineIntercepts")
{
    int a, b;
    if (trace.dx > 16*UNIT || trace.dx < -16*UNIT || trace.dy > 16*UNIT || trace.dy < -16*UNIT)
    {
        a = partition_side(w.a.x, w.a.y, &trace);
        b = partition_side(w.b.x, w.b.y, &trace);
    }
    else
    {
        a = side(trace.x, trace.y, w);
        b = side(trace.x + trace.dx, trace.y + trace.dy, w);
    }
    if (a == b) return 1;
    Ray edge;
    make_ray(w, &edge);
    int frac = fraction(&trace, &edge);
    if (earlyout && frac >= 0 && frac < UNIT && !w.back) return 0;
    return record(frac, 1, w);
}

fn int add_actor(Actor* a) @export("PIT_AddThingIntercepts")
{
    int r = a.radius;
    int h = (trace.dx ^ trace.dy) > 0 ? r : -r;
    Ray edge = { a.x-r, a.y+h, 2*r, -2*h };
    if (partition_side(edge.x, edge.y, &trace) == partition_side(a.x+r, a.y-h, &trace))
    {
        return 1;
    }
    return record(fraction(&trace, &edge), 0, a);
}

fn int walk(Traverser visit, int limit) @export("P_TraverseIntercepts")
{
    int n = count();
    for (int left = n; left > 0; left--)
    {
        int best = INFINITY;
        Hit* chosen = null;
        for (int i = 0; i < n; i++)
        {
            if (intercepts[i].fraction >= best) continue;
            best = intercepts[i].fraction;
            chosen = &intercepts[i];
        }
        if (!chosen || best > limit) return 1;
        if (!visit(chosen)) return 0;
        chosen.fraction = INFINITY;
    }
    return 1;
}

struct Axis { int step, crossing, delta; }

fn Axis crossings(int x, int y, int end, int dy)
{
    int first = x >> BLOCK_SHIFT;
    int last = end >> BLOCK_SHIFT;
    int partial = UNIT;
    int step = 0;
    int delta = 256*UNIT;
    if (first != last)
    {
        partial = (x >> 7) & (UNIT-1);
        step = last > first ? 1 : -1;
        if (step == 1) partial = UNIT - partial;
        delta = divide(dy, abs(end-x));
    }
    return { step, (y >> 7) + mul(partial, delta), delta };
}

fn int traverse(int x, int y, int x2, int y2, int flags, Traverser visit) @export("P_PathTraverse")
{
    earlyout = flags & 4;
    validcount++;
    intercept_p = &intercepts[0];
    if (((x-bmaporgx) & (128*UNIT-1)) == 0) x += UNIT;
    if (((y-bmaporgy) & (128*UNIT-1)) == 0) y += UNIT;
    trace = { x, y, x2-x, y2-y };
    x -= bmaporgx;
    y -= bmaporgy;
    x2 -= bmaporgx;
    y2 -= bmaporgy;
    int cx = x >> BLOCK_SHIFT;
    int cy = y >> BLOCK_SHIFT;
    int endx = x2 >> BLOCK_SHIFT;
    int endy = y2 >> BLOCK_SHIFT;
    Axis across = crossings(x, y, x2, trace.dy);
    Axis down = crossings(y, x, y2, trace.dx);
    for (int i = 0; i < 64; i++)
    {
        if ((flags & 1) && !walls(cx, cy, &add_wall)) return 0;
        if ((flags & 2) && !actors(cx, cy, &add_actor)) return 0;
        if (cx == endx && cy == endy) break;
        if ((across.crossing >> 16) == cy)
        {
            across.crossing += across.delta;
            cx += across.step;
        }
        else if ((down.crossing >> 16) == cx)
        {
            down.crossing += down.delta;
            cy += down.step;
        }
    }
    return walk(visit, UNIT);
}
