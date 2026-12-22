// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
// One ring slot holds commands and presence flags for up to eight players.
def BACKUP: int = 128;
export type command = struct {
	forward: i8, side: i8, turn: i16, chat: u8, buttons: u8,
	check: u8, extra: u8, inventory: int, look: u8, artifact: u8,
};
export type batch = struct { cmds: [8]command, active: [8]int };
export type hooks = struct {
	events: *fn() void, build: *fn(cmd: *command, tic: int) void,
	run: *fn(cmds: *[8]command, active: *[8]int) void, menu: *fn() void,
};
export type connection = struct {
	mode: int, mission: int, low_res: int, observer: int,
	capacity: int, freedoom: int, wad: [20]u8, patch: [20]u8, player_class: int,
};
export type settings = struct {
	dup: int, extra: int, deathmatch: int, episode: int, no_monsters: int,
	fast: int, respawn: int, map: int, skill: int, version: int, low_res: int,
	sync: int, limit: int, save: int, random: int, count: int, local: int, classes: [8]int,
};

export let gametic: int = 0;
export let ticdup: int = 0;
export let singletics: int = 0;
export let offsetms: int = 0;
export let lasttime: int = 0;
let drone: int;
let net_client_connected: int;
@symbol("I_GetTimeMS") fn millis() int;
@symbol("I_GetTime") fn ticks() int;
@symbol("I_Sleep") fn sleep(ms: int) void;
@symbol("I_StartTic") fn poll() void;
@symbol("I_Error") fn fail(msg: *[*]u8, ...) never;
@symbol("I_AtExit") fn at_exit(f: *fn() void, on_error: int) void;
@symbol("puts") fn print(s: *[*]u8) int;
fn cstr(s: str) *[*]u8 = *(&s: **[*]u8);

let callbacks: nullable *hooks = null;
let ring: [128]batch = [batch { ... }...];
let made: int = 0;
let received: int = 0;
let single_class: int = 0;
let new_sync: bool = true;
let skip: int = 0;
let previous: int = 0;
let playing: [8]int = [0...];
let frame: int = 0;
let ahead: [4]bool = [false...];
let old_count: int = 0;

export @symbol("D_RegisterLoopCallbacks") fn register(h: *hooks) void = {
	callbacks = h;
};

export @symbol("D_QuitNetGame") fn quit() void = void;

export @symbol("D_InitNetGame") fn connect(info: *connection) int = {
	at_exit(&quit, 1);
	single_class = info.player_class;
	return 0;
};

export @symbol("D_StartNetGame") fn start(s: *settings, ready: nullable *opaque) void = {
	_ = ready;
	s.local = 0;
	s.count = 1;
	s.classes[0] = single_class;
	s.sync = 0;
	s.extra = 1;
	s.dup = 1;
	ticdup = s.dup;
	new_sync = false;
};

fn now() int = {
	let ms = millis();
	if (new_sync) ms += offsetms / 65536;
	return ms * 35 / 1000 / ticdup;
};

export @symbol("D_StartGameLoop") fn begin() void = { lasttime = now(); };

fn build() bool = {
	const h = callbacks as *hooks;
	const current = gametic / ticdup;
	poll();
	h.events();
	h.menu();
	if (drone != 0) return false;
	const limit = if (!new_sync) 5 else if (net_client_connected == 0) 3 else 9;
	if (made - current >= limit) return false;
	let cmd = command { ... };
	h.build(&cmd, made);
	const slot = &ring[made % BACKUP];
	slot.cmds[0] = cmd;
	slot.active[0] = 1;
	made += 1;
	return true;
};

export @symbol("NetUpdate") fn update() void = {
	if (singletics != 0) return;
	const time = now();
	let count = time - lasttime - skip;
	lasttime = time;
	skip = if (count < 0) -count else 0;
	for (count > 0; count -= 1) {
		if (!build()) break;
	};
};

export @symbol("D_ReceiveTic") fn receive(cmds: nullable *[8]command,
		mask: nullable *[8]int) void = {
	if (cmds == null && mask == null) {
		if (drone != 0) fail(cstr("Disconnected from server in drone mode.\0"));
		print(cstr("Disconnected from server.\0"));
		return;
	};
	const slot = &ring[received % BACKUP];
	for (let i = 0; i < 8; i += 1) {
		if (i == 0 && drone == 0) continue;
		slot.cmds[i] = (cmds as *[8]command)[i];
		slot.active[i] = (mask as *[8]int)[i];
	};
	received += 1;
};

fn synchronize() void = {
	frame += 1;
	if (playing[0] != 0) return;
	for (let i = 1; i < 8; i += 1) {
		if (playing[i] == 0) continue;
		if (made <= received) lasttime -= 1;
		ahead[frame & 3] = old_count > received;
		old_count = made;
		if (ahead[0] && ahead[1] && ahead[2] && ahead[3]) skip = 1;
		return;
	};
};

fn active() bool = {
	if (drone == 0) return true;
	if (net_client_connected == 0) return false;
	for (let i = 0; i < 8; i += 1) {
		if (playing[i] != 0) return true;
	};
	return false;
};

