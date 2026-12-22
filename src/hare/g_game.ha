// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def UNIT: int = 65536;
export type point = struct { x: i16, y: i16, angle: i16, kind: i16, options: i16 };
export type info = struct {
	id: int, spawn: int, health: int, see: int, greeting: int, wait: int,
	attack: int, pain: int, chance: int, hurt: int, melee: int, missile: int,
	death: int, extreme: int, cry: int, speed: int, radius: int, height: int,
	mass: int, damage: int, active_sound: int, flags: int, raise: int,
};
export type state = struct {
	sprite: int, frame: int, tics: int, action: uintptr, next: int, misc: [2]int,
};
export type sector = struct { floor: int, ceiling: int, flat: i16, sky: i16 };
export type actor = struct {
	prev: nullable *actor, next: nullable *actor, action: uintptr,
	x: int, y: int, z: int, links: [2]uintptr, angle: uint,
	sprite: int, frame: int, blocks: [2]uintptr, area: **sector,
	floor: int, ceiling: int, radius: int, height: int, mx: int, my: int, mz: int,
	valid: int, kind: int, stats: *info, tics: int, state: nullable *state,
	flags: int, health: int, direction: int, moves: int, target: nullable *actor,
	reaction: int, threshold: int, player: nullable *player,
	lastlook: int, start: point, tracer: nullable *actor,
};
let states: [967]state;
let mobjinfo: [137]info;
let playerstarts: [4]point;
let deathmatchstarts: [10]point;
let deathmatch_p: *point;
def BACKUP: int = 128;
export type command = struct {
	forward: i8, side: i8, turn: i16, chat: u8, buttons: u8,
	check: u8, extra: u8, inventory: int, look: u8, artifact: u8,
};
export type score = struct {
	active: int, kills: int, items: int, secrets: int, time: int,
	frags: [4]int, score: int,
};
export type level = struct {
	episode: int, secret: int, last: int, next: int,
	kills: int, items: int, secrets: int, frags: int,
	par: int, local: int, players: [4]score,
};
export type text = *[*]u8;
fn cstr(s: str) text = *(&s: *text);
export type event = struct { kind: int, code: int, key: int, axes: [2]int };
let key_right: int;
let key_left: int;
let key_up: int;
let key_down: int;
let key_strafeleft: int;
let key_straferight: int;
let key_fire: int;
let key_use: int;
let key_strafe: int;
@symbol("DesktopPreference") fn preference(i: int, fallback: int) int;
let key_speed: int;
let key_pause: int;
let dclick_use: int;
let mousebfire: int;
let mousebstrafe: int;
let mousebforward: int;
let mousebstrafeleft: int;
let mousebstraferight: int;
let mousebbackward: int;
let mousebuse: int;
let mousebprevweapon: int;
let mousebnextweapon: int;
let joybfire: int;
let joybstrafe: int;
let joybuse: int;
let joybspeed: int;
let joybstrafeleft: int;
let joybstraferight: int;
let joybprevweapon: int;
let joybnextweapon: int;
let key_weapon1: int;
let key_weapon2: int;
let key_weapon3: int;
let key_weapon4: int;
let key_weapon5: int;
let key_weapon6: int;
let key_weapon7: int;
let key_weapon8: int;
let key_prevweapon: int;
let key_nextweapon: int;
let key_demo_quit: int;
let key_spy: int;

export type layer = struct { state: nullable *opaque, values: [3]int };
export type player = struct {
	body: nullable *actor, life: int, cmd: command,
	view: [4]int, health: int, armor: int, protection: int, powers: [6]int, keys: [6]int,
	backpack: int, frags: [4]int, ready: int, pending: int, owned: [9]int,
	ammo: [4]int, limits: [4]int, attack: int, using: int, cheats: int, refire: int,
	kills: int, items: int, secrets: int, message: nullable *[*]u8,
	damage: int, bonus: int, attacker: nullable *actor, extra: int, color: int,
	skin: int, layers: [2]layer, secret: int,
};

export let gameaction = 0;
export let gamestate = 0;
export let gameskill = 0;
export let respawnmonsters = 0;
export let gameepisode = 0;
export let gamemap = 0;
export let timelimit = 0;
export let paused = 0;
export let sendpause = 0;
export let sendsave = 0;
export let usergame = 0;
export let timingdemo = 0;
export let nodrawers = 0;
export let viewactive = 0;
export let deathmatch = 0;
export let netgame = 0;
export let playeringame: [4]int = [0...];
export let players: [4]player = [player { ... }...];
export let consoleplayer = 0;
export let displayplayer = 0;
export let levelstarttic = 0;
export let totalkills = 0;
export let totalitems = 0;
export let totalsecret = 0;
export let demorecording = 0;
export let longtics = 0;
export let lowres_turn = 0;
export let demoplayback = 0;
export let netdemo = 0;
export let demobuffer = 0: uintptr: text;
export let demo_p = 0: uintptr: text;
export let demoend = 0: uintptr: text;
export let singledemo = 0;
export let precache = 1;
export let testcontrols = 0;
export let testcontrols_mousespeed = 0;
export let wminfo = level { ... };
export let forwardmove: [2]int = [25,50];
export let sidemove: [2]int = [24,40];
export let angleturn: [3]int = [640,1280,320];
export let mousex = 0;
export let mousey = 0;
export let bodyqueslot = 0;
export let vanilla_savegame_limit = 1;
export let vanilla_demo_limit = 1;
let gamemode: int;
let gamemission: int;
let gameversion: int;
let wipegamestate: int;
let automapactive: int;
let respawnparm: int;
let fastparm: int;
let nomonsters: int;
let singletics: int;
let leveltime: int;
let gametic: int;
let ticdup: int;
let netcmds: *[8]command;
let mouseSensitivity: int;
let skyflatnum: int;
let skytexture: int;
let setsizeneeded: int;
let maxammo: [4]int;
let rndindex: int;
let finesine: [10240]int;
let finetangent: [4096]int;
let save_stream: nullable *opaque;
let savegame_error: int;
let myargv: *[*]text;
let player_names: [4]text;

