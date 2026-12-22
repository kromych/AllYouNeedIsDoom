// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Text = [*]const u8;
const Bytes = [*]u8;
const File = *anyopaque;
const Node = extern struct { prev: *Node, next: *Node, action: usize };
const State = extern struct { values: [3]i32, action: usize, next: [3]i32 };
const Layer = extern struct { image: ?*State, tics: i32, x: i32, y: i32 };
const Player = extern struct {
    body: ?*Actor,
    life: i32,
    movement: [4]u8,
    chat: u8,
    buttons: u8,
    check: u8,
    extra: [9]u8,
    stats: [50]i32,
    message: usize,
    damage: i32,
    bonus: i32,
    attacker: usize,
    colors: [3]i32,
    layers: [2]Layer,
    secret: i32,
};
const Actor = extern struct {
    link: Node,
    x: i32,
    y: i32,
    z: i32,
    neighbors: [2]usize,
    angle: u32,
    sprite: i32,
    frame: i32,
    blocks: [2]usize,
    area: **Sector,
    floor: i32,
    ceiling: i32,
    radius: i32,
    height: i32,
    speed: [3]i32,
    valid: i32,
    kind: i32,
    info: usize,
    tics: i32,
    image: ?*State,
    flags: i32,
    health: i32,
    direction: i32,
    moves: i32,
    target: usize,
    reaction: i32,
    threshold: i32,
    player: ?*Player,
    last_look: i32,
    start: [5]i16,
    tracer: usize,
};
const Origin = extern struct { thinker: [3]usize, position: [3]i32 };
const Sector = extern struct {
    floor: i32,
    ceiling: i32,
    flat: i16,
    sky: i16,
    light: i16,
    special: i16,
    tag: i16,
    heard: i32,
    target: usize,
    blocks: [4]i32,
    origin: Origin,
    valid: i32,
    things: usize,
    action: ?*Node,
    count: i32,
    walls: usize,
};
const Side = extern struct { dx: i32, dy: i32, top: i16, bottom: i16, middle: i16, area: *Sector };
const Line = extern struct {
    vertices: [2]usize,
    delta: [2]i32,
    flags: i16,
    special: i16,
    tag: i16,
    faces: [2]i16,
    bounds: [4]i32,
    slope: i32,
    front: usize,
    back: usize,
    valid: i32,
    data: usize,
};
fn Mover(comptime n: usize) type {
    return extern struct { link: Node, kind: i32, area: *Sector, fields: [n]i32 };
}
fn Effect(comptime n: usize) type {
    return extern struct { link: Node, area: *Sector, fields: [n]i32 };
}
const Floor = extern struct {
    link: Node,
    kind: i32,
    crush: i32,
    area: *Sector,
    direction: i32,
    special: i32,
    texture: i16,
    dest: i32,
    speed: i32,
};

export var save_stream: ?File = null;
export var savegame_error: i32 = 0;
extern var savegamedir: Text;
var temporary: ?Bytes = null;
var filename: ?Bytes = null;
var capacity: usize = 0;
extern var gameskill: i32;
extern var gameepisode: i32;
extern var gamemap: i32;
extern var leveltime: i32;
extern var playeringame: [4]i32;
extern var players: [4]Player;
extern var states: [967]State;
extern var mobjinfo: [137][23]i32;
extern var numsectors: i32;
extern var sectors: [*]Sector;
extern var numlines: i32;
extern var lines: [*]Line;
extern var sides: [*]Side;
extern var thinkercap: Node;
extern var activeceilings: [30]?*Node;

