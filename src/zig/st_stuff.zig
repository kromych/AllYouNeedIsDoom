// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Cheat = extern struct {
    sequence: [25]u8,
    original_len: usize,
    parameters: c_int,
    matched: usize,
    read: c_int,
    buffer: [5]u8,
};
const Patch = extern struct {
    width: i16,
    height: i16,
    left: i16,
    top: i16,
};
const Images = [*]?*Patch;
const Number = extern struct {
    x: i32,
    y: i32,
    width: i32,
    old: i32,
    value: *const i32,
    on: *const i32,
    digits: Images,
    data: c_int,
};
const Percent = extern struct { num: Number, sign: ?*Patch };
const Icon = extern struct {
    x: i32,
    y: i32,
    old: i32,
    value: *const i32,
    on: *const i32,
    images: Images,
    data: c_int,
};
const Indicator = extern struct {
    x: i32,
    y: i32,
    old: i32,
    value: *const i32,
    on: *const i32,
    image: ?*Patch,
    data: c_int,
};
const Text = [*]const u8;
const Sector = extern struct { heights: [2]i32, flats: [2]i16, light: i16, special: i16 };
const Info = extern struct {
    id: i32,
    spawn: i32,
    health: i32,
    see: i32,
    sounds: [3]i32,
    pain: i32,
    chance: i32,
    hurt: i32,
    melee: i32,
    missile: i32,
    death: i32,
    extreme: i32,
    cry: i32,
    speed: i32,
    radius: i32,
    height: i32,
    mass: i32,
};
const Actor = extern struct {
    thinker: [3]usize,
    x: i32,
    y: i32,
    z: i32,
    links: [2]usize,
    angle: u32,
    sprite: i32,
    frame: i32,
    blocks: [2]usize,
    area: **Sector,
    floor: i32,
    ceiling: i32,
    radius: i32,
    height: i32,
    mx: i32,
    my: i32,
    mz: i32,
    valid: i32,
    kind: i32,
    stats: *const Info,
    tics: i32,
    state: ?*const State,
    flags: i32,
    health: i32,
    direction: i32,
    moves: i32,
    target: ?*Actor,
    reaction: i32,
    threshold: i32,
    player: ?*Player,
};
const Layer = extern struct { state: usize, values: [3]i32 };
const Player = extern struct {
    body: ?*Actor,
    life: i32,
    command: [16]u8,
    view: [4]i32,
    health: i32,
    armor: i32,
    protection: i32,
    powers: [6]i32,
    keys: [6]i32,
    backpack: i32,
    frags: [4]i32,
    ready: i32,
    pending: i32,
    owned: [9]i32,
    ammo: [4]i32,
    limits: [4]i32,
    attack: i32,
    used: i32,
    cheats: i32,
    refire: i32,
    kills: i32,
    items: i32,
    secrets: i32,
    message: ?Text,
    damage: i32,
    bonus_count: i32,
    attacker: ?*Actor,
    colors: [3]i32,
    layers: [2]Layer,
    secret: i32,
};
const State = extern struct { values: [3]i32, action: usize, next: [3]i32 };
const Weapon = extern struct { ammo: i32, states: [5]i32 };
extern var players: [4]Player;
extern var weaponinfo: [9]Weapon;
extern var gameskill: i32;
extern var gamemode: i32;
extern var gameversion: i32;
extern var netgame: i32;
extern var deathmatch: i32;
extern var consoleplayer: i32;
extern var automapactive: i32;
extern fn R_PointToAngle2(x: i32, y: i32, x2: i32, y2: i32) u32;

const Event = extern struct { kind: i32, code: i32, key: i32, x: i32, y: i32 };
extern var gamemission: i32;
extern const DoomStatusText: [12]Text;
export var st_backing_screen: [*]u8 = undefined;
fn code(comptime word: []const u8, n: i32) Cheat {
    var result = Cheat{ .sequence = @splat(0), .original_len = word.len, .parameters = n, .matched = 0, .read = 0, .buffer = @splat(0) };
    for (word, 0..) |ch, i| result.sequence[i] = ch;
    return result;
}
export var cheat_mus = code("idmus", 2);
export var cheat_god = code("iddqd", 0);
export var cheat_ammo = code("idkfa", 0);
export var cheat_ammonokey = code("idfa", 0);
export var cheat_noclip = code("idspispopd", 0);
export var cheat_commercial_noclip = code("idclip", 0);
export var cheat_powerup = [7]Cheat{
    code("idbeholdv", 0), code("idbeholds", 0), code("idbeholdi", 0), code("idbeholdr", 0),
    code("idbeholda", 0), code("idbeholdl", 0), code("idbehold", 0),
};
export var cheat_choppers = code("idchoppers", 0);
export var cheat_clev = code("idclev", 2);
export var cheat_mypos = code("idmypos", 0);