let old_state = 0;
let turbo: [4]bool = [false...];
let notice: [80]u8 = [0...];
let consistency: [4][128]u8 = [[0...]...];
let bodies: [32]nullable *actor = [null...];
let secret_exit = false;
let pending_skill = 0;
let pending_ep = 0;
let pending_map = 0;
let savename: [4096]u8 = [0...];
let description: [32]u8 = [0...];
let slot = 0;
let demo_name = 0: uintptr: text;
let play_name = 0: uintptr: text;
let start_time = 0;
let keys: [256]bool = [false...];
let mouse = 0;
let joy = 0;
let joy_x = 0;
let joy_y = 0;
let joy_side = 0;
let turn_held = 0;
let carry: i16 = 0;
let next_weapon = 0;
type click = struct { held: bool, age: int, times: int };
let move_click = click { ... };
let strafe_click = click { ... };

@symbol("P_SetupLevel") fn setup(ep: int, map: int, mask: int, skill: int) void;
@symbol("P_SpawnPlayer") fn spawn_player(start: *point) void;
@symbol("P_SpawnMobj") fn spawn(x: int, y: int, z: int, kind: int) *actor;
@symbol("P_RemoveMobj") fn remove_actor(m: nullable *actor) void;
@symbol("P_CheckPosition") fn check(m: *actor, x: int, y: int) int;
@symbol("P_Random") fn random() int;
@symbol("M_ClearRandom") fn reset_random() void;
@symbol("R_PointInSubsector") fn subsector(x: int, y: int) **sector;
@symbol("R_FlatNumForName") fn flat(name: text) int;
@symbol("R_TextureNumForName") fn texture(name: text) int;
@symbol("R_ExecuteSetViewSize") fn resize() void;
@symbol("R_FillBackScreen") fn backdrop() void;
@symbol("S_StartSound") fn sound(m: *actor, id: int) void;
@symbol("S_PauseSound") fn pause() void;
@symbol("S_ResumeSound") fn resume() void;
@symbol("M_StartControlPanel") fn panel() void;
@symbol("HU_dequeueChatChar") fn chat() u8;
@symbol("HU_Responder") fn hud_event(ev: *event) int;
@symbol("ST_Responder") fn bar_event(ev: *event) int;
@symbol("AM_Responder") fn map_event(ev: *event) int;
@symbol("F_Responder") fn finale_event(ev: *event) int;
@symbol("P_Ticker") fn simulate() void;
@symbol("ST_Ticker") fn bar_tick() void;
@symbol("AM_Ticker") fn map_tick() void;
@symbol("HU_Ticker") fn hud_tick() void;
@symbol("WI_Ticker") fn stats_tick() void;
@symbol("F_Ticker") fn finale_tick() void;
@symbol("D_PageTicker") fn page_tick() void;
@symbol("D_AdvanceDemo") fn advance() void;
@symbol("AM_Stop") fn stop_map() void;
@symbol("F_StartFinale") fn finale() void;
@symbol("WI_Start") fn intermission(wb: *level) void;
@symbol("WI_End") fn end_stats() void;
@symbol("StatCopy") fn record_stats(wb: *level) void;
@symbol("V_ScreenShot") fn capture(pattern: text) void;
@symbol("Z_CheckHeap") fn check_heap() void;
@symbol("Z_Malloc") fn alloc_bytes(n: int, tag: int, user: nullable *opaque) text;
@symbol("Z_Free") fn release(p: text) void;
@symbol("W_CacheLumpName") fn lump(name: text, tag: int) text;
@symbol("W_CheckNumForName") fn find(name: text) int;
@symbol("W_LumpLength") fn lump_length(n: int) int;
@symbol("W_ReleaseLumpName") fn drop(name: text) void;
@symbol("I_Error") fn fail(msg: text, ...) never;
@symbol("I_GetTime") fn time() int;
@symbol("I_Quit") fn quit() void;
@symbol("M_StringCopy") fn copy(dst: text, src: text, n: size) int;
@symbol("M_CheckParm") fn option(name: text) int;
@symbol("M_CheckParmWithArgs") fn argument(name: text, n: int) int;
@symbol("M_WriteFile") fn write(name: text, bytes: text, n: int) int;
@symbol("DoomTempPath") fn temporary(name: text) text;
@symbol("DoomSealFile") fn seal(f: *opaque) int;
@symbol("DoomCheckFile") fn valid_file(f: *opaque) int;
@symbol("D_StartTitle") fn title_screen() void;
@symbol("D_DoAdvanceDemo") fn advance_title() void;
@symbol("free") fn dispose(s: text) void;
@symbol("puts") fn puts(s: text) int;
@symbol("DoomFormatText") fn format(p: text, n: size, fmt: text, s: text) void;
@symbol("fopen") fn open(path: text, mode: text) nullable *opaque;
@symbol("fclose") fn close(f: *opaque) int;
@symbol("ftell") fn tell(f: *opaque) size;
@symbol("remove") fn unlink(path: text) int;
@symbol("DoomReplaceFile") fn replace(old: text, new: text) int;
@symbol("memcpy") fn copy_bytes(dst: *opaque, src: *opaque, n: size) *opaque;
@symbol("memset") fn zero(p: *opaque, c: int, n: size) *opaque;
@symbol("strlen") fn length(p: text) size;
@symbol("atoi") fn integer(p: text) int;
@symbol("P_SaveGameFile") fn save_path(i: int) text;
@symbol("P_ReadSaveGameHeader") fn read_header() int;
@symbol("P_ReadSaveGameEOF") fn read_end() int;
@symbol("P_WriteSaveGameHeader") fn write_header(s: text) void;
@symbol("P_WriteSaveGameEOF") fn write_end() void;
@symbol("P_ArchivePlayers") fn save_players() void;
@symbol("P_ArchiveWorld") fn save_world() void;
@symbol("P_ArchiveThinkers") fn save_thinkers() void;
@symbol("P_ArchiveSpecials") fn save_specials() void;
@symbol("P_UnArchivePlayers") fn load_players() void;
@symbol("P_UnArchiveWorld") fn load_world() void;
@symbol("P_UnArchiveThinkers") fn load_thinkers() void;
@symbol("P_UnArchiveSpecials") fn load_specials() void;