extern fn malloc(n: usize) Bytes;
extern fn strlen(s: Text) usize;
extern fn strncmp(a: Text, b: Text, n: usize) i32;
extern fn memcpy(dst: Bytes, src: Text, n: usize) Bytes;
extern fn memset(dst: *anyopaque, c: i32, n: usize) *anyopaque;
extern fn ftell(f: File) c_long;
extern fn fread(p: *anyopaque, w: usize, n: usize, f: File) usize;
extern fn fwrite(p: *anyopaque, w: usize, n: usize, f: File) usize;
extern fn DoomWarnInt(msg: Text, n: i32) void;
extern fn DoomErrorInt(msg: Text, n: i32) noreturn;
extern fn DoomFormatInt(p: Bytes, n: usize, fmt: Text, value: i32) void;
extern fn DoomJoin(parts: [*]const Text, count: usize) Bytes;
extern fn G_VanillaVersionCode() i32;
extern fn Z_Malloc(n: i32, tag: i32, owner: ?*anyopaque) *Node;
extern fn Z_Free(t: *Node) void;
extern fn P_SetThingPosition(m: *Actor) void;
extern fn P_RemoveMobj(m: *Actor) void;
extern fn P_InitThinkers() void;
extern fn P_AddThinker(t: *Node) void;
extern fn P_AddActiveCeiling(t: *Node) void;
extern fn P_AddActivePlat(t: *Node) void;
extern fn P_MobjThinker(m: *Actor) void;
extern fn T_MoveCeiling(t: *Node) void;
extern fn T_VerticalDoor(t: *Node) void;
extern fn T_MoveFloor(t: *Node) void;
extern fn T_PlatRaise(t: *Node) void;
extern fn T_LightFlash(t: *Node) void;
extern fn T_StrobeFlash(t: *Node) void;
extern fn T_Glow(t: *Node) void;

export fn P_TempSaveGameFile() Bytes {
    if (temporary == null) {
        const parts = [2]Text{ savegamedir, "temp.dsg" };
        temporary = DoomJoin(&parts, parts.len);
    }
    return temporary.?;
}

export fn P_SaveGameFile(slot: i32) Bytes {
    const prefix = strlen(savegamedir);
    if (capacity < prefix + 32) {
        capacity = prefix + 32;
        filename = malloc(capacity);
    }
    const path = filename.?;
    _ = memcpy(path, savegamedir, prefix);
    DoomFormatInt(path + prefix, 32, "doomsav%d.dsg", slot);
    return path;
}

fn transfer(load: bool, p: *anyopaque, n: usize) void {
    if (savegame_error != 0) return;
    const count = if (load) fread(p, 1, n, save_stream.?) else fwrite(p, 1, n, save_stream.?);
    if (count == n) return;
    savegame_error = 1;
    if (load) {
        DoomWarnInt("saveg_read8: Unexpected end of file while reading save game\n", 0);
    } else DoomWarnInt("saveg_write8: Error while writing save game\n", 0);
}

fn readByte() i32 {
    var b: u8 = 0;
    transfer(true, &b, 1);
    return b;
}
fn emit(value: i32) void {
    var b: u8 = @truncate(@as(u32, @bitCast(value)));
    transfer(false, &b, 1);
}
fn pad(load: bool) void {
    var zeros: i32 = 0;
    transfer(load, &zeros, @intCast(-ftell(save_stream.?) & 3));
}

fn header(load: bool, description: Text) i32 {
    var title: [24]u8 = @splat(0);
    if (!load) _ = memcpy(&title, description, @min(strlen(description), 24));
    transfer(load, &title, 24);
    var expected: [16]u8 = @splat(0);
    DoomFormatInt(&expected, 16, "version %i", G_VanillaVersionCode());
    var tag = expected;
    transfer(load, &tag, 16);
    if (savegame_error != 0 or strncmp(&expected, &tag, 16) != 0) return 0;
    if (load) {
        gameskill = readByte();
        gameepisode = readByte();
        gamemap = readByte();
        for (0..4) |i| playeringame[i] = readByte();
        const high = readByte();
        const mid = readByte();
        leveltime = (high << 16) | (mid << 8) | readByte();
    } else {
        emit(gameskill);
        emit(gameepisode);
        emit(gamemap);
        for (0..4) |i| emit(playeringame[i]);
        emit(leveltime >> 16);
        emit(leveltime >> 8);
        emit(leveltime);
    }
    return @intFromBool(savegame_error == 0);
}

export fn P_WriteSaveGameHeader(desc: Text) void {
    _ = header(false, desc);
}
export fn P_ReadSaveGameHeader() i32 {
    return header(true, "");
}
export fn P_WriteSaveGameEOF() void {
    emit(29);
}
export fn P_ReadSaveGameEOF() i32 {
    return @intFromBool(readByte() == 29);
}

// Serialize the low 32 bits, then discard the saved addresses on load.
fn address(load: bool, p: *usize) void {
    transfer(load, p, 4);
    if (load) p.* = 0;
}

