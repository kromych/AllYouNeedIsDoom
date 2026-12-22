// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const level = 5;
const radius = 32 << 16;
const Name = [*]const u8;
const Point = extern struct { x: i16, y: i16, angle: i16, kind: i16, options: i16 };
const Vertex = extern struct { x: i32, y: i32 };
const Box = extern struct { top: i32, bottom: i32, left: i32, right: i32 };
const Origin = extern struct { thinker: [3]usize, x: i32, y: i32, z: i32 };
const Sector = extern struct {
    floor: i32,
    ceiling: i32,
    flat: i16,
    sky: i16,
    light: i16,
    special: i16,
    tag: i16,
    heard: i32,
    target: ?*anyopaque,
    blocks: Box,
    origin: Origin,
    valid: i32,
    things: ?*anyopaque,
    action: ?*anyopaque,
    count: i32,
    walls: [*]*Line,

    fn append(s: *Sector, w: *Line) void {
        s.walls[@intCast(s.count)] = w;
        s.count += 1;
    }

    fn bounds(s: *Sector) void {
        var b: Box = undefined;
        M_ClearBox(&b);
        for (0..index(s.count)) |i| {
            const w = s.walls[i];
            M_AddToBox(&b, w.a.x, w.a.y);
            M_AddToBox(&b, w.b.x, w.b.y);
        }
        s.origin.x = @divTrunc(b.left +% b.right, 2);
        s.origin.y = @divTrunc(b.top +% b.bottom, 2);
        s.blocks.top = @min((b.top -% bmaporgy +% radius) >> 23, bmapheight - 1);
        s.blocks.bottom = @max((b.bottom -% bmaporgy -% radius) >> 23, 0);
        s.blocks.left = @max((b.left -% bmaporgx -% radius) >> 23, 0);
        s.blocks.right = @min((b.right -% bmaporgx +% radius) >> 23, bmapwidth - 1);
    }
};
const Side = extern struct { dx: i32, dy: i32, top: i16, bottom: i16, middle: i16, area: *Sector };
const Line = extern struct {
    a: *Vertex,
    b: *Vertex,
    dx: i32,
    dy: i32,
    flags: i16,
    special: i16,
    tag: i16,
    faces: [2]i16,
    bounds: Box,
    slope: i32,
    front: *Sector,
    back: ?*Sector,
    valid: i32,
    data: ?*anyopaque,
};
const Segment = extern struct {
    a: *Vertex,
    b: *Vertex,
    offset: i32,
    angle: u32,
    face: *Side,
    line: *Line,
    front: *Sector,
    back: ?*Sector,
};
const Leaf = extern struct { area: *Sector, count: i16, first: i16 };
const Node = extern struct { plane: [4]i32, bounds: [2][4]i32, children: [2]u16 };
const Layer = extern struct { state: usize, values: [3]i32 };
const Player = extern struct {
    body: ?*anyopaque,
    header: [20]u8,
    z: i32,
    inventory: [184]u8,
    kills: i32,
    items: i32,
    secrets: i32,
    message: usize,
    counts: [2]i32,
    attacker: usize,
    colors: [3]i32,
    layers: [2]Layer,
    secret: i32,
};
const Summary = extern struct { fields: [7]i32, frags: i32, par: i32 };
const DiskRoom = extern struct {
    floor: i16,
    ceiling: i16,
    flat: [8]u8,
    sky: [8]u8,
    light: i16,
    special: i16,
    tag: i16,
};
const DiskSide = extern struct {
    dx: i16,
    dy: i16,
    top: [8]u8,
    bottom: [8]u8,
    middle: [8]u8,
    area: i16,
};
const DiskLine = extern struct { a: i16, b: i16, flags: i16, special: i16, tag: i16, faces: [2]i16 };
const DiskSeg = extern struct { a: i16, b: i16, angle: i16, line: i16, face: i16, offset: i16 };
const DiskNode = extern struct { plane: [4]i16, bounds: [2][4]i16, children: [2]u16 };