fn down(k: int) bool = k >= 0 && k < 256 && keys[k];
fn pressed(k: int) int = if (down(k)) 1 else 0;
fn button(mask: int, b: int) bool = b >= 0 && b < 32 && (mask & (1 << b)) != 0;
fn axis(n: int) int = if (n < 0) -1 else if (n > 0) 1 else 0;
fn clamp(n: int, bound: int) int = if (n < -bound) -bound else if (n > bound) bound else n;

fn available(p: *player, weapon: int) bool = {
	if (weapon == 8 && (gamemission == 0 || gamemission == 4)) return false;
	if ((weapon == 5 || weapon == 6) && gamemission == 0 && gamemode == 0) return false;
	if (weapon == 0 && p.owned[7] != 0 && p.powers[1] == 0) return false;
	return p.owned[weapon] != 0;
};

fn weapon_key() int = {
	if (gamestate == 0 && next_weapon != 0) {
		const order: [9]int = [0,7,1,2,8,3,4,5,6];
		const p = &players[consoleplayer];
		const current = if (p.pending == 10) p.ready else p.pending;
		let i = 0;
		for (i < 9 && order[i] != current) i += 1;
		for (let step = 0; step < 9; step += 1) {
			i = (i+9+next_weapon)%9;
			if (available(p,order[i])) break;
		};
		return switch (order[i]) { case 7 => yield 0; case 8 => yield 2; case => yield order[i]; };
	};
	const bindings = [key_weapon1,key_weapon2,key_weapon3,key_weapon4,
		key_weapon5,key_weapon6,key_weapon7,key_weapon8];
	for (let i = 0; i < 8; i += 1) {
		if (down(bindings[i])) return i;
	};
	return -1;
};

fn double_click(c: *click, pressed: bool) bool = {
	if (pressed != c.held && c.age > 1) {
		c.held = pressed;
		if (pressed) c.times += 1;
		if (c.times == 2) {
			c.times = 0;
			return true;
		};
		c.age = 0;
	} else {
		c.age += ticdup;
		if (c.age > 20) {
			c.times = 0;
			c.held = false;
		};
	};
	return false;
};

export @symbol("G_CmdChecksum") fn checksum(cmd: *command) int = {
	const words = cmd: *[4]int;
	return words[0]+words[1]+words[2];
};