var local: *Player = undefined;
var first = false;
var stopped = true;
var playpal: i32 = 0;
var palette: i32 = 0;
var visible: i32 = 0;
var solo: i32 = 0;
var weapons_on: i32 = 0;
var frags_on: i32 = 0;
var bar: ?*Patch = null;
var tall: [10]?*Patch = undefined;
var small: [10]?*Patch = undefined;
var sign: ?*Patch = null;
var keys: [6]?*Patch = undefined;
var faces: [42]?*Patch = undefined;
var backdrop: ?*Patch = null;
var panel: ?*Patch = null;
var arms: [6][2]?*Patch = undefined;
var ready: Number = undefined;
var frags: Number = undefined;
var health: Percent = undefined;
var armor: Percent = undefined;
var background: Indicator = undefined;
var weapons: [6]Icon = undefined;
var face: Icon = undefined;
var boxes: [3]Icon = undefined;
var ammo: [4]Number = undefined;
var limits: [4]Number = undefined;
var score: i32 = 0;
var old_health: i32 = -1;
var owned: [9]i32 = undefined;
var duration: i32 = 0;
var expression: i32 = 0;
var key_slots: [3]i32 = undefined;
var roll: i32 = 0;
var priority: i32 = 0;
var attack: i32 = -1;
var empty: i32 = 1994;
var position: [52]u8 = undefined;

extern fn STlib_init() void;
extern fn STlib_initNum(n: *Number, x: i32, y: i32, digits: Images, value: *const i32, on: *const i32, w: i32) void;
extern fn STlib_initPercent(p: *Percent, x: i32, y: i32, digits: Images, value: *const i32, on: *const i32, image: ?*Patch) void;
extern fn STlib_initMultIcon(i: *Icon, x: i32, y: i32, images: Images, value: *const i32, on: *const i32) void;
extern fn STlib_initBinIcon(b: *Indicator, x: i32, y: i32, image: ?*Patch, value: *const i32, on: *const i32) void;
extern fn STlib_updateNum(n: *Number, refresh: i32) void;
extern fn STlib_updatePercent(p: *Percent, refresh: i32) void;
extern fn STlib_updateMultIcon(i: *Icon, refresh: i32) void;
extern fn STlib_updateBinIcon(b: *Indicator, refresh: i32) void;
extern fn W_GetNumForName(name: Text) i32;
extern fn W_CacheLumpName(name: Text, tag: i32) *Patch;
extern fn W_CacheLumpNum(n: i32, tag: i32) [*]u8;
extern fn W_ReleaseLumpName(name: Text) void;
extern fn I_SetPalette(p: [*]u8) void;
extern fn Z_Malloc(n: i32, tag: i32, owner: ?*anyopaque) [*]u8;
extern fn V_UseBuffer(p: [*]u8) void;
extern fn V_RestoreBuffer() void;
extern fn V_DrawPatch(x: i32, y: i32, p: ?*Patch) void;
extern fn V_CopyRect(x: i32, y: i32, buffer: [*]u8, w: i32, h: i32, dx: i32, dy: i32) void;
extern fn DoomFormatInt(p: [*]u8, n: usize, fmt: Text, i: i32) void;
extern fn DoomFormatHex3(p: [*]u8, n: usize, fmt: Text, a: u32, b: u32, c: u32) void;
extern fn M_Random() i32;
extern fn cht_CheckCheat(c: *Cheat, key: u8) i32;
extern fn cht_GetParam(c: *Cheat, buf: [*]u8) void;
extern fn S_ChangeMusic(track: i32, loop: i32) void;
extern fn P_GivePower(p: *Player, i: i32) i32;
extern fn G_DeferedInitNew(skill: i32, ep: i32, map: i32) void;