export var numvertexes: i32 = 0;
export var numsegs: i32 = 0;
export var numsectors: i32 = 0;
export var numsubsectors: i32 = 0;
export var numnodes: i32 = 0;
export var numlines: i32 = 0;
export var numsides: i32 = 0;
export var vertexes: [*]Vertex = undefined;
export var segs: [*]Segment = undefined;
export var sectors: [*]Sector = undefined;
export var subsectors: [*]Leaf = undefined;
export var nodes: [*]Node = undefined;
export var lines: [*]Line = undefined;
export var sides: [*]Side = undefined;
export var bmapwidth: i32 = 0;
export var bmapheight: i32 = 0;
export var bmaporgx: i32 = 0;
export var bmaporgy: i32 = 0;
export var blockmap: [*]i16 = undefined;
export var blockmaplump: [*]i16 = undefined;
export var blocklinks: [*]?*anyopaque = undefined;
export var rejectmatrix: [*]u8 = undefined;
export var deathmatchstarts: [10]Point = undefined;
export var playerstarts: [4]Point = undefined;
export var deathmatch_p: [*]Point = undefined;
var total: i32 = 0;
var glass: [16]u64 = @splat(0);
var initialized = false;
extern var totalkills: i32;
extern var totalitems: i32;
extern var totalsecret: i32;
extern var consoleplayer: i32;
extern var players: [4]Player;
extern var playeringame: [4]i32;
extern var wminfo: Summary;
extern var gamemode: i32;
extern var leveltime: i32;
extern var bodyqueslot: i32;
extern var deathmatch: i32;
extern var iquehead: i32;
extern var iquetail: i32;
extern var precache: i32;
extern var sprnames: [139]?Name;

extern fn W_LumpLength(id: i32) i32;
extern fn W_ReadLump(id: i32, p: *anyopaque) void;
extern fn W_CacheLumpNum(id: i32, tag: i32) [*]u8;
extern fn W_ReleaseLumpNum(id: i32) void;
extern fn W_GetMap(name: Name) i32;
extern fn I_Error(msg: Name, ...) noreturn;
extern fn Z_Malloc(n: i32, tag: i32, owner: ?*[*]u8) *anyopaque;
extern fn Z_FreeTags(low: i32, high: i32) void;
extern fn memset(p: *anyopaque, value: i32, n: usize) *anyopaque;
extern fn R_TextureNumForName(name: Name) i32;
extern fn R_FlatNumForName(name: Name) i32;
extern fn I_GetMemoryValue(off: u32, value: *i32, n: i32) i32;
extern fn FixedDiv(a: i32, b: i32) i32;
extern fn M_ClearBox(b: *Box) void;
extern fn M_AddToBox(b: *Box, x: i32, y: i32) void;
extern fn M_CheckParm(name: Name) i32;
extern fn DoomWarnInt(msg: Name, value: i32) void;
extern fn DoomFormatInt(buf: [*]u8, n: usize, fmt: Name, value: i32) void;
extern fn P_SpawnMapThing(at: *Point) void;
extern fn G_DeathMatchSpawnPlayer(id: i32) void;
extern fn S_Start() void;
extern fn P_InitThinkers() void;
extern fn P_SpawnSpecials() void;
extern fn R_ClearArt() void;
extern fn R_PrecacheLevel() void;
extern fn P_InitSwitchList() void;
extern fn P_InitPicAnims() void;
extern fn R_InitSprites(names: [*]?Name) void;

fn index(i: i32) usize {
    return @intCast(i);
}

fn allocate(comptime T: type, count: i32) [*]T {
    const bytes = index(count) * @sizeOf(T);
    const p = Z_Malloc(@intCast(bytes), level, null);
    _ = memset(p, 0, bytes);
    return @ptrCast(@alignCast(p));
}