export @symbol("G_BuildTiccmd") fn build(cmd: *command, tic: int) void = {
	zero(cmd,0,size(command));
	cmd.check = consistency[consoleplayer][tic%BACKUP];
	const held = button(mouse,mousebstrafe) || button(joy,joybstrafe);
	const strafe = down(key_strafe) || held;
	const fast = key_speed >= 256 || joybspeed >= 20 || down(key_speed) || button(joy,joybspeed);
	const speed = if (fast != (preference(17,0) != 0)) 1 else 0;
	if (joy_x != 0 || down(key_right) || down(key_left)) turn_held += ticdup
	else turn_held = 0;
	const horizontal = axis(joy_x)+pressed(key_right)-pressed(key_left);
	let turn = 0, side = 0;
	if (strafe) side = horizontal*sidemove[speed]
	else turn = -horizontal*angleturn[if (turn_held < 6) (2: int) else speed];
	let forward = (pressed(key_up)-pressed(key_down)-axis(joy_y))*forwardmove[speed];
	if (down(key_strafeleft) || button(joy,joybstrafeleft) ||
			button(mouse,mousebstrafeleft) || joy_side < 0) side -= sidemove[speed];
	if (down(key_straferight) || button(joy,joybstraferight) ||
			button(mouse,mousebstraferight) || joy_side > 0) side += sidemove[speed];
	cmd.chat = chat();
	if (down(key_fire) || button(mouse,mousebfire) || button(joy,joybfire)) cmd.buttons |= 1;
	if (down(key_use) || button(mouse,mousebuse) || button(joy,joybuse)) {
		cmd.buttons |= 2;
		move_click.times = 0;
	};
	const weapon = weapon_key();
	if (weapon >= 0) cmd.buttons |= (4 | (weapon << 3)): u8;
	next_weapon = 0;
	const moving = button(mouse,mousebforward);
	if (moving) forward += forwardmove[speed];
	if (button(mouse,mousebbackward)) forward -= forwardmove[speed];
	if (dclick_use != 0) {
		if (double_click(&move_click,moving)) cmd.buttons |= 2;
		if (double_click(&strafe_click,held)) cmd.buttons |= 2;
	};
	forward += mousey;
	if (strafe) side += 2*mousex else turn -= 8*mousex;
	if (mousex == 0) testcontrols_mousespeed = 0;
	mousex = 0;
	mousey = 0;
	cmd.forward = clamp(forward,forwardmove[1]): i8;
	cmd.side = clamp(side,forwardmove[1]): i8;
	if (sendpause != 0) {
		sendpause = 0;
		cmd.buttons = 129;
	};
	if (sendsave != 0) {
		sendsave = 0;
		cmd.buttons = (130 | (slot << 2)): u8;
	};
	cmd.turn = turn: i16;
	if (lowres_turn != 0) {
		const desired = cmd.turn+carry;
		cmd.turn = (((desired: int)+128) & 0xff00): i16;
		carry = desired-cmd.turn;
	};
};

fn buttons(previous: int, current: int, n: int, back: int, ahead: int) void = {
	const edge = current & ~previous;
	for (let i = 0; i < n; i += 1) {
		if (!button(edge,i)) continue;
		if (i == back) next_weapon = -1 else if (i == ahead) next_weapon = 1;
	};
};

export @symbol("G_Responder") fn respond(ev: *event) int = {
	const code = ev.code;
	if (gamestate == 0 && ev.kind == 0 && code == key_spy &&
			(singledemo != 0 || deathmatch == 0)) {
		for (true) {
			displayplayer = (displayplayer+1)%4;
			if (playeringame[displayplayer] != 0 || displayplayer == consoleplayer) break;
		};
		return 1;
	};
	if (gameaction == 0 && singledemo == 0 && (demoplayback != 0 || gamestate == 3)) {
		if (ev.kind == 0 || ((ev.kind == 2 || ev.kind == 3) && code != 0)) {
			panel();
			return 1;
		};
		return 0;
	};
	if (gamestate == 0 && (hud_event(ev) != 0 || bar_event(ev) != 0 || map_event(ev) != 0)) return 1;
	if (gamestate == 2 && finale_event(ev) != 0) return 1;
	switch (ev.kind) {
	case 0 =>
		if (code == key_prevweapon) next_weapon = -1
		else if (code == key_nextweapon) next_weapon = 1;
		if (code == key_pause) sendpause = 1
		else if (code >= 0 && code < 256) keys[code] = true;
	case 1 =>
		if (code >= 0 && code < 256) keys[code] = false;
		return 0;
	case 2 =>
		if (testcontrols != 0) testcontrols_mousespeed = if (ev.key < 0) -ev.key else ev.key;
		buttons(mouse,code,8,mousebprevweapon,mousebnextweapon);
		mouse = code & 255;
		mousex = ev.key*(mouseSensitivity+5)/10;
		mousey = ev.axes[0]*(mouseSensitivity+5)/10;
	case 3 =>
		buttons(joy,code,20,joybprevweapon,joybnextweapon);
		joy = code & 0xfffff;
		joy_x = ev.key;
		joy_y = ev.axes[0];
		joy_side = ev.axes[1];
	case => return 0;
	};
	return 1;
};

export @symbol("G_PlayerReborn") fn reborn(i: int) void = {
	const p = &players[i];
	const counts = p.frags, kills = p.kills, items = p.items, secrets = p.secrets;
	zero(p,0,size(player));
	p.frags = counts;
	p.kills = kills;
	p.items = items;
	p.secrets = secrets;
	p.using = 1;
	p.attack = 1;
	p.health = 100;
	p.ready = 1;
	p.pending = 1;
	p.owned[0] = 1;
	p.owned[1] = 1;
	p.ammo[0] = 50;
	p.limits = maxammo;
};

export @symbol("G_InitPlayer") fn init_player(i: int) void = reborn(i);

export @symbol("G_CheckSpot") fn spot(i: int, start: *point) int = {
	const x = (start.x: int)*UNIT, y = (start.y: int)*UNIT;
	const body = players[i].body;
	if (body == null) {
		for (let j = 0; j < i; j += 1) {
			match (players[j].body) {
			case null => void;
			case let m: *actor => if (m.x == x && m.y == y) return 0;
			};
		};
		return 1;
	};
	if (check(body as *actor,x,y) == 0) return 0;
	const n = bodyqueslot%32;
	if (bodyqueslot >= 32) remove_actor(bodies[n]);
	bodies[n] = body;
	bodyqueslot += 1;
	const floor = (*subsector(x,y)).floor;
	const angle = (start.angle: int)/45*1024;
	let dx = 0, dy = 0;
	// Preserve the original signed fine-angle table lookup for western starts.
	switch (angle) {
	case 0,1024,2048,3072 => dx = finesine[angle+2048]; dy = finesine[angle];
	case 4096,5120 => dx = finetangent[angle-2048]; dy = finetangent[angle-4096];
	case 6144,7168 => dx = finesine[angle-6144]; dy = finetangent[angle-4096];
	case => fail(cstr("G_CheckSpot: unexpected angle %d\n\0"),angle);
	};
	const fog = spawn(x+20*dx,y+20*dy,floor,39);
	if (players[consoleplayer].view[0] != 1) sound(fog,35);
	return 1;
};