fn image(load: bool, p: *?*State, weapon: bool) void {
    var n: i32 = 0;
    if (!load and p.* != null) {
        n = @intCast((@intFromPtr(p.*.?) - @intFromPtr(&states)) / @sizeOf(State));
    }
    transfer(load, &n, 4);
    if (!load) return;
    if (n < 0 or n >= 967) DoomErrorInt("Invalid savegame state %i", n);
    p.* = if (weapon and n == 0) null else &states[@intCast(n)];
}

fn heroes(load: bool) void {
    for (0..4) |i| {
        if (playeringame[i] == 0) continue;
        const p = &players[i];
        pad(load);
        address(load, @ptrCast(&p.body));
        transfer(load, &p.life, 8);
        var check: u16 = p.check;
        transfer(load, &check, 2);
        p.check = @truncate(check);
        transfer(load, &p.chat, 2);
        transfer(load, &p.stats, 200);
        address(load, &p.message);
        transfer(load, &p.damage, 8);
        address(load, &p.attacker);
        transfer(load, &p.colors, 12);
        for (0..2) |j| {
            image(load, &p.layers[j].image, true);
            transfer(load, &p.layers[j].tics, 12);
        }
        transfer(load, &p.secret, 4);
    }
}

export fn P_ArchivePlayers() void {
    heroes(false);
}
export fn P_UnArchivePlayers() void {
    heroes(true);
}

fn height(load: bool, p: *i32) void {
    var h: i16 = @truncate(p.* >> 16);
    transfer(load, &h, 2);
    if (load) p.* = @as(i32, h) << 16;
}

fn world(load: bool) void {
    for (0..@as(usize, @intCast(numsectors))) |i| {
        const s = &sectors[i];
        height(load, &s.floor);
        height(load, &s.ceiling);
        transfer(load, &s.flat, 10);
        if (load) {
            s.action = null;
            s.target = 0;
        }
    }
    for (0..@as(usize, @intCast(numlines))) |i| {
        const w = &lines[i];
        transfer(load, &w.flags, 6);
        for (0..2) |j| {
            if (w.faces[j] < 0) continue;
            const face = &sides[@intCast(w.faces[j])];
            height(load, &face.dx);
            height(load, &face.dy);
            transfer(load, &face.top, 6);
        }
    }
}

export fn P_ArchiveWorld() void {
    world(false);
}
export fn P_UnArchiveWorld() void {
    world(true);
}

fn thinker(load: bool, t: *Node) bool {
    address(load, @ptrCast(&t.prev));
    address(load, @ptrCast(&t.next));
    var running: u32 = @truncate(t.action);
    transfer(load, &running, 4);
    return running != 0;
}

fn entity(load: bool, m: *Actor) void {
    _ = thinker(load, &m.link);
    transfer(load, &m.x, 12);
    address(load, &m.neighbors[0]);
    address(load, &m.neighbors[1]);
    transfer(load, &m.angle, 12);
    address(load, &m.blocks[0]);
    address(load, &m.blocks[1]);
    address(load, @ptrCast(&m.area));
    transfer(load, &m.floor, 36);
    address(load, &m.info);
    transfer(load, &m.tics, 4);
    image(load, &m.image, false);
    transfer(load, &m.flags, 16);
    address(load, &m.target);
    transfer(load, &m.reaction, 8);
    var id: i32 = 0;
    if (!load and m.player != null) {
        id = @intCast(1 + (@intFromPtr(m.player.?) - @intFromPtr(&players)) / @sizeOf(Player));
    }
    transfer(load, &id, 4);
    if (load and id > 0) {
        if (id > 4) DoomErrorInt("Invalid savegame player %i", id);
        m.player = &players[@intCast(id - 1)];
        m.player.?.body = m;
    }
    transfer(load, &m.last_look, 14);
    address(load, &m.tracer);
}

fn fresh(n: usize) *Node {
    const t = Z_Malloc(@intCast(n), 5, null);
    _ = memset(t, 0, n);
    return t;
}

export fn P_ArchiveThinkers() void {
    var t = thinkercap.next;
    while (t != &thinkercap) : (t = t.next) {
        if (t.action != @intFromPtr(&P_MobjThinker)) continue;
        emit(1);
        pad(false);
        entity(false, @ptrCast(t));
    }
    emit(0);
}

