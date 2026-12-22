// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::sight;

const int LEAF = 0x8000;
const short TWO_SIDED = 4;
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
    void* things;
    void* action;
    int count;
    void* lines;
}
struct Leaf { Sector* area; short count, first; }
struct Thing
{
    usz[3] thinker;
    int x, y, z;
    void*[2] links;
    uint angle;
    int sprite, frame;
    void*[2] block;
    Leaf* sub;
    int floor, ceiling, radius, height;
}
struct Vertex { int x, y; }
struct Line
{
    Vertex* a;
    Vertex* b;
    int dx, dy;
    short flags, special, tag;
    short[2] sides;
    int[4] bounds;
    int slope;
    Sector* front;
    Sector* back;
    int valid;
}
struct Segment
{
    Vertex*[2] vertices;
    int offset;
    uint angle;
    void* side;
    Line* wall;
    Sector* front;
    Sector* back;
}
struct Branch { Ray plane; int[8] bounds; ushort[2] children; }

extern Sector* sectors;
extern Leaf* subsectors;
extern Segment* segs;
extern Branch* nodes;
extern int numsectors;
extern int numnodes;
extern int validcount;
extern char* rejectmatrix;
extern fn int mul(int x, int y) @cname("FixedMul");
extern fn int divide(int x, int y) @cname("FixedDiv");

Ray path @export("strace");
int eye @export("sightzstart");
int topslope @export("topslope");
int bottomslope @export("bottomslope");
int t2x @export("t2x");
int t2y @export("t2y");
int[2] sightcounts @export("sightcounts");

fn int side(int x, int y, Ray* r) @export("P_DivlineSide")
{
    if (!r.dx)
    {
        if (x == r.x) return 2;
        return (int)(x < r.x ? r.dy > 0 : r.dy < 0);
    }
    if (!r.dy)
    {
        // Original horizontal partition test deliberately compares x to y.
        if (x == r.y) return 2;
        return (int)(y <= r.y ? r.dx < 0 : r.dx > 0);
    }
    int left = (r.dy >> 16) * ((x - r.x) >> 16);
    int right = ((y - r.y) >> 16) * (r.dx >> 16);
    return left == right ? 2 : (int)(right > left);
}

fn int fraction(Ray* r, Ray* wall) @export("P_InterceptVector2")
{
    int den = mul(wall.dy >> 8, r.dx) - mul(wall.dx >> 8, r.dy);
    if (!den) return 0;
    int num = mul((wall.x - r.x) >> 8, wall.dy) + mul((r.y - wall.y) >> 8, wall.dx);
    return divide(num, den);
}

fn bool Segment.clear(&self)
{
    Line* w = self.wall;
    if (w.valid == validcount) return true;
    w.valid = validcount;
    Vertex* a = w.a;
    Vertex* b = w.b;
    if (side(a.x, a.y, &path) == side(b.x, b.y, &path)) return true;
    Ray wall = { a.x, a.y, b.x - a.x, b.y - a.y };
    if (side(path.x, path.y, &wall) == side(t2x, t2y, &wall)) return true;
    if (!w.back || !(w.flags & TWO_SIDED)) return false;

    Sector* front = self.front;
    Sector* back = self.back;
    if (front.floor == back.floor && front.ceiling == back.ceiling) return true;
    int top = front.ceiling < back.ceiling ? front.ceiling : back.ceiling;
    int bottom = front.floor > back.floor ? front.floor : back.floor;
    if (bottom >= top) return false;
    int frac = fraction(&path, &wall);
    if (front.floor != back.floor)
    {
        int lower = divide(bottom - eye, frac);
        if (lower > bottomslope) bottomslope = lower;
    }
    if (front.ceiling != back.ceiling)
    {
        int upper = divide(top - eye, frac);
        if (upper < topslope) topslope = upper;
    }
    return topslope > bottomslope;
}

fn int cross_leaf(int i) @export("P_CrossSubsector")
{
    Leaf* sub = &subsectors[i];
    for (int j = 0; j < sub.count; j++)
    {
        if (!segs[sub.first + j].clear()) return 0;
    }
    return 1;
}

fn int cross(int i) @export("P_CrossBSPNode")
{
    if (i == -1) return cross_leaf(0);
    if (i & LEAF) return cross_leaf(i & ~LEAF);
    Branch* node = &nodes[i];
    int near = side(path.x, path.y, &node.plane) & 1;
    if (!cross(node.children[near])) return 0;
    if (near == side(t2x, t2y, &node.plane)) return 1;
    return cross(node.children[near ^ 1]);
}

fn int visible(Thing* a, Thing* b) @export("P_CheckSight")
{
    int from = (int)(a.sub.area - sectors);
    int to = (int)(b.sub.area - sectors);
    int pair = from * numsectors + to;
    if (rejectmatrix[pair >> 3] & (1 << (pair & 7)))
    {
        sightcounts[0]++;
        return 0;
    }
    sightcounts[1]++;
    validcount++;
    eye = a.z + a.height - (a.height >> 2);
    topslope = b.z + b.height - eye;
    bottomslope = b.z - eye;
    t2x = b.x;
    t2y = b.y;
    path = { a.x, a.y, b.x - a.x, b.y - a.y };
    return cross(numnodes - 1);
}