export @symbol("G_DeathMatchSpawnPlayer") fn death_spawn(i: int) void = {
	const n = (((deathmatch_p: uintptr)-(&deathmatchstarts[0]: uintptr)): int)/(size(point): int);
	if (n < 4) fail(cstr("Only %i deathmatch spots, 4 required\0"),n);
	for (let j = 0; j < 20; j += 1) {
		const start = &deathmatchstarts[random()%n];
		if (spot(i,start) != 0) {
			start.kind = (i+1): i16;
			return spawn_player(start);
		};
	};
	spawn_player(&playerstarts[i]);
};

export @symbol("G_DoReborn") fn respawn(i: int) void = {
	if (netgame == 0) {
		gameaction = 1;
		return;
	};
	const m = players[i].body as *actor;
	m.player = null;
	if (deathmatch != 0) return death_spawn(i);
	if (spot(i,&playerstarts[i]) != 0) return spawn_player(&playerstarts[i]);
	for (let j = 0; j < 4; j += 1) {
		const start = &playerstarts[j];
		if (spot(i,start) != 0) {
			start.kind = (i+1): i16;
			spawn_player(start);
			start.kind = (j+1): i16;
			return;
		};
	};
	spawn_player(&playerstarts[i]);
};

fn sky() void = {
	let n = gameepisode;
	if (gamemode == 2) n = if (gamemap < 12) 1 else if (gamemap < 21) 2 else 3;
	const names: [4]str = ["SKY1\0","SKY2\0","SKY3\0","SKY4\0"];
	if (n < 1 || n > 4) n = 1;
	skytexture = texture(cstr(names[n-1]));
};

export @symbol("G_DoLoadLevel") fn load_level() void = {
	skyflatnum = flat(cstr("F_SKY1\0"));
	if (gamemode == 2 && (gameversion == 8 || gameversion == 9)) sky();
	levelstarttic = gametic;
	if (wipegamestate == 0) wipegamestate = -1;
	gamestate = 0;
	for (let i = 0; i < 4; i += 1) {
		turbo[i] = false;
		if (playeringame[i] != 0 && players[i].life == 1) players[i].life = 2;
		players[i].frags = [0...];
	};
	setup(gameepisode,gamemap,0,gameskill);
	displayplayer = consoleplayer;
	gameaction = 0;
	check_heap();
	keys = [false...];
	joy_x = 0;
	joy_y = 0;
	joy_side = 0;
	mousex = 0;
	mousey = 0;
	sendpause = 0;
	sendsave = 0;
	paused = 0;
	mouse = 0;
	joy = 0;
	if (testcontrols != 0) players[consoleplayer].message = cstr("Press escape to quit.\0");
};

export @symbol("G_InitNew") fn init_new(requested: int, ep: int, map: int) void = {
	if (paused != 0) {
		paused = 0;
		resume();
	};
	const skill = if (requested > 4) (4: int) else requested;
	let episode = ep;
	if (gameversion >= 6) {
		if (episode == 0) episode = 4;
	} else if (episode < 1) episode = 1
	else if (episode > 3) episode = 3;
	if (gamemode == 0 && episode > 1) episode = 1;
	reset_random();
	respawnmonsters = if (skill == 4 || respawnparm != 0) 1 else 0;
	const fast = fastparm != 0 || (skill == 4 && gameskill != 4);
	if (fast || (skill != 4 && gameskill == 4)) {
		for (let i = 477; i <= 489; i += 1) {
			if (fast) states[i].tics >>= 1 else states[i].tics <<= 1;
		};
		mobjinfo[16].speed = if (fast) 20*UNIT else 15*UNIT;
		mobjinfo[32].speed = if (fast) 20*UNIT else 10*UNIT;
		mobjinfo[31].speed = mobjinfo[32].speed;
	};
	for (let i = 0; i < 4; i += 1) players[i].life = 2;
	usergame = 1;
	paused = 0;
	demoplayback = 0;
	automapactive = 0;
	viewactive = 1;
	gameepisode = episode;
	gamemap = if (map < 1) 1 else if (map > 9 && gamemode != 2) 9 else map;
	gameskill = skill;
	sky();
	load_level();
};

fn reset_session() void = {
	demoplayback = 0;
	netdemo = 0;
	netgame = 0;
	deathmatch = 0;
	for (let i = 1; i < 4; i += 1) playeringame[i] = 0;
	respawnparm = 0;
	fastparm = 0;
	nomonsters = 0;
	consoleplayer = 0;
};

export @symbol("G_DeferedInitNew") fn defer_new(skill: int, ep: int, map: int) void = {
	pending_skill = skill;
	pending_ep = ep;
	pending_map = map;
	gameaction = 2;
};

export @symbol("G_DoNewGame") fn new_game() void = {
	reset_session();
	init_new(pending_skill,pending_ep,pending_map);
	gameaction = 0;
};