export fn P_UnArchiveThinkers() void {
    var t = thinkercap.next;
    while (t != &thinkercap) {
        const next = t.next;
        if (t.action == @intFromPtr(&P_MobjThinker)) {
            P_RemoveMobj(@ptrCast(t));
        } else Z_Free(t);
        t = next;
    }
    P_InitThinkers();
    while (savegame_error == 0) {
        const tag = readByte();
        if (tag == 0) return;
        if (tag != 1) DoomErrorInt("Unknown tclass %i in savegame", tag);
        pad(true);
        const m: *Actor = @ptrCast(fresh(@sizeOf(Actor)));
        entity(true, m);
        if (savegame_error != 0) return;
        if (m.kind < 0 or m.kind >= 137) DoomErrorInt("Invalid savegame actor %i", m.kind);
        P_SetThingPosition(m);
        m.info = @intFromPtr(&mobjinfo[@intCast(m.kind)]);
        m.floor = m.area.*.floor;
        m.ceiling = m.area.*.ceiling;
        m.link.action = @intFromPtr(&P_MobjThinker);
        P_AddThinker(&m.link);
    }
}

fn action(tag: i32) usize {
    return switch (tag) {
        0 => @intFromPtr(&T_MoveCeiling),
        1 => @intFromPtr(&T_VerticalDoor),
        2 => @intFromPtr(&T_MoveFloor),
        3 => @intFromPtr(&T_PlatRaise),
        4 => @intFromPtr(&T_LightFlash),
        5 => @intFromPtr(&T_StrobeFlash),
        else => @intFromPtr(&T_Glow),
    };
}

fn classify(t: *Node) i32 {
    if (t.action == 0) {
        for (0..30) |i| {
            if (activeceilings[i] == t) return 0;
        }
    } else {
        for (0..7) |i| {
            if (action(@intCast(i)) == t.action) return @intCast(i);
        }
    }
    return -1;
}

fn room(load: bool, p: **Sector) void {
    var n: i32 = 0;
    if (!load) n = @intCast((@intFromPtr(p.*) - @intFromPtr(sectors)) / @sizeOf(Sector));
    transfer(load, &n, 4);
    if (!load) return;
    if (n < 0 or n >= numsectors) DoomErrorInt("Invalid savegame sector %i", n);
    p.* = &sectors[@intCast(n)];
}

fn special(load: bool, t: *Node, tag: i32) void {
    const running = thinker(load, t);
    switch (tag) {
        0, 1 => {
            const m: *Mover(7) = @ptrCast(t);
            transfer(load, &m.kind, 4);
            room(load, &m.area);
            transfer(load, &m.fields, if (tag == 0) 28 else 20);
            if (load) m.area.action = t;
        },
        2 => {
            const f: *Floor = @ptrCast(t);
            transfer(load, &f.kind, 8);
            room(load, &f.area);
            transfer(load, &f.direction, 10);
            transfer(load, &f.dest, 8);
            if (load) f.area.action = t;
        },
        else => {
            const e: *Effect(10) = @ptrCast(t);
            room(load, &e.area);
            transfer(load, &e.fields, if (tag == 3) 40 else if (tag == 6) 12 else 20);
            if (load and tag == 3) e.area.action = t;
        },
    }
    if (load and savegame_error == 0) {
        if (running or (tag != 0 and tag != 3)) t.action = action(tag);
        P_AddThinker(t);
        if (tag == 0) P_AddActiveCeiling(t);
        if (tag == 3) P_AddActivePlat(t);
    }
}

export fn P_ArchiveSpecials() void {
    var t = thinkercap.next;
    while (t != &thinkercap) : (t = t.next) {
        const tag = classify(t);
        if (tag < 0) continue;
        emit(tag);
        pad(false);
        special(false, t, tag);
    }
    emit(7);
}

export fn P_UnArchiveSpecials() void {
    const sizes = [7]usize{
        @sizeOf(Mover(7)),
        @sizeOf(Mover(5)),
        @sizeOf(Floor),
        @sizeOf(Effect(10)),
        @sizeOf(Effect(5)),
        @sizeOf(Effect(5)),
        @sizeOf(Effect(3)),
    };
    while (savegame_error == 0) {
        const tag = readByte();
        if (tag == 7 or savegame_error != 0) return;
        if (tag > 7) DoomErrorInt("P_UnarchiveSpecials:Unknown tclass %i in savegame", tag);
        pad(true);
        special(true, fresh(sizes[@intCast(tag)]), tag);
    }
}