fn records(comptime T: type, id: i32) [*]const T {
    return @ptrCast(@alignCast(W_CacheLumpNum(id, 1)));
}

fn fixed(x: i16) i32 {
    return @as(i32, x) << 16;
}

export fn P_LoadVertexes(id: i32) void {
    numvertexes = @divTrunc(W_LumpLength(id), 4);
    vertexes = allocate(Vertex, numvertexes);
    const src = records([2]i16, id);
    defer W_ReleaseLumpNum(id);
    for (0..index(numvertexes)) |i| {
        vertexes[i] = .{ .x = fixed(src[i][0]), .y = fixed(src[i][1]) };
    }
}

export fn GetSectorAtNullAddress() *Sector {
    const s: *Sector = @ptrCast(&glass);
    if (!initialized) {
        _ = I_GetMemoryValue(0, &s.floor, 4);
        _ = I_GetMemoryValue(4, &s.ceiling, 4);
        initialized = true;
    }
    return s;
}

export fn P_LoadSectors(id: i32) void {
    numsectors = @divTrunc(W_LumpLength(id), @sizeOf(DiskRoom));
    sectors = allocate(Sector, numsectors);
    const src = records(DiskRoom, id);
    defer W_ReleaseLumpNum(id);
    for (0..index(numsectors)) |i| {
        const s = &sectors[i];
        const r = &src[i];
        s.floor = fixed(r.floor);
        s.ceiling = fixed(r.ceiling);
        s.flat = @truncate(R_FlatNumForName(&r.flat));
        s.sky = @truncate(R_FlatNumForName(&r.sky));
        s.light = r.light;
        s.special = r.special;
        s.tag = r.tag;
    }
}

export fn P_LoadSideDefs(id: i32) void {
    numsides = @divTrunc(W_LumpLength(id), @sizeOf(DiskSide));
    sides = allocate(Side, numsides);
    const src = records(DiskSide, id);
    defer W_ReleaseLumpNum(id);
    for (0..index(numsides)) |i| {
        const s = &sides[i];
        const r = &src[i];
        s.dx = fixed(r.dx);
        s.dy = fixed(r.dy);
        s.top = @truncate(R_TextureNumForName(&r.top));
        s.bottom = @truncate(R_TextureNumForName(&r.bottom));
        s.middle = @truncate(R_TextureNumForName(&r.middle));
        s.area = &sectors[index(r.area)];
    }
}

export fn P_LoadLineDefs(id: i32) void {
    numlines = @divTrunc(W_LumpLength(id), @sizeOf(DiskLine));
    lines = allocate(Line, numlines);
    const src = records(DiskLine, id);
    defer W_ReleaseLumpNum(id);
    for (0..index(numlines)) |i| {
        const w = &lines[i];
        const r = &src[i];
        const a = &vertexes[index(r.a)];
        const b = &vertexes[index(r.b)];
        w.a = a;
        w.b = b;
        w.dx = b.x -% a.x;
        w.dy = b.y -% a.y;
        w.flags = r.flags;
        w.special = r.special;
        w.tag = r.tag;
        w.slope = if (w.dx == 0) 1 else if (w.dy == 0) 0 else if (FixedDiv(w.dy, w.dx) > 0) 2 else 3;
        w.bounds = .{
            .top = @max(a.y, b.y),
            .bottom = @min(a.y, b.y),
            .left = @min(a.x, b.x),
            .right = @max(a.x, b.x),
        };
        w.faces = r.faces;
        if (r.faces[0] >= 0) w.front = sides[index(r.faces[0])].area;
        if (r.faces[1] >= 0) w.back = sides[index(r.faces[1])].area;
    }
}