export @symbol("G_ScreenShot") fn screenshot() void = { gameaction = 9; };
export @symbol("G_ExitLevel") fn exit_level() void = {
	secret_exit = false;
	gameaction = 6;
};
export @symbol("G_SecretExitLevel") fn secret_level() void = {
	secret_exit = gamemode != 2 || find(cstr("map31\0")) >= 0;
	gameaction = 6;
};

export @symbol("G_PlayerFinishLevel") fn finish_player(i: int) void = {
	const p = &players[i];
	p.powers = [0...];
	p.keys = [0...];
	const body = p.body as *actor;
	body.flags &= ~0x40000;
	p.extra = 0;
	p.color = 0;
	p.damage = 0;
	p.bonus = 0;
};

fn par_time() int = {
	const times: [3][9]int = [
		[30,75,120,90,165,180,180,30,165],
		[90,90,90,120,90,360,240,30,170],
		[90,45,90,150,90,90,165,30,135],
	];
	const sequel: [32]int = [
		30,90,120,120,90,150,120,120,270,90,210,150,150,150,210,150,
		420,150,210,150,240,150,180,150,150,300,330,420,300,180,120,30,
	];
	if (gamemode == 2) return if (gamemap >= 1 && gamemap <= 32) sequel[gamemap-1]*35 else 0;
	if (gameepisode >= 4) return sequel[gamemap]*35;
	return times[gameepisode-1][gamemap-1]*35;
};

fn destination() int = {
	if (gamemode == 2) {
		if (secret_exit) {
			if (gamemap == 15) return 30;
			if (gamemap == 31) return 31;
			return wminfo.next;
		};
		if (gamemap == 31 || gamemap == 32) return 15;
	} else {
		if (secret_exit) return 8;
		if (gamemap == 9) {
			// Zero-based returns for DOOM, SIGIL and SIGIL II.
			const exits: [6]int = [3,5,6,2,6,3];
			if (gameepisode >= 1 && gameepisode <= 6) return exits[gameepisode-1];
			return 7;
		};
	};
	return gamemap;
};

export @symbol("G_DoCompleted") fn completed() void = {
	gameaction = 0;
	for (let i = 0; i < 4; i += 1) {
		if (playeringame[i] != 0) finish_player(i);
	};
	if (automapactive != 0) stop_map();
	if (gamemode != 2) {
		if (gamemap == 8 || (gameversion == 9 && gamemap == 5)) {
			if (gameepisode > 4) {
				title_screen();
				advance_title();
				return;
			};
			gameaction = 7;
			return;
		};
		if (gamemap == 9) {
			for (let i = 0; i < 4; i += 1) players[i].secret = 1;
		};
	};
	wminfo.secret = players[consoleplayer].secret;
	wminfo.episode = gameepisode-1;
	wminfo.last = gamemap-1;
	wminfo.next = destination();
	wminfo.kills = totalkills;
	wminfo.items = totalitems;
	wminfo.secrets = totalsecret;
	wminfo.frags = 0;
	wminfo.par = par_time();
	wminfo.local = consoleplayer;
	for (let i = 0; i < 4; i += 1) {
		const p = &players[i], s = &wminfo.players[i];
		s.active = playeringame[i];
		s.kills = p.kills;
		s.items = p.items;
		s.secrets = p.secrets;
		s.time = leveltime;
		s.frags = p.frags;
	};
	gamestate = 1;
	viewactive = 0;
	automapactive = 0;
	record_stats(&wminfo);
	intermission(&wminfo);
};

export @symbol("G_WorldDone") fn world_done() void = {
	gameaction = 8;
	if (secret_exit) players[consoleplayer].secret = 1;
	if (gamemode != 2) return;
	switch (gamemap) {
	case 6,11,20,30 => finale();
	case 15,31 => if (secret_exit) finale();
	case => void;
	};
};

export @symbol("G_DoWorldDone") fn next_level() void = {
	gamestate = 0;
	gamemap = wminfo.next+1;
	load_level();
	gameaction = 0;
	viewactive = 1;
};

export @symbol("G_LoadGame") fn load_game(path: text) void = {
	copy(&savename,path,4096);
	gameaction = 3;
};

@symbol("M_LoadResult") fn load_result(success: int) void;

fn reject_load() void = {
	load_result(0);
	const reason = cstr("Save unavailable or incompatible.\0");
	puts(reason);
	if (usergame != 0) players[consoleplayer].message = reason
	else {
		title_screen();
		advance_title();
	};
};

export @symbol("G_DoLoadGame") fn restore() void = {
	gameaction = 0;
	save_stream = open(&savename,cstr("rb\0"));
	if (save_stream == null) return reject_load();
	const f = save_stream as *opaque;
	savegame_error = 0;
	if (valid_file(f) == 0 || read_header() == 0) {
		close(f);
		save_stream = null;
		return reject_load();
	};
	const t = leveltime;
	init_new(gameskill,gameepisode,gamemap);
	leveltime = t;
	load_players();
	load_world();
	load_thinkers();
	load_specials();
	if (read_end() == 0) fail(cstr("Bad savegame\0"));
	close(f);
	save_stream = null;
	if (setsizeneeded != 0) resize();
	backdrop();
	load_result(1);
};

export @symbol("G_CanSave") fn can_save() int = {
	const p = &players[consoleplayer];
	return if (gamestate == 0 && (netgame != 0 || (p.life == 0 && p.health > 0))) 1 else 0;
};