export @symbol("TryRunTics") fn run() void = {
	const entered = ticks() / ticdup;
	const elapsed = entered - previous;
	previous = entered;
	if (singletics != 0) {
		build();
	} else {
		update();
	};

	let low = made;
	let count = low - gametic / ticdup;
	if (!new_sync) {
		if (elapsed < count - 1) count = elapsed + 1
		else if (elapsed < count) count = elapsed;
		if (net_client_connected != 0) synchronize();
	};
	if (count < 1) count = 1;
	for (!active() || low < gametic / ticdup + count) {
		update();
		low = made;
		if (low < gametic / ticdup) fail(cstr("TryRunTics: lowtic < gametic\0"));
		if (ticks() / ticdup > entered) return;
		sleep(1);
	};

	for (count > 0; count -= 1) {
		if (!active()) return;
		const slot = &ring[(gametic / ticdup) % BACKUP];
		if (net_client_connected == 0) {
			for (let j = 1; j < 8; j += 1) slot.active[j] = 0;
		};
		for (let i = 0; i < ticdup; i += 1) {
			if (gametic / ticdup > low) fail(cstr("gametic>lowtic\0"));
			playing = slot.active;
			const h = callbacks as *hooks;
			h.run(&slot.cmds, &slot.active);
			gametic += 1;
			// Repeated tics must not re-send chat or special actions.
			for (let j = 0; j < 8; j += 1) {
				const cmd = &slot.cmds[j];
				cmd.chat = 0;
				if (cmd.buttons & 0x80 != 0) cmd.buttons = 0;
			};
		};
		update();
	};
};

// The DOOM callbacks use four of the eight command slots.
type layer = struct { state: nullable *opaque, values: [3]int };
type player = struct {
	body: uintptr, stats: [55]int, message: nullable *[*]u8,
	counts: [2]int, attacker: uintptr, colors: [3]int,
	layers: [2]layer, secret: int,
};
let players: [4]player;
let playeringame: [4]int;
let gamemode: int;
let gamemission: int;
let gameversion: int;
let viewangleoffset: uint;
let consoleplayer: int;
let deathmatch: int;
let startepisode: int;
let startmap: int;
let startskill: int;
let startloadgame: int;
let lowres_turn: int;
let nomonsters: int;
let fastparm: int;
let respawnparm: int;
let timelimit: int;
let netgame: int;
let autostart: int;
let demorecording: int;
let demoplayback: int;
let advancedemo: int;
export let netcmds: nullable *[8]command = null;
let notice: [80]u8 = [0...];
@symbol("M_CheckParm") fn option(s: *[*]u8) int;
@symbol("M_StringCopy") fn copy(dst: *[*]u8, src: *[*]u8, n: size) int;
@symbol("W_Checksum") fn checksum(out: *[20]u8) void;
@symbol("W_CheckNumForName") fn lookup(s: *[*]u8) int;
@symbol("D_ProcessEvents") fn process() void;
@symbol("G_BuildTiccmd") fn sample(cmd: *command, tic: int) void;
@symbol("G_CheckDemoStatus") fn check_demo() int;
@symbol("D_DoAdvanceDemo") fn advance() void;
@symbol("G_Ticker") fn tick_game() void;
@symbol("M_Ticker") fn tick_menu() void;
@symbol("DoomPlayerLog") fn describe(skill: int, mode: int, map: int,
		episode: int, id: int, count: int) void;
@symbol("DoomTimeLimitLog") fn minutes(n: int) void;

fn play(cmds: *[8]command, mask: *[8]int) void = {
	for (let i = 0; i < 4; i += 1) {
		if (demoplayback != 0 || playeringame[i] == 0 || mask[i] != 0) continue;
		copy(&notice, cstr("Player 1 left the game\0"), len(notice));
		notice[7] += i: u8;
		playeringame[i] = 0;
		players[consoleplayer].message = &notice;
		if (demorecording != 0) check_demo();
	};
	netcmds = cmds;
	if (advancedemo != 0) advance();
	tick_game();
};

let game_hooks: hooks = hooks { events = &process, build = &sample, run = &play, menu = &tick_menu };

fn reduced() int = if (option(cstr("-record\0")) > 0 &&
	option(cstr("-longtics\0")) == 0) 1 else 0;

export @symbol("D_ConnectNetGame") fn setup() void = {
	let info = connection {
		capacity = 4, mode = gamemode, mission = gamemission, low_res = reduced(), ...
	};
	if (option(cstr("-left\0")) > 0) {
		viewangleoffset = 0x40000000;
		info.observer = 1;
	};
	if (option(cstr("-right\0")) > 0) {
		viewangleoffset = 0xc0000000;
		info.observer = 1;
	};
	checksum(&info.wad);
	if (lookup(cstr("FREEDOOM\0")) >= 0) info.freedoom = 1;
	netgame = connect(&info);
	if (option(cstr("-solo-net\0")) > 0) netgame = 1;
};

export @symbol("D_CheckNetGame") fn launch() void = {
	if (netgame != 0) autostart = 1;
	register(&game_hooks);
	let s = settings {
		deathmatch = deathmatch, episode = startepisode, map = startmap,
		skill = startskill, save = startloadgame, version = gameversion,
		no_monsters = nomonsters, fast = fastparm, respawn = respawnparm,
		limit = timelimit, low_res = reduced(), ...
	};
	start(&s, null);
	deathmatch = s.deathmatch;
	startepisode = s.episode;
	startmap = s.map;
	startskill = s.skill;
	startloadgame = s.save;
	lowres_turn = s.low_res;
	nomonsters = s.no_monsters;
	fastparm = s.fast;
	respawnparm = s.respawn;
	timelimit = s.limit;
	consoleplayer = s.local;
	if (lowres_turn != 0)
		print(cstr("NOTE: Turning resolution is reduced; this is probably because there is a client recording a Vanilla demo.\0"));
	for (let i = 0; i < 4; i += 1) playeringame[i] = if (i < s.count) 1 else 0;
	describe(startskill, deathmatch, startmap, startepisode, consoleplayer + 1, s.count);
	if (timelimit <= 0 || deathmatch == 0) return;
	if (timelimit == 20 && option(cstr("-avg\0")) != 0) {
		print(cstr("Austin Virtual Gaming: Levels will end after 20 minutes\0"));
	} else minutes(timelimit);
};
