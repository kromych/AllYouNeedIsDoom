// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export type text = *[*]u8;
export type game = struct { name: text, mission: int, mode: int, title: text };
def UNKNOWN: int = 9;
def ANY_MODE: int = 4;
let catalog: [14]game = [game { name = 0: uintptr: text, title = 0: uintptr: text, ... }...];
let ready: bool = false;
let myargv: *[*]text;
@symbol("M_CheckParmWithArgs") fn option(s: text, n: int) int;
@symbol("M_FileExists") fn exists(s: text) int;
@symbol("M_StringDuplicate") fn duplicate(s: text) text;
@symbol("DoomPathSeparator") fn separator() int;
@symbol("DoomJoin") fn join(parts: *[*]text, count: size) text;
@symbol("strcasecmp") fn compare(a: text, b: text) int;
@symbol("malloc") fn allocate(n: size) *[*]nullable *game;
@symbol("free") fn release(s: *opaque) void;
@symbol("I_Error") fn fail(msg: text, ...) never;
@symbol("puts") fn puts(s: text) int;
@symbol("printf") fn print(s: text, ...) int;
fn cstr(s: str) text = *(&s: *text);

fn entry(name: str, mission: int, mode: int, title: str) game = game {
	name = cstr(name), mission = mission, mode = mode, title = cstr(title),
};

fn init() void = {
	if (ready) return;
	catalog[0] = entry("doom2.wad\0", 1, 2, "Doom II\0");
	catalog[1] = entry("plutonia.wad\0", 3, 2, "Final Doom: Plutonia Experiment\0");
	catalog[2] = entry("tnt.wad\0", 2, 2, "Final Doom: TNT: Evilution\0");
	catalog[3] = entry("doom.wad\0", 0, 3, "Doom\0");
	catalog[4] = entry("doom1.wad\0", 0, 0, "Doom Shareware\0");
	catalog[5] = entry("chex.wad\0", 4, 0, "Chex Quest\0");
	catalog[6] = entry("hacx.wad\0", 5, 2, "Hacx\0");
	catalog[7] = entry("freedm.wad\0", 1, 2, "FreeDM\0");
	catalog[8] = entry("freedoom2.wad\0", 1, 2, "Freedoom: Phase 2\0");
	catalog[9] = entry("freedoom1.wad\0", 0, 3, "Freedoom: Phase 1\0");
	catalog[10] = entry("heretic.wad\0", 6, 3, "Heretic\0");
	catalog[11] = entry("heretic1.wad\0", 6, 0, "Heretic Shareware\0");
	catalog[12] = entry("hexen.wad\0", 7, 2, "Hexen\0");
	catalog[13] = entry("strife1.wad\0", 8, 2, "Strife\0");
	ready = true;
};

let game_dir: nullable *[*]u8 = null;
export @symbol("D_SetGameDirectory") fn set_dir(path: text) void = {
	game_dir = path;
};

fn beside(name: text) nullable *[*]u8 = {
	if (game_dir == null) return null;
	const parts: [2]text = [game_dir as *[*]u8, name];
	const path = join(&parts, 2);
	if (exists(path) != 0) return path;
	release(path);
	return null;
};

@symbol("DoomSearchPath") fn search(name: text, dir: text, paths: text) nullable *[*]u8;
export @symbol("D_FindWADByName") fn find(name: text) nullable *[*]u8 = {
	if (name[0] == 0) return null;
	if (exists(name) != 0) return name;
	for (let i = 0z; name[i] != 0; i += 1)
		if (name[i] == 47 || name[i] == 92 || name[i] == 58) return null;
	const path = beside(name);
	if (path != null) return path;
	return search(name, cstr("DOOMWADDIR\0"), cstr("DOOMWADPATH\0"));
};

export @symbol("D_TryFindWADByName") fn try_find(name: text) text = {
	const path = find(name);
	if (path == null) return name;
	return path as *[*]u8;
};

fn allowed(g: *game, mask: int) bool = (mask & (1 << g.mission)) != 0;
fn identify(path: text, mask: int) int = {
	const sep = separator(): u8;
	let start = 0z;
	for (let i = 0z; path[i] != 0; i += 1)
		if (path[i] == sep) start = i+1;
	for (let i = 0z; i < len(catalog); i += 1) {
		const g = &catalog[i];
		if (allowed(g, mask) && compare(&path[start]: text, g.name) == 0)
			return g.mission;
	};
	return UNKNOWN;
};

export @symbol("D_FindIWAD") fn select_game(mask: int, mission: *int) nullable *[*]u8 = {
	init();
	const pos = option(cstr("-iwad\0"), 1);
	if (pos == 0 && option(cstr("-iwad\0"), 0) != 0) fail(cstr("-iwad requires a filename\0"));
	if (pos != 0) {
		const path = find(myargv[pos+1]);
		if (path == null) fail(cstr("IWAD file '%s' not found!\0"), myargv[pos+1]);
		*mission = identify(path as *[*]u8, mask);
		return path;
	};
	puts(cstr("-iwad not specified, trying a few iwad names\0"));
	for (let i = 0z; i < len(catalog); i += 1) {
		const g = &catalog[i];
		if (!allowed(g, mask)) continue;
		print(cstr("Trying IWAD file:%s\n\0"), g.name);
		if (exists(g.name) != 0) {
			*mission = g.mission;
			return duplicate(g.name);
		};
	};
	if (game_dir != null) for (let i = 0z; i < len(catalog); i += 1) {
		const g = &catalog[i];
		if (!allowed(g, mask)) continue;
		const path = beside(g.name);
		if (path != null) {
			*mission = g.mission;
			return path;
		};
	};
	return null;
};

export @symbol("D_FindAllIWADs") fn all(mask: int) *[*]nullable *game = {
	init();
	const list = allocate(size(*game)*(len(catalog)+1));
	let count = 0z;
	for (let i = 0z; i < len(catalog); i += 1) {
		const g = &catalog[i];
		if (allowed(g, mask) && exists(g.name) != 0) {
			list[count] = g;
			count += 1;
		};
	};
	list[count] = null;
	return list;
};

fn suggest(mission: int, mode: int, title: bool) text = {
	init();
	for (let i = 0z; i < len(catalog); i += 1) {
		const g = &catalog[i];
		if (g.mission == mission && (mode == g.mode || mode < 0))
			return if (title) g.title else g.name;
	};
	return if (title) cstr("Unknown game?\0") else cstr("unknown.wad\0");
};
export @symbol("D_SaveGameIWADName") fn save_name(mission: int) text = suggest(mission, -1, false);
export @symbol("D_SuggestIWADName") fn filename(mission: int, mode: int) text =
	suggest(mission, mode, false);
export @symbol("D_SuggestGameName") fn title(mission: int, mode: int) text =
	suggest(mission, if (mode == ANY_MODE) -1 else mode, true);