export @symbol("G_SaveGame") fn save_game(i: int, name: text) void = {
	slot = i;
	copy(&description,name,32);
	sendsave = 1;
};

export @symbol("G_DoSaveGame") fn save() void = {
	gameaction = 0;
	if (can_save() == 0) return;
	const path = save_path(slot), temp = temporary(path);
	defer dispose(temp);
	players[consoleplayer].message = cstr("Save failed.\0");
	save_stream = open(temp,cstr("w+b\0"));
	if (save_stream == null) {
		puts(cstr("Cannot create save file.\0"));
		return;
	};
	const f = save_stream as *opaque;
	savegame_error = 0;
	write_header(&description);
	save_players();
	save_world();
	save_thinkers();
	save_specials();
	write_end();
	const fits = vanilla_savegame_limit == 0 || tell(f) <= 0x2c000;
	const complete = savegame_error == 0 && fits && seal(f) != 0;
	const closed = close(f);
	save_stream = null;
	if (!complete || closed != 0 || replace(temp,path) != 0) {
		unlink(temp);
		puts(cstr("Save failed. Previous slot unchanged.\0"));
		return;
	};
	description[0] = 0;
	players[consoleplayer].message = cstr("game saved.\0");
	backdrop();
};

@symbol("DoomFormatPair") fn format_pair(p: text, n: size, fmt: text, a: int, b: int) void;
@symbol("DoomDemoWarning") fn warning(version: int, expected: int, description: text) void;
@symbol("DoomReportTime") fn report(tics: int, elapsed: int, fps: f32) void;

export @symbol("G_VanillaVersionCode") fn version() int = {
	switch (gameversion) {
	case 0 => fail(cstr("Doom 1.2 does not have a version code!\0"));
	case 1,2,3 => return 105+gameversion;
	case => return 109;
	};
};

fn version_warning(n: int) void = {
	let buf: [16]u8 = [0...];
	const names: [6]str = ["v1.4\0","v1.5\0","v1.6/v1.666\0","v1.7/v1.7a\0","v1.8\0","v1.9\0"];
	if (n >= 104 && n <= 109) warning(n,version(),cstr(names[n-104]))
	else if (n <= 4) warning(n,version(),cstr("v1.0/v1.1/v1.2\0"))
	else {
		format_pair(&buf,16,cstr("%i.%i (unknown)\0"),n/100,n%100);
		warning(n,version(),&buf);
	};
};

fn bump(p: text, n: int) text = ((p: uintptr)+(n: uintptr)): text;
fn distance(a: text, b: text) int = ((a: uintptr)-(b: uintptr)): int;

export @symbol("G_RecordDemo") fn record(name: text) void = {
	usergame = 0;
	const n = length(name)+5;
	demo_name = alloc_bytes(n: int,1,null);
	format(demo_name,n,cstr("%s.lmp\0"),name);
	const i = argument(cstr("-maxdemo\0"),1);
	const bytes = if (i == 0) (0x20000: int) else integer(myargv[i+1])*1024;
	if (bytes < 32) fail(cstr("Invalid demo buffer size\0"));
	demobuffer = alloc_bytes(bytes,1,null);
	demoend = bump(demobuffer,bytes);
	demorecording = 1;
};

export @symbol("G_BeginRecording") fn begin() void = {
	longtics = if (option(cstr("-longtics\0")) != 0) 1 else 0;
	lowres_turn = 1-longtics;
	demobuffer[0] = if (longtics != 0) 111 else version(): u8;
	demobuffer[1] = gameskill: u8;
	demobuffer[2] = gameepisode: u8;
	demobuffer[3] = gamemap: u8;
	demobuffer[4] = deathmatch: u8;
	demobuffer[5] = respawnparm: u8;
	demobuffer[6] = fastparm: u8;
	demobuffer[7] = nomonsters: u8;
	demobuffer[8] = consoleplayer: u8;
	for (let i = 0; i < 4; i += 1) demobuffer[9+i] = playeringame[i]: u8;
	demo_p = bump(demobuffer,13);
};

export @symbol("G_DeferedPlayDemo") fn defer_demo(name: text) void = {
	play_name = name;
	gameaction = 5;
};

export @symbol("G_TimeDemo") fn time_demo(name: text) void = {
	nodrawers = option(cstr("-nodraw\0"));
	timingdemo = 1;
	singletics = 1;
	defer_demo(name);
};

export @symbol("G_DoPlayDemo") fn play() void = {
	gameaction = 0;
	demobuffer = lump(play_name,1);
	const n = lump_length(find(play_name));
	if (n < 13) fail(cstr("Truncated demo header\0"));
	demoend = bump(demobuffer,n);
	const v = demobuffer[0]: int;
	if (v == version()) longtics = 0
	else if (v == 111) longtics = 1
	else version_warning(v);
	deathmatch = demobuffer[4]: int;
	respawnparm = demobuffer[5]: int;
	fastparm = demobuffer[6]: int;
	nomonsters = demobuffer[7]: int;
	consoleplayer = demobuffer[8]: int;
	if (consoleplayer >= 4) fail(cstr("Invalid demo player\0"));
	for (let i = 0; i < 4; i += 1) playeringame[i] = demobuffer[9+i]: int;
	demo_p = bump(demobuffer,13);
	if (playeringame[1] != 0 || option(cstr("-solo-net\0")) > 0 || option(cstr("-netdemo\0")) > 0) {
		netgame = 1;
		netdemo = 1;
	};
	precache = 0;
	init_new(demobuffer[1]: int,demobuffer[2]: int,demobuffer[3]: int);
	precache = 1;
	start_time = time();
	usergame = 0;
	demoplayback = 1;
};