export fn ST_refreshBackground() void {
    if (visible == 0) return;
    V_UseBuffer(st_backing_screen);
    V_DrawPatch(0, 0, bar);
    if (netgame != 0) V_DrawPatch(143, 0, backdrop);
    V_RestoreBuffer();
    V_CopyRect(0, 0, st_backing_screen, 320, 32, 0, 168);
}
fn give(all: bool) void {
    local.armor = 200;
    local.protection = 2;
    for (0..9) |i| local.owned[i] = 1;
    local.ammo = local.limits;
    if (all) {
        for (0..6) |i| local.keys[i] = 1;
    }
    local.message = DoomStatusText[if (all) @as(usize, 3) else 2];
}
fn track() void {
    var buf: [3]u8 = undefined;
    cht_GetParam(&cheat_mus, &buf);
    const a = @as(i32, buf[0]) - 48;
    const b = @as(i32, buf[1]) - 48;
    local.message = DoomStatusText[4];
    if (gamemode == 2 or gameversion < 6) {
        const n = a * 10 + b;
        if (n > 35) local.message = DoomStatusText[5] else S_ChangeMusic(32 + n, 1);
    } else {
        const n = (a - 1) * 9 + b - 1;
        if (n > 31) local.message = DoomStatusText[5] else S_ChangeMusic(n + 1, 1);
    }
}

fn changeLevel() void {
    var buf: [3]u8 = undefined;
    cht_GetParam(&cheat_clev, &buf);
    var ep = @as(i32, buf[0]) - 48;
    var map = @as(i32, buf[1]) - 48;
    if (gamemode == 2) {
        map += ep * 10;
        ep = 1;
    }
    if (gameversion == 9) ep = 1;
    if (ep < 1 or map < 1) return;
    switch (gamemode) {
        0 => if (ep > 1 or map > 9) return,
        1 => if (ep > 3 or map > 9) return,
        2 => if (ep > 1 or map > 40) return,
        3 => if (ep > 4 or map > 9) return,
        else => {},
    }
    local.message = DoomStatusText[11];
    G_DeferedInitNew(gameskill, ep, map);
}

fn cheats(ch: u8) void {
    const clip = if (gamemission == 0 or gamemission == 4) &cheat_noclip else &cheat_commercial_noclip;
    if (cht_CheckCheat(&cheat_god, ch) != 0) {
        local.cheats ^= 2;
        if (local.cheats & 2 != 0) {
            if (local.body) |m| m.health = 100;
            local.health = 100;
            local.message = DoomStatusText[0];
        } else local.message = DoomStatusText[1];
    } else if (cht_CheckCheat(&cheat_ammonokey, ch) != 0) {
        give(false);
    } else if (cht_CheckCheat(&cheat_ammo, ch) != 0) {
        give(true);
    } else if (cht_CheckCheat(&cheat_mus, ch) != 0) {
        track();
    } else if (cht_CheckCheat(clip, ch) != 0) {
        local.cheats ^= 1;
        local.message = if (local.cheats & 1 != 0) DoomStatusText[6] else DoomStatusText[7];
    }
    for (0..6) |i| {
        if (cht_CheckCheat(&cheat_powerup[i], ch) == 0) continue;
        if (local.powers[i] == 0) {
            _ = P_GivePower(local, @intCast(i));
        } else local.powers[i] = if (i == 1) 0 else 1;
        local.message = DoomStatusText[8];
    }
    if (cht_CheckCheat(&cheat_powerup[6], ch) != 0) {
        local.message = DoomStatusText[9];
    } else if (cht_CheckCheat(&cheat_choppers, ch) != 0) {
        local.owned[7] = 1;
        local.powers[0] = 1;
        local.message = DoomStatusText[10];
    } else if (cht_CheckCheat(&cheat_mypos, ch) != 0) {
        const m = players[@intCast(consoleplayer)].body.?;
        DoomFormatHex3(&position, 52, "ang=0x%x;x,y=(0x%x,0x%x)", m.angle, @bitCast(m.x), @bitCast(m.y));
        local.message = &position;
    }
}
export fn ST_GodMode() i32 {
    return (players[@intCast(consoleplayer)].cheats >> 1) & 1;
}

export fn ST_Responder(e: *const Event) i32 {
    if (e.kind == 1 and e.code == 0x616d6500) first = true;
    if (e.kind == 0 and netgame == 0) {
        const ch: u8 = @truncate(@as(u32, @bitCast(e.key)));
        if (gameskill != 4) cheats(ch);
        if (cht_CheckCheat(&cheat_clev, ch) != 0) changeLevel();
    }
    return 0;
}

