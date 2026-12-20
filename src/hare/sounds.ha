// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export type song = struct {
	name: nullable *[*]const u8, lump: int,
	data: nullable *opaque, handle: nullable *opaque,
};
export type effect = struct {
	tag: nullable *opaque, name: [9]u8, priority: int,
	link: nullable *effect, pitch: int, volume: int, usefulness: int,
	lump: int, channels: int, driver: nullable *opaque,
};

export let S_music: [68]song = [song { ... }...];
export let S_sfx: [109]effect = [effect { ... }...];

export @symbol("D_InitSounds") fn init_sounds() void = {
	// Track zero is silence. The first 27 tracks follow episode order.
	const tracks: [67]str = [
		"e1m1\0", "e1m2\0", "e1m3\0", "e1m4\0", "e1m5\0", "e1m6\0", "e1m7\0", "e1m8\0", "e1m9\0",
		"e2m1\0", "e2m2\0", "e2m3\0", "e2m4\0", "e2m5\0", "e2m6\0", "e2m7\0", "e2m8\0", "e2m9\0",
		"e3m1\0", "e3m2\0", "e3m3\0", "e3m4\0", "e3m5\0", "e3m6\0", "e3m7\0", "e3m8\0", "e3m9\0",
		"inter\0", "intro\0", "bunny\0", "victor\0", "introa\0",
		"runnin\0", "stalks\0", "countd\0", "betwee\0", "doom\0", "the_da\0", "shawn\0",
		"ddtblu\0", "in_cit\0", "dead\0", "stlks2\0", "theda2\0", "doom2\0", "ddtbl2\0",
		"runni2\0", "dead2\0", "stlks3\0", "romero\0", "shawn2\0", "messag\0", "count2\0",
		"ddtbl3\0", "ampie\0", "theda3\0", "adrian\0", "messg2\0", "romer2\0", "tense\0",
		"shawn3\0", "openin\0", "evil\0", "ultima\0", "read_m\0", "dm2ttl\0", "dm2int\0",
	];
	for (let i = 0z; i < len(tracks); i += 1) {
		S_music[i+1].name = *(&tracks[i]: **[*]const u8);
	};

	const names: [109]str = [
		"none", "pistol", "shotgn", "sgcock", "dshtgn", "dbopn", "dbcls", "dbload",
		"plasma", "bfg", "sawup", "sawidl", "sawful", "sawhit", "rlaunc", "rxplod",
		"firsht", "firxpl", "pstart", "pstop", "doropn", "dorcls", "stnmov", "swtchn",
		"swtchx", "plpain", "dmpain", "popain", "vipain", "mnpain", "pepain", "slop",
		"itemup", "wpnup", "oof", "telept", "posit1", "posit2", "posit3", "bgsit1",
		"bgsit2", "sgtsit", "cacsit", "brssit", "cybsit", "spisit", "bspsit", "kntsit",
		"vilsit", "mansit", "pesit", "sklatk", "sgtatk", "skepch", "vilatk", "claw",
		"skeswg", "pldeth", "pdiehi", "podth1", "podth2", "podth3", "bgdth1", "bgdth2",
		"sgtdth", "cacdth", "skldth", "brsdth", "cybdth", "spidth", "bspdth", "vildth",
		"kntdth", "pedth", "skedth", "posact", "bgact", "dmact", "bspact", "bspwlk",
		"vilact", "noway", "barexp", "punch", "hoof", "metal", "chgun", "tink",
		"bdopn", "bdcls", "itmbk", "flame", "flamst", "getpow", "bospit", "boscub",
		"bossit", "bospn", "bosdth", "manatk", "mandth", "sssit", "ssdth", "keenpn",
		"keendt", "skeact", "skesit", "skeatk", "radio",
	];
	const priority: [109]int = [
		  0, 64, 64, 64, 64, 64, 64, 64,
		 64, 64, 64,118, 64, 64, 64, 70,
		 70, 70,100,100,100,100,119, 78,
		 78, 96, 96, 96, 96, 96, 96, 78,
		 78, 78, 96, 32, 98, 98, 98, 98,
		 98, 98, 98, 94, 92, 90, 90, 90,
		 90, 90, 90, 70, 70, 70, 70, 70,
		 70, 32, 32, 70, 70, 70, 70, 70,
		 70, 70, 70, 32, 32, 32, 32, 32,
		 32, 32, 32,120,120,120,100,100,
		100, 78, 60, 64, 70, 70, 64, 60,
		100,100,100, 32, 32, 60, 70, 70,
		 70, 70, 70, 70, 70, 70, 70, 70,
		 70, 70, 70, 70, 60,
	];
	for (let i = 0z; i < len(names); i += 1) {
		const fx = &S_sfx[i];
		const src = *(&names[i]: **[*]const u8);
		for (let j = 0z; j < len(names[i]); j += 1) fx.name[j] = src[j];
		fx.priority = priority[i];
		fx.pitch = -1;
		fx.volume = -1;
		fx.channels = -1;
	};
	// The chaingun reuses the pistol sample at a higher pitch.
	S_sfx[86].link = &S_sfx[1];
	S_sfx[86].pitch = 150;
	S_sfx[86].volume = 0;
};