export fn P_LoadSegs(id: i32) void {
    numsegs = @divTrunc(W_LumpLength(id), @sizeOf(DiskSeg));
    segs = allocate(Segment, numsegs);
    const src = records(DiskSeg, id);
    defer W_ReleaseLumpNum(id);
    for (0..index(numsegs)) |i| {
        const s = &segs[i];
        const r = &src[i];
        s.a = &vertexes[index(r.a)];
        s.b = &vertexes[index(r.b)];
        s.angle = @bitCast(fixed(r.angle));
        s.offset = fixed(r.offset);
        const w = &lines[index(r.line)];
        const face = index(r.face);
        s.line = w;
        s.face = &sides[index(w.faces[face])];
        s.front = s.face.area;
        if (w.flags & 4 != 0) {
            const other = w.faces[face ^ 1];
            s.back = if (other < 0 or other >= numsides) GetSectorAtNullAddress() else sides[index(other)].area;
        }
    }
}

export fn P_LoadSubsectors(id: i32) void {
    numsubsectors = @divTrunc(W_LumpLength(id), 4);
    subsectors = allocate(Leaf, numsubsectors);
    const src = records([2]i16, id);
    defer W_ReleaseLumpNum(id);
    for (0..index(numsubsectors)) |i| {
        subsectors[i].count = src[i][0];
        subsectors[i].first = src[i][1];
    }
}

export fn P_LoadNodes(id: i32) void {
    numnodes = @divTrunc(W_LumpLength(id), @sizeOf(DiskNode));
    nodes = allocate(Node, numnodes);
    const src = records(DiskNode, id);
    defer W_ReleaseLumpNum(id);
    for (0..index(numnodes)) |i| {
        const n = &nodes[i];
        const r = &src[i];
        for (0..4) |k| {
            n.plane[k] = fixed(r.plane[k]);
            n.bounds[0][k] = fixed(r.bounds[0][k]);
            n.bounds[1][k] = fixed(r.bounds[1][k]);
        }
        n.children = r.children;
    }
}

export fn P_LoadBlockMap(id: i32) void {
    const n = W_LumpLength(id);
    if (n < 8) I_Error("Short BLOCKMAP header");
    blockmaplump = @ptrCast(@alignCast(Z_Malloc(n, level, null)));
    W_ReadLump(id, blockmaplump);
    blockmap = blockmaplump + 4;
    bmaporgx = fixed(blockmaplump[0]);
    bmaporgy = fixed(blockmaplump[1]);
    bmapwidth = blockmaplump[2];
    bmapheight = blockmaplump[3];
    const cells = bmapwidth * bmapheight;
    var words = @divTrunc(n, 2);
    if (bmapwidth <= 0 or bmapheight <= 0 or cells >= words - 4)
        I_Error("Invalid BLOCKMAP dimensions");
    // Cell lists can overlap. Exclude trailing padding, then check the pool once.
    while (words > cells + 4 and blockmaplump[index(words - 1)] != -1) words -= 1;
    if (words == cells + 4) I_Error("Unterminated BLOCKMAP list");
    for (blockmap[0..index(cells)]) |start| {
        if (start < cells + 4 or start >= words) I_Error("Invalid BLOCKMAP offset");
    }
    const line_count = @divTrunc(W_LumpLength(id - 8), @sizeOf(DiskLine)); // LINEDEFS
    for (blockmaplump[index(cells + 4)..index(words)]) |line| {
        if (line < -1 or line >= line_count) I_Error("Invalid BLOCKMAP line");
    }
    blocklinks = allocate(?*anyopaque, cells);
}

export fn P_GroupLines() void {
    for (0..index(numsubsectors)) |i| {
        const leaf = &subsectors[i];
        leaf.area = segs[index(leaf.first)].face.area;
    }
    total = numlines;
    for (0..index(numlines)) |i| {
        const w = &lines[i];
        w.front.count += 1;
        if (w.back != null and w.back != w.front) {
            w.back.?.count += 1;
            total += 1;
        }
    }
    var cursor = allocate(*Line, total);
    for (0..index(numsectors)) |i| {
        const s = &sectors[i];
        s.walls = cursor;
        cursor += index(s.count);
        s.count = 0;
    }
    for (0..index(numlines)) |i| {
        const w = &lines[i];
        w.front.append(w);
        if (w.back != null and w.back != w.front) w.back.?.append(w);
    }
    for (0..index(numsectors)) |i| sectors[i].bounds();
}