export fn ST_calcPainOffset() i32 {
    const hp = @min(local.health, 100);
    return 8 * @divTrunc((100 - hp) * 5, 101);
}
fn showFace(rank: i32, index: i32, time: i32) void {
    priority = rank;
    expression = index;
    duration = time;
}
fn direction(t: *Actor) i32 {
    const m = local.body.?;
    const angle = R_PointToAngle2(m.x, m.y, t.x, t.y);
    const diff = if (angle > m.angle) angle - m.angle else m.angle - angle;
    if (diff < 0x20000000) return 7;
    const right = if (angle > m.angle) diff > 0x80000000 else diff <= 0x80000000;
    return if (right) 3 else 4;
}
export fn ST_updateFaceWidget() void {
    if (local.health == 0) showFace(9, 41, 1);
    if (priority < 9 and local.bonus_count != 0) {
        var grin = false;
        for (0..9) |i| {
            if (owned[i] != local.owned[i]) grin = true;
        }
        owned = local.owned;
        if (grin) showFace(8, ST_calcPainOffset() + 6, 70);
    }
    if (priority < 8 and local.damage != 0) {
        const hit = local.attacker;
        // Keep the original signed health comparison.
        const ouch = local.health -% old_health > 20;
        if (hit != null and hit != local.body) {
            showFace(7, ST_calcPainOffset() + (if (ouch) 5 else direction(hit.?)), 35);
        } else if (priority < 7) {
            if (ouch) showFace(7, ST_calcPainOffset() + 5, 35) else showFace(6, ST_calcPainOffset() + 7, 35);
        }
    }
    if (priority < 6) {
        if (local.attack == 0) {
            attack = -1;
        } else if (attack == -1) {
            attack = 70;
        } else {
            attack -= 1;
            if (attack == 0) {
                showFace(5, ST_calcPainOffset() + 7, 1);
                attack = 1;
            }
        }
    }
    if (priority < 5 and (local.cheats & 2 != 0 or local.powers[0] != 0)) showFace(4, 40, 1);
    if (duration == 0) showFace(0, ST_calcPainOffset() + @mod(roll, 3), 17);
    duration -= 1;
}

fn ammunition() *const i32 {
    const kind = weaponinfo[@intCast(local.ready)].ammo;
    return if (kind == 5) &empty else &local.ammo[@intCast(kind)];
}
fn visibility() void {
    weapons_on = if (deathmatch == 0) visible else 0;
    frags_on = if (deathmatch != 0) visible else 0;
}
export fn ST_updateWidgets() void {
    ready.value = ammunition();
    ready.data = local.ready;
    for (0..3) |i| {
        key_slots[i] = if (local.keys[i + 3] != 0) @intCast(i + 3) else if (local.keys[i] != 0) @intCast(i) else -1;
    }
    ST_updateFaceWidget();
    solo = @intFromBool(deathmatch == 0);
    visibility();
    score = 0;
    for (0..4) |i| {
        score +%= if (i == consoleplayer) -%local.frags[i] else local.frags[i];
    }
}
export fn ST_Ticker() void {
    roll = M_Random();
    ST_updateWidgets();
    old_health = local.health;
}

export fn ST_doPaletteStuff() void {
    var count = local.damage;
    if (local.powers[1] != 0) count = @max(count, 12 - (local.powers[1] >> 6));
    var n: i32 = 0;
    if (count != 0) {
        n = if (gameversion == 9) 13 else 1 + @min(7, (count + 7) >> 3);
    } else if (local.bonus_count != 0) {
        n = 9 + @min(3, (local.bonus_count + 7) >> 3);
    } else if (local.powers[3] > 128 or local.powers[3] & 8 != 0) n = 13;
    if (palette == n) return;
    palette = n;
    I_SetPalette(W_CacheLumpNum(playpal, 8) + @as(usize, @intCast(768 * n)));
}
export fn ST_drawWidgets(refresh: i32) void {
    visibility();
    STlib_updateNum(&ready, refresh);
    for (0..4) |i| {
        STlib_updateNum(&ammo[i], refresh);
        STlib_updateNum(&limits[i], refresh);
    }
    STlib_updatePercent(&health, refresh);
    STlib_updatePercent(&armor, refresh);
    STlib_updateBinIcon(&background, refresh);
    for (0..6) |i| STlib_updateMultIcon(&weapons[i], refresh);
    STlib_updateMultIcon(&face, refresh);
    for (0..3) |i| STlib_updateMultIcon(&boxes[i], refresh);
    STlib_updateNum(&frags, refresh);
}
export fn ST_doRefresh() void {
    first = false;
    ST_refreshBackground();
    ST_drawWidgets(1);
}
export fn ST_diffDraw() void {
    ST_drawWidgets(0);
}
export fn ST_Drawer(full: i32, refresh: i32) void {
    visible = @intFromBool(full == 0 or automapactive != 0);
    ST_doPaletteStuff();
    if (first or refresh != 0) ST_doRefresh() else ST_diffDraw();
}

