// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Song = extern struct {
    name: ?[*:0]const u8,
    lump: i32 = 0,
    data: ?*anyopaque = null,
    handle: ?*anyopaque = null,
};

const Sound = extern struct {
    tag: ?[*:0]const u8 = null,
    name: [9]u8 = @splat(0),
    priority: i32,
    link: ?*Sound = null,
    pitch: i32 = -1,
    volume: i32 = -1,
    usefulness: i32 = 0,
    lump: i32 = 0,
    channels: i32 = -1,
    driver: ?*anyopaque = null,
};

fn track(name: ?[*:0]const u8) Song {
    return .{ .name = name };
}

fn fx(name: []const u8, priority: i32) Sound {
    var s: Sound = .{ .priority = priority };
    @memcpy(s.name[0..name.len], name);
    return s;
}

extern fn D_InitActors() void;

// The link points back into the finished effects array.
export fn DoomInitTables() void {
    D_InitActors();
    const gun = &S_sfx[86];
    gun.link = &S_sfx[1];
    gun.pitch = 150;
    gun.volume = 0;
}

export var S_music: [68]Song = .{
    track(null),
    track("e1m1"),
    track("e1m2"),
    track("e1m3"),
    track("e1m4"),
    track("e1m5"),
    track("e1m6"),
    track("e1m7"),
    track("e1m8"),
    track("e1m9"),
    track("e2m1"),
    track("e2m2"),
    track("e2m3"),
    track("e2m4"),
    track("e2m5"),
    track("e2m6"),
    track("e2m7"),
    track("e2m8"),
    track("e2m9"),
    track("e3m1"),
    track("e3m2"),
    track("e3m3"),
    track("e3m4"),
    track("e3m5"),
    track("e3m6"),
    track("e3m7"),
    track("e3m8"),
    track("e3m9"),
    track("inter"),
    track("intro"),
    track("bunny"),
    track("victor"),
    track("introa"),
    track("runnin"),
    track("stalks"),
    track("countd"),
    track("betwee"),
    track("doom"),
    track("the_da"),
    track("shawn"),
    track("ddtblu"),
    track("in_cit"),
    track("dead"),
    track("stlks2"),
    track("theda2"),
    track("doom2"),
    track("ddtbl2"),
    track("runni2"),
    track("dead2"),
    track("stlks3"),
    track("romero"),
    track("shawn2"),
    track("messag"),
    track("count2"),
    track("ddtbl3"),
    track("ampie"),
    track("theda3"),
    track("adrian"),
    track("messg2"),
    track("romer2"),
    track("tense"),
    track("shawn3"),
    track("openin"),
    track("evil"),
    track("ultima"),
    track("read_m"),
    track("dm2ttl"),
    track("dm2int"),
};

export var S_sfx: [109]Sound = .{
    fx("none", 0),     fx("pistol", 64),  fx("shotgn", 64),  fx("sgcock", 64),
    fx("dshtgn", 64),  fx("dbopn", 64),   fx("dbcls", 64),   fx("dbload", 64),
    fx("plasma", 64),  fx("bfg", 64),     fx("sawup", 64),   fx("sawidl", 118),
    fx("sawful", 64),  fx("sawhit", 64),  fx("rlaunc", 64),  fx("rxplod", 70),
    fx("firsht", 70),  fx("firxpl", 70),  fx("pstart", 100), fx("pstop", 100),
    fx("doropn", 100), fx("dorcls", 100), fx("stnmov", 119), fx("swtchn", 78),
    fx("swtchx", 78),  fx("plpain", 96),  fx("dmpain", 96),  fx("popain", 96),
    fx("vipain", 96),  fx("mnpain", 96),  fx("pepain", 96),  fx("slop", 78),
    fx("itemup", 78),  fx("wpnup", 78),   fx("oof", 96),     fx("telept", 32),
    fx("posit1", 98),  fx("posit2", 98),  fx("posit3", 98),  fx("bgsit1", 98),
    fx("bgsit2", 98),  fx("sgtsit", 98),  fx("cacsit", 98),  fx("brssit", 94),
    fx("cybsit", 92),  fx("spisit", 90),  fx("bspsit", 90),  fx("kntsit", 90),
    fx("vilsit", 90),  fx("mansit", 90),  fx("pesit", 90),   fx("sklatk", 70),
    fx("sgtatk", 70),  fx("skepch", 70),  fx("vilatk", 70),  fx("claw", 70),
    fx("skeswg", 70),  fx("pldeth", 32),  fx("pdiehi", 32),  fx("podth1", 70),
    fx("podth2", 70),  fx("podth3", 70),  fx("bgdth1", 70),  fx("bgdth2", 70),
    fx("sgtdth", 70),  fx("cacdth", 70),  fx("skldth", 70),  fx("brsdth", 32),
    fx("cybdth", 32),  fx("spidth", 32),  fx("bspdth", 32),  fx("vildth", 32),
    fx("kntdth", 32),  fx("pedth", 32),   fx("skedth", 32),  fx("posact", 120),
    fx("bgact", 120),  fx("dmact", 120),  fx("bspact", 100), fx("bspwlk", 100),
    fx("vilact", 100), fx("noway", 78),   fx("barexp", 60),  fx("punch", 64),
    fx("hoof", 70),    fx("metal", 70),   fx("chgun", 64),   fx("tink", 60),
    fx("bdopn", 100),  fx("bdcls", 100),  fx("itmbk", 100),  fx("flame", 32),
    fx("flamst", 32),  fx("getpow", 60),  fx("bospit", 70),  fx("boscub", 70),
    fx("bossit", 70),  fx("bospn", 70),   fx("bosdth", 70),  fx("manatk", 70),
    fx("mandth", 70),  fx("sssit", 70),   fx("ssdth", 70),   fx("keenpn", 70),
    fx("keendt", 70),  fx("skeact", 70),  fx("skesit", 70),  fx("skeatk", 70),
    fx("radio", 60),
};