export @symbol("G_CheckDemoStatus") fn check_demo() int = {
	if (timingdemo != 0) {
		const elapsed = time()-start_time;
		timingdemo = 0;
		demoplayback = 0;
		report(gametic,elapsed,(gametic: f32)*35.0/(elapsed: f32));
	};
	if (demoplayback != 0) {
		drop(play_name);
		reset_session();
		if (singledemo != 0) quit() else advance();
		return 1;
	};
	if (demorecording != 0) {
		demo_p[0] = 128;
		demo_p = bump(demo_p,1);
		write(demo_name,demobuffer,distance(demo_p,demobuffer));
		release(demobuffer);
		demorecording = 0;
		fail(cstr("Demo %s recorded\0"),demo_name);
	};
	return 0;
};

export @symbol("G_ReadDemoTiccmd") fn read_command(cmd: *command) void = {
	const left = distance(demoend,demo_p);
	if (left <= 0 || demo_p[0] == 128) {
		check_demo();
		return;
	};
	const n = 4+longtics;
	if (left < n) fail(cstr("Truncated demo command\0"));
	cmd.forward = demo_p[0]: i8;
	cmd.side = demo_p[1]: i8;
	cmd.turn = (demo_p[n-2]: i16) << 8;
	if (longtics != 0) cmd.turn |= demo_p[2]: i16;
	cmd.buttons = demo_p[n-1];
	demo_p = bump(demo_p,n);
};

export @symbol("G_WriteDemoTiccmd") fn write_command(cmd: *command) void = {
	if (down(key_demo_quit)) check_demo();
	const n = 4+longtics;
	demo_p[0] = cmd.forward: u8;
	demo_p[1] = cmd.side: u8;
	if (longtics != 0) demo_p[2] = cmd.turn: u8;
	demo_p[n-2] = (cmd.turn >> 8): u8;
	demo_p[n-1] = cmd.buttons;
	if (distance(demoend,demo_p) < 16) {
		if (vanilla_demo_limit != 0) {
			check_demo();
			return;
		};
		const capacity = distance(demoend,demobuffer);
		const p = alloc_bytes(capacity*2,1,null);
		copy_bytes(p,demobuffer,capacity: size);
		demo_p = bump(p,distance(demo_p,demobuffer));
		release(demobuffer);
		demobuffer = p;
		demoend = bump(p,capacity*2);
	};
	read_command(cmd);
};

fn run_actions() void = {
	for (gameaction != 0) {
		switch (gameaction) {
		case 1 => load_level();
		case 2 => new_game();
		case 3 => restore();
		case 4 => save();
		case 5 => play();
		case 6 => completed();
		case 7 => finale();
		case 8 => next_level();
		case 9 =>
			capture(cstr("DOOM%02i.%s\0"));
			players[consoleplayer].message = cstr("screen shot\0");
			gameaction = 0;
		case => fail(cstr("Invalid game action\0"));
		};
	};
};

fn run_command(i: int, index: int) void = {
	const p = &players[i], cmd = &p.cmd;
	*cmd = netcmds[i];
	if (demoplayback != 0) read_command(cmd);
	if (demorecording != 0) write_command(cmd);
	if (cmd.forward > 50) turbo[i] = true;
	if ((gametic & 31) == 0 && (gametic >> 5)%4 == i && turbo[i]) {
		format(&notice,80,cstr("%s is turbo!\0"),player_names[i]);
		players[consoleplayer].message = &notice;
		turbo[i] = false;
	};
	if (netgame != 0 && netdemo == 0 && gametic%ticdup == 0) {
		const expected = consistency[i][index];
		if (gametic > BACKUP && cmd.check != expected)
			fail(cstr("consistency failure (%i should be %i)\0"),cmd.check: int,expected: int);
		consistency[i][index] = match (p.body) {
		case null => yield rndindex: u8;
		case let m: *actor => yield m.x: u8;
		};
	};
};

export @symbol("G_Ticker") fn tick() void = {
	for (let i = 0; i < 4; i += 1) {
		if (playeringame[i] != 0 && players[i].life == 2) respawn(i);
	};
	run_actions();
	const index = (gametic/ticdup)%BACKUP;
	for (let i = 0; i < 4; i += 1) {
		if (playeringame[i] != 0) run_command(i,index);
	};
	for (let i = 0; i < 4; i += 1) {
		const flags = players[i].cmd.buttons;
		if (playeringame[i] == 0 || (flags & 128) == 0) continue;
		switch (flags & 3) {
		case 1 =>
			paused ^= 1;
			if (paused != 0) pause() else resume();
		case 2 =>
			if (description[0] == 0) copy(&description,cstr("NET GAME\0"),32);
			slot = ((flags & 28) >> 2): int;
			gameaction = 4;
		case => void;
		};
	};
	if (old_state == 1 && gamestate != 1) end_stats();
	old_state = gamestate;
	switch (gamestate) {
	case 0 => simulate(); bar_tick(); map_tick(); hud_tick();
	case 1 => stats_tick();
	case 2 => finale_tick();
	case 3 => page_tick();
	case => void;
	};
};