fn graphic(name: Text, keep: bool) ?*Patch {
    if (keep) return W_CacheLumpName(name, 1);
    W_ReleaseLumpName(name);
    return null;
}
fn numbered(pattern: Text, i: usize, keep: bool) ?*Patch {
    var name: [9]u8 = undefined;
    DoomFormatInt(&name, 9, pattern, @intCast(i));
    return graphic(&name, keep);
}
fn graphics(keep: bool) void {
    for (0..10) |i| {
        tall[i] = numbered("STTNUM%d", i, keep);
        small[i] = numbered("STYSNUM%d", i, keep);
    }
    sign = graphic("STTPRCNT", keep);
    for (0..6) |i| keys[i] = numbered("STKEYS%d", i, keep);
    panel = graphic("STARMS", keep);
    for (0..6) |i| {
        arms[i][0] = numbered("STGNUM%d", i + 2, keep);
        arms[i][1] = small[i + 2];
    }
    backdrop = numbered("STFB%d", @intCast(consoleplayer), keep);
    bar = graphic("STBAR", keep);
    for (0..5) |i| {
        const base = i * 8;
        for (0..3) |j| faces[base + j] = numbered("STFST%02d", 10 * i + j, keep);
        faces[base + 3] = numbered("STFTR%d0", i, keep);
        faces[base + 4] = numbered("STFTL%d0", i, keep);
        faces[base + 5] = numbered("STFOUCH%d", i, keep);
        faces[base + 6] = numbered("STFEVL%d", i, keep);
        faces[base + 7] = numbered("STFKILL%d", i, keep);
    }
    faces[40] = graphic("STFGOD0", keep);
    faces[41] = graphic("STFDEAD0", keep);
}
export fn ST_loadGraphics() void {
    graphics(true);
}
export fn ST_unloadGraphics() void {
    graphics(false);
}
export fn ST_loadData() void {
    playpal = W_GetNumForName("PLAYPAL");
    ST_loadGraphics();
}
export fn ST_unloadData() void {
    ST_unloadGraphics();
}

export fn ST_initData() void {
    first = true;
    local = &players[@intCast(consoleplayer)];
    visible = 1;
    expression = 0;
    palette = -1;
    old_health = -1;
    owned = local.owned;
    key_slots = .{ -1, -1, -1 };
    STlib_init();
}
export fn ST_createWidgets() void {
    STlib_initNum(&ready, 44, 171, &tall, ammunition(), &visible, 3);
    ready.data = local.ready;
    STlib_initPercent(&health, 90, 171, &tall, &local.health, &visible, sign);
    STlib_initBinIcon(&background, 104, 168, panel, &solo, &visible);
    for (0..6) |i| {
        STlib_initMultIcon(&weapons[i], @intCast(111 + i % 3 * 12), @intCast(172 + i / 3 * 10), &arms[i], &local.owned[i + 1], &weapons_on);
    }
    STlib_initNum(&frags, 138, 171, &tall, &score, &frags_on, 2);
    STlib_initMultIcon(&face, 143, 168, &faces, &expression, &visible);
    STlib_initPercent(&armor, 221, 171, &tall, &local.armor, &visible, sign);
    for (0..3) |i| STlib_initMultIcon(&boxes[i], 239, @intCast(171 + i * 10), &keys, &key_slots[i], &visible);
    const rows = [4]i32{ 173, 179, 191, 185 };
    for (0..4) |i| {
        STlib_initNum(&ammo[i], 288, rows[i], &small, &local.ammo[i], &visible, 3);
        STlib_initNum(&limits[i], 314, rows[i], &small, &local.limits[i], &visible, 3);
    }
}
export fn ST_Start() void {
    if (!stopped) ST_Stop();
    ST_initData();
    ST_createWidgets();
    stopped = false;
}
export fn ST_Stop() void {
    if (stopped) return;
    I_SetPalette(W_CacheLumpNum(playpal, 8));
    stopped = true;
}
export fn ST_Init() void {
    ST_loadData();
    st_backing_screen = Z_Malloc(320 * 32, 1, null);
}
