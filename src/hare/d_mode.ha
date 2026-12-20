// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def DOOM: int = 0;
def DOOM2: int = 1;
def TNT: int = 2;
def PLUTONIA: int = 3;
def CHEX: int = 4;
def HACX: int = 5;
def HERETIC: int = 6;
def HEXEN: int = 7;
def STRIFE: int = 8;

def SHAREWARE: int = 0;
def REGISTERED: int = 1;
def COMMERCIAL: int = 2;
def RETAIL: int = 3;

// Number of maps in each episode, including Heretic's hidden episodes.
fn maps(mission: int, mode: int, episode: int) int = {
	if (episode < 1) return 0;
	switch (mission) {
	case DOOM, HERETIC =>
		switch (mode) {
		case SHAREWARE => if (episode == 1) return 9;
		case REGISTERED =>
			if (episode <= 3) return 9;
			if (mission == HERETIC && episode == 4) return 1;
		case RETAIL =>
			if (episode <= 4) return 9;
			if (mission == HERETIC && episode == 5) return 9;
			if (mission == HERETIC && episode == 6) return 3;
		case => void;
		};
	case CHEX => if (mode == SHAREWARE && episode == 1) return 5;
	case DOOM2, TNT, PLUTONIA, HACX =>
		if (mode == COMMERCIAL && episode == 1) return 32;
	case HEXEN => if (mode == COMMERCIAL && episode == 1) return 60;
	case STRIFE => if (mode == COMMERCIAL && episode == 1) return 34;
	case => void;
	};
	return 0;
};

export @symbol("D_ValidGameMode") fn valid_mode(mission: int, mode: int) int =
	if (maps(mission, mode, 1) > 0) 1 else 0;

export @symbol("D_ValidEpisodeMap") fn valid_map(mission: int, mode: int,
		episode: int, map: int) int =
	if (map > 0 && map <= maps(mission, mode, episode)) 1 else 0;

export @symbol("D_GetNumEpisodes") fn episodes(mission: int, mode: int) int = {
	let count = 0;
	for (maps(mission, mode, count + 1) > 0) count += 1;
	return count;
};

export @symbol("D_ValidGameVersion") fn valid_version(mission: int, version: int) int = {
	const valid = switch (mission) {
	case DOOM, DOOM2, TNT, PLUTONIA, CHEX, HACX => yield version >= 4 && version <= 9;
	case HERETIC => yield version == 10;
	case HEXEN => yield version == 11;
	case STRIFE => yield version == 12 || version == 13;
	case => yield false;
	};
	return if (valid) 1 else 0;
};

export @symbol("D_IsEpisodeMap") fn episodic(mission: int) int =
	if (mission == DOOM || mission == HERETIC || mission == CHEX) 1 else 0;

export @symbol("D_GameMissionString") fn name(mission: int) *[*]u8 = {
	const names: [9]str = [
		"doom\0", "doom2\0", "tnt\0", "plutonia\0", "chex\0",
		"hacx\0", "heretic\0", "hexen\0", "strife\0",
	];
	const s = if (mission >= 0 && mission < 9) names[mission] else "none\0";
	return *(&s: **[*]u8);
};

// Initial game identity before an IWAD has been selected.
export let gamemode: int = 4; // indetermined
export let gamemission: int = DOOM;
export let gameversion: int = 8; // exe_final2
export let gamedescription: nullable *[*]u8 = null;
export let modifiedgame: int = 0;