fn loadReject(id: i32) void {
    const n = @divTrunc(numsectors * numsectors + 7, 8);
    const actual = W_LumpLength(id);
    if (actual >= n) {
        rejectmatrix = W_CacheLumpNum(id, level);
        return;
    }
    rejectmatrix = @ptrCast(Z_Malloc(n, level, &rejectmatrix));
    W_ReadLump(id, rejectmatrix);
    // Vanilla read into a DOS zone header after a short REJECT lump.
    const pad = [4]i32{ total * 4 + 24, 0, 50, 0x1d4a11 };
    const bytes: [*]const u8 = @ptrCast(&pad);
    const missing = n - actual;
    for (0..index(@min(missing, 16))) |i| rejectmatrix[index(actual) + i] = bytes[i];
    if (missing > 16) {
        DoomWarnInt("PadRejectArray: REJECT lump too short to pad! (%i > 16)\n", missing);
        const value: i32 = if (M_CheckParm("-reject_pad_with_ff") != 0) 255 else 0;
        _ = memset(rejectmatrix + index(actual) + 16, value, index(missing - 16));
    }
}

export fn P_LoadThings(id: i32) void {
    const src = records(Point, id);
    defer W_ReleaseLumpNum(id);
    const count = @divTrunc(W_LumpLength(id), @sizeOf(Point));
    for (0..index(count)) |i| {
        var at = src[i];
        const sequel = switch (at.kind) {
            64...69, 71, 84, 88, 89 => true,
            else => false,
        };
        if (gamemode != 2 and sequel) break;
        P_SpawnMapThing(&at);
    }
}

fn mapId(episode: i32, map: i32) i32 {
    var name: [9]u8 = @splat(0);
    if (gamemode == 2) {
        DoomFormatInt(&name, 9, "MAP%02i", map);
    } else {
        name[0] = 'E';
        name[1] = @intCast('0' + episode);
        name[2] = 'M';
        name[3] = @intCast('0' + map);
    }
    return W_GetMap(&name);
}

export fn P_SetupLevel(episode: i32, map: i32, _: i32, _: i32) void {
    totalkills = 0;
    totalitems = 0;
    totalsecret = 0;
    wminfo.frags = 0;
    wminfo.par = 180;
    for (0..4) |i| {
        players[i].kills = 0;
        players[i].items = 0;
        players[i].secrets = 0;
    }
    players[index(consoleplayer)].z = 1;
    S_Start();
    R_ClearArt(); // Demo playback skips the optional preload.
    Z_FreeTags(level, 6);
    P_InitThinkers();

    const id = mapId(episode, map);
    leveltime = 0;
    P_LoadBlockMap(id + 10);
    P_LoadVertexes(id + 4);
    P_LoadSectors(id + 8);
    P_LoadSideDefs(id + 3);
    P_LoadLineDefs(id + 2);
    P_LoadSubsectors(id + 6);
    P_LoadNodes(id + 7);
    P_LoadSegs(id + 5);
    P_GroupLines();
    loadReject(id + 9);

    bodyqueslot = 0;
    deathmatch_p = &deathmatchstarts;
    P_LoadThings(id + 1);
    if (deathmatch != 0) {
        for (0..4) |i| {
            if (playeringame[i] == 0) continue;
            players[i].body = null;
            G_DeathMatchSpawnPlayer(@intCast(i));
        }
    }
    iquehead = 0;
    iquetail = 0;
    P_SpawnSpecials();
    if (precache != 0) R_PrecacheLevel();
}

export fn P_Init() void {
    P_InitSwitchList();
    P_InitPicAnims();
    R_InitSprites(&sprnames);
}
