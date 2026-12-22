// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::bsp;

struct Vertex { int x, y; }
struct Sector { int floor, ceiling; short flat, sky, light; }
struct Side { int dx, dy; short top, bottom, middle; }
struct Segment
{
    Vertex* a;
    Vertex* b;
    int distance;
    uint angle;
    Side* face;
    void* wall;
    Sector* front;
    Sector* back;
}
struct Leaf { Sector* area; short count, first; }
struct Node { int[4] partition; int[4][2] boxes; ushort[2] children; }
struct Span { int first, last; }
struct Drawseg
{
    Segment* line;
    int start, end, scale1, scale2, step, mask, bottom, top;
    short*[3] clips;
}

extern int viewwidth;
extern int viewx;
extern int viewy;
extern int viewz;
extern uint viewangle;
extern uint clipangle;
extern int[4096] viewangletox;
extern uint rw_angle1;
extern int sscount;
extern int skyflatnum;
extern void* floorplane;
extern void* ceilingplane;
extern Leaf* subsectors;
extern Node* nodes;
extern Segment* segs;
extern fn uint angle(int x, int y) @cname("R_PointToAngle");
extern fn int near_side(int x, int y, Node* n) @cname("R_PointOnSide");
extern fn void* plane(int height, int pic, int light) @cname("R_FindPlane");
extern fn void sprites(Sector* sector) @cname("R_AddSprites");
extern fn void draw(int first, int last) @cname("R_StoreWallRange");

Segment* curline @export("curline");
Side* sidedef @export("sidedef");
void* linedef @export("linedef");
Sector* frontsector @export("frontsector");
Sector* backsector @export("backsector");
Drawseg[256] drawsegs @export("drawsegs");
Drawseg* ds_p @export("ds_p");
Span[642] solidsegs @export("solidsegs");
Span* newend @export("newend");
int count;

fn void reset_walls() @export("R_ClearDrawSegs")
{
    ds_p = &drawsegs[0];
}
fn void reset() @export("R_ClearClipSegs")
{
    solidsegs[0] = { -0x7fffffff, -1 };
    solidsegs[1] = { viewwidth, 0x7fffffff };
    count = 2;
    newend = &solidsegs[count];
}

// Draw gaps in screen order. Only a solid wall merges the posts it touches.
fn void clip(int first, int last, bool solid)
{
    int i = 0;
    while (solidsegs[i].last < first-1) i++;
    int j = i;
    int cursor = first;
    int right = last;
    while (j < count && solidsegs[j].first <= last+1 && cursor <= last)
    {
        Span p = solidsegs[j++];
        if (cursor < p.first) draw(cursor, p.first-1);
        if (p.last >= last)
        {
            right = p.last;
            cursor = last+1;
        }
        else
        {
            cursor = p.last+1;
        }
    }
    if (cursor <= last) draw(cursor, last);
    if (!solid) return;
    if (j == i)
    {
        for (int k = count; k > i; k--) solidsegs[k] = solidsegs[k-1];
    }
    else
    {
        if (solidsegs[i].first < first) first = solidsegs[i].first;
        for (int k = j; k < count; k++) solidsegs[i+1+k-j] = solidsegs[k];
    }
    solidsegs[i] = { first, right };
    count += 1 - (j-i);
    newend = &solidsegs[count];
}

fn void opaque(int first, int last) @export("R_ClipSolidWallSegment") => clip(first, last, true);
fn void window(int first, int last) @export("R_ClipPassWallSegment") => clip(first, last, false);

fn bool project(uint a, uint b, Span* result)
{
    uint arc = a-b;
    uint width = 2*clipangle;
    a -= viewangle;
    b -= viewangle;
    if (a + clipangle > width)
    {
        if (a + clipangle - width >= arc) return false;
        a = clipangle;
    }
    if (clipangle - b > width)
    {
        if (clipangle - b - width >= arc) return false;
        b = 0u-clipangle;
    }
    result.first = viewangletox[(a + 0x40000000u) >> 19];
    result.last = viewangletox[(b + 0x40000000u) >> 19]-1;
    return result.first <= result.last;
}

fn void add(Segment* s) @export("R_AddLine")
{
    curline = s;
    uint a = angle(s.a.x, s.a.y);
    uint b = angle(s.b.x, s.b.y);
    if (a-b >= 0x80000000u) return;
    rw_angle1 = a;
    Span visible;
    if (!project(a, b, &visible)) return;
    Sector* f = frontsector;
    Sector* z = s.back;
    backsector = z;
    if (!z || z.ceiling <= f.floor || z.floor >= f.ceiling)
    {
        opaque(visible.first, visible.last);
        return;
    }
    if (z.ceiling == f.ceiling && z.floor == f.floor && z.sky == f.sky &&
        z.flat == f.flat && z.light == f.light && !s.face.middle) return;
    window(visible.first, visible.last);
}

const int[4][11] CORNERS = {
    {3,0,2,1}, {3,0,2,0}, {3,1,2,0}, {0,0,0,0},
    {2,0,2,1}, {0,0,0,0}, {3,1,3,0}, {0,0,0,0},
    {2,0,3,1}, {2,1,3,1}, {2,1,3,0}
};

fn int check(int* box) @export("R_CheckBBox")
{
    int col = viewx <= box[2] ? 0 : (viewx < box[3] ? 1 : 2);
    int row = viewy >= box[0] ? 0 : (viewy > box[1] ? 1 : 2);
    if (col == 1 && row == 1) return 1;
    int[4] c = CORNERS[4*row+col];
    uint a = angle(box[c[0]], box[c[1]]);
    uint b = angle(box[c[2]], box[c[3]]);
    if (a-b >= 0x80000000u) return 1;
    Span visible;
    if (!project(a, b, &visible)) return 0;
    int i = 0;
    while (solidsegs[i].last < visible.last) i++;
    return (int)(visible.first < solidsegs[i].first);
}

fn void render_leaf(int index) @export("R_Subsector")
{
    sscount++;
    Leaf* sub = &subsectors[index];
    Sector* s = sub.area;
    frontsector = s;
    floorplane = s.floor < viewz ? plane(s.floor, s.flat, s.light) : null;
    ceilingplane = s.ceiling > viewz || s.sky == skyflatnum ? plane(s.ceiling, s.sky, s.light) : null;
    sprites(s);
    for (int i = 0; i < sub.count; i++) add(&segs[sub.first+i]);
}

fn void render(int index) @export("R_RenderBSPNode")
{
    if (index & 0x8000)
    {
        render_leaf(index == -1 ? 0 : index & 0x7fff);
        return;
    }
    Node* n = &nodes[index];
    int side = near_side(viewx, viewy, n);
    render(n.children[side]);
    if (check(&n.boxes[side ^ 1][0])) render(n.children[side ^ 1]);
}
