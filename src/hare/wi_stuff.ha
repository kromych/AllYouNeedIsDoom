// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export type patch = struct { width: i16, height: i16, left: i16, top: i16 };
export type layer = struct { state: nullable *opaque, values: [3]int };
export type player = struct {
	body: *opaque, life: int, command: [16]u8, view: [4]int,
	health: int, armor: int, protection: int, powers: [6]int, keys: [6]int,
	backpack: int, frags: [4]int, ready: int, pending: int, owned: [9]int,
	ammo: [4]int, limits: [4]int, attack: int, using: int, cheats: int, refire: int,
	kills: int, items: int, secrets: int, message: nullable *[*]u8,
	damage: int, bonus: int, attacker: nullable *opaque, colors: [3]int,
	layers: [2]layer, secret: int,
};
let players: [4]player;
let gamemode: int;
let netgame: int;
let deathmatch: int;

@symbol("W_CacheLumpName") fn load(name: text, tag: int) *patch;
@symbol("W_ReleaseLumpName") fn release(name: text) void;
@symbol("V_DrawPatch") fn draw(x: int, y: int, p: nullable *patch) void;
@symbol("DoomFormatInt") fn format(p: text, n: size, fmt: text, i: int) void;
@symbol("M_Random") fn random() int;
export type score = struct {
	active: int, kills: int, items: int, secrets: int, time: int,
	frags: [4]int, score: int,
};
export type level = struct {
	episode: int, secret: int, last: int, next: int,
	kills: int, items: int, secrets: int, frags: int,
	par: int, local: int, players: [4]score,
};

type text = *[*]u8;
fn cstr(s: str) text = *(&s: *text);
let playeringame: [4]int;
@symbol("W_CheckNumForName") fn find(name: text) int;
@symbol("G_WorldDone") fn world_done() void;
@symbol("S_ChangeMusic") fn music(track: int, loop: int) void;
@symbol("S_StartSound") fn sound(source: nullable *opaque, id: int) void;

type animation = struct {
	x: int, y: int, period: int, frames: int,
	images: [3]nullable *patch, next: int, frame: int,
};
let anims: [10]animation = [animation { ... }...];
let count = 0;
let nodes: [3][18]int = [
	[185,164,148,143,69,122,209,102,116,89,166,55,71,56,135,29,71,24],
	[254,25,97,50,188,64,128,78,214,92,133,130,208,136,148,140,235,158],
	[156,168,48,154,174,95,265,75,130,48,279,23,198,48,140,25,281,136],
];
let spots: [3][20]int = [
	[224,104,184,160,112,136,72,112,88,96,64,48,192,40,136,16,80,16,64,24],
	[128,136,128,136,128,136,128,136,128,136,128,136,128,136,192,144,128,136,0,0],
	[104,168,40,136,160,96,104,80,120,32,40,0,0...],
];

let results = 0: uintptr: *level;
let clock = 0;
let phase = 0;
let stage = 0;
let delay = 0;
let pointer = false;
let showfrags = 0;
let columns: [4][4]int = [[0...]...];
let matrix: [4][4]int = [[0...]...];
let totals: [4]int = [0...];
let elapsed = 0;
let par = 0;
let titles: [32]nullable *patch = [null...];
let arrows: [2]*patch = [0: uintptr: *patch...];
let numbers: [10]*patch = [0: uintptr: *patch...];
let badges: [4]*patch = [0: uintptr: *patch...];
let headings: [4]*patch = [0: uintptr: *patch...];
let backdrop = 0: uintptr: *patch;
let star = 0: uintptr: *patch;
let dead = 0: uintptr: *patch;
let finished = 0: uintptr: *patch;
let entering = 0: uintptr: *patch;
let splat = 0: uintptr: *patch;
let percent = 0: uintptr: *patch;
let colon = 0: uintptr: *patch;
let minus = 0: uintptr: *patch;
let secrets = 0: uintptr: *patch;
let time_label = 0: uintptr: *patch;
let par_label = 0: uintptr: *patch;
let overtime = 0: uintptr: *patch;
let killers = 0: uintptr: *patch;
let victims = 0: uintptr: *patch;
let total = 0: uintptr: *patch;

// One traversal keeps the set of cached and released lumps identical.
fn picture(name: text, cache: bool) *patch = {
	if (cache) return load(name,1);
	release(name);
	return 0: uintptr: *patch;
};

fn indexed(pattern: str, i: int, cache: bool) *patch = {
	let name: [9]u8 = [0...];
	format(&name,9,cstr(pattern),i);
	return picture(&name,cache);
};

fn graphics(cache: bool) void = {
	const ep = results.episode;
	count = 0;
	if (gamemode == 2) {
		for (let i = 0; i < 32; i += 1) titles[i] = indexed("CWILV%02d\0",i,cache);
	} else {
		for (let i = 0; i < 9; i += 1) {
			let name: [9]u8 = [0...];
			format(&name,9,cstr("WILV%02d\0"),ep*10+i);
			titles[i] = if (find(&name) >= 0) picture(&name,cache) else null;
		};
		arrows[0] = picture(cstr("WIURH0\0"),cache);
		arrows[1] = picture(cstr("WIURH1\0"),cache);
		splat = picture(cstr("WISPLAT\0"),cache);
		count = switch (ep) { case 0 => yield 10; case 1 => yield 9; case 2 => yield 6; case => yield 0; };
		for (let i = 0; i < count; i += 1) {
			const a = &anims[i];
			a.x = spots[ep][2*i];
			a.y = spots[ep][2*i+1];
			a.period = if (ep == 2 && i == 5) 8 else 11;
			a.frames = if (ep == 1 && i != 7) 1 else 3;
			for (let j = 0; j < a.frames; j += 1) {
				if (ep == 1 && i == 8) a.images[j] = anims[4].images[j]
				else a.images[j] = indexed("WIA%05d\0",ep*10000+i*100+j,cache);
			};
		};
	};
	minus = picture(cstr("WIMINUS\0"),cache);
	for (let i = 0; i < 10; i += 1) numbers[i] = indexed("WINUM%d\0",i,cache);
	percent = picture(cstr("WIPCNT\0"),cache);
	finished = picture(cstr("WIF\0"),cache);
	entering = picture(cstr("WIENTER\0"),cache);
	headings[0] = picture(cstr("WIOSTK\0"),cache);
	headings[2] = picture(cstr("WIOSTS\0"),cache);
	secrets = picture(cstr("WISCRT2\0"),cache);
	const alt = find(cstr("WIOBJ\0")) >= 0 && netgame != 0 && deathmatch == 0;
	headings[1] = picture(if (alt) cstr("WIOBJ\0") else cstr("WIOSTI\0"),cache);
	headings[3] = picture(cstr("WIFRGS\0"),cache);
	colon = picture(cstr("WICOLON\0"),cache);
	time_label = picture(cstr("WITIME\0"),cache);
	overtime = picture(cstr("WISUCKS\0"),cache);
	par_label = picture(cstr("WIPAR\0"),cache);
	killers = picture(cstr("WIKILRS\0"),cache);
	victims = picture(cstr("WIVCTMS\0"),cache);
	total = picture(cstr("WIMSTT\0"),cache);
	for (let i = 0; i < 4; i += 1) {
		badges[i] = indexed("STPB%d\0",i,cache);
		indexed("WIBP%d\0",i+1,cache);
	};
	backdrop = if (gamemode == 2 || ep >= 3) picture(cstr("INTERPIC\0"),cache)
		else indexed("WIMAP%d\0",ep,cache);
};

fn reset_animation() void = {
	for (let i = 0; i < count; i += 1) {
		const a = &anims[i];
		a.frame = -1;
		a.next = clock+1;
		if (results.episode != 1) a.next += random()%a.period;
	};
};

fn animate() void = {
	for (let i = 0; i < count; i += 1) {
		const a = &anims[i];
		if (clock != a.next) continue;
		if (results.episode == 1) {
			const target = if (i == 8) 8 else i+1;
			if (target != results.next || (phase == 0 && i == 7)) continue;
			if (a.frame+1 < a.frames) a.frame += 1;
		} else a.frame = (a.frame+1)%a.frames;
		a.next += a.period;
	};
};

fn frags(i: int) int = {
	const p = &results.players[i];
	let n = -p.frags[i];
	for (let j = 0; j < 4; j += 1) {
		if (j != i && playeringame[j] != 0) n += p.frags[j];
	};
	return n;
};

export @symbol("WI_Start") fn start(wb: *level) void = {
	results = wb;
	if (wb.kills == 0) wb.kills = 1;
	if (wb.items == 0) wb.items = 1;
	if (wb.secrets == 0) wb.secrets = 1;
	if (gamemode != 3 && wb.episode > 2) wb.episode -= 3;
	graphics(true);
	star = load(cstr("STFST01\0"),1);
	dead = load(cstr("STFDEAD0\0"),1);
	clock = 0;
	phase = 0;
	stage = 1;
	delay = 35;
	elapsed = -1;
	par = -1;
	for (let i = 0; i < 4; i += 1) {
		totals[i] = 0;
		for (let j = 0; j < 4; j += 1) {
			matrix[i][j] = 0;
			columns[i][j] = if (netgame != 0) 0 else -1;
		};
		if (deathmatch == 0 && netgame != 0 && playeringame[i] != 0) showfrags += frags(i);
	};
	if (showfrags != 0) showfrags = 1;
	reset_animation();
};

export @symbol("WI_End") fn finish() void = graphics(false);

fn pressed() bool = {
	let skip = false;
	for (let i = 0; i < 4; i += 1) {
		if (playeringame[i] == 0) continue;
		const p = &players[i];
		const fire = (p.command[5] & 1): int, usekey = ((p.command[5] >> 1) & 1): int;
		if ((fire != 0 && p.attack == 0) || (usekey != 0 && p.using == 0)) skip = true;
		p.attack = fire;
		p.using = usekey;
	};
	return skip;
};

fn limit(n: int) int = if (n < -99) -99 else if (n > 99) 99 else n;

fn tally_matrix(skip: bool) bool = {
	let ready = true;
	for (let i = 0; i < 4; i += 1) {
		if (playeringame[i] == 0) continue;
		for (let j = 0; j < 4; j += 1) {
			if (playeringame[j] == 0) continue;
			const goal = results.players[i].frags[j];
			if (skip) matrix[i][j] = goal
			else if (matrix[i][j] != goal) {
				matrix[i][j] = limit(matrix[i][j]+(if (goal < 0) -1 else 1));
				ready = false;
			};
		};
		totals[i] = if (skip) frags(i) else limit(frags(i));
	};
	return ready;
};

fn bump(n: *int, goal: int, step: int, skip: bool) bool = {
	*n += step;
	if (!skip && *n < goal) return false;
	*n = goal;
	return true;
};

fn tally(col: int, skip: bool) bool = {
	let ready = true;
	for (let i = 0; i < 4; i += 1) {
		if (netgame == 0 && i != results.local) continue;
		if (netgame != 0 && playeringame[i] == 0) continue;
		const p = &results.players[i];
		if (col == 3 && netgame == 0) {
			if (!bump(&elapsed,p.time/35,3,skip)) ready = false;
			if (!bump(&par,results.par/35,3,skip)) ready = false;
		} else {
			const goal = switch (col) {
			case 0 => yield p.kills*100/results.kills;
			case 1 => yield p.items*100/results.items;
			case 2 => yield p.secrets*100/results.secrets;
			case => yield frags(i);
			};
			if (!bump(&columns[i][col],goal,if (col == 3) 1 else 2,skip)) ready = false;
		};
	};
	return ready;
};

fn leave() void = {
	phase = -1;
	delay = 10;
};

fn statistics(skip: bool) void = {
	const end = if (deathmatch != 0) 4 else 10;
	if (stage == end) {
		if (!skip) return;
		sound(null,if (deathmatch != 0) 31 else 3);
		if (gamemode == 2) return leave();
		phase = 1;
		delay = 140;
		reset_animation();
	} else if (skip) {
		if (deathmatch != 0) tally_matrix(true)
		else for (let col = 0; col < 4; col += 1) tally(col,true);
		stage = end;
		sound(null,82);
	} else if ((stage & 1) != 0) {
		delay -= 1;
		if (delay == 0) {
			stage += 1;
			delay = 35;
		};
	} else {
		if ((clock & 3) == 0) sound(null,1);
		const ready = if (deathmatch != 0) tally_matrix(false) else tally(stage/2-1,false);
		if (!ready) return;
		sound(null,if (netgame != 0 && stage == 8) 57 else 82);
		if (stage == 6 && netgame != 0 && showfrags == 0) stage += 2;
		stage += 1;
	};
};

export @symbol("WI_Ticker") fn tick() void = {
	clock += 1;
	if (clock == 1) music(if (gamemode == 2) 67 else 28,1);
	const skip = pressed();
	animate();
	if (phase == 0) return statistics(skip);
	delay -= 1;
	if (phase == -1) {
		if (delay == 0) world_done();
	} else if (skip || delay == 0) leave()
	else pointer = (delay & 31) < 20;
};

fn number(x: int, y: int, n: int, digits: int) int = {
	let left = x, value = if (n < 0) -n else n, width = digits;
	if (value == 1994) return 0;
	for (true) {
		left -= numbers[0].width: int;
		draw(left,y,numbers[value%10]);
		value /= 10;
		width -= 1;
		if (width == 0 || (width < 0 && value == 0)) break;
	};
	if (n < 0) {
		left -= 8;
		draw(left,y,minus);
	};
	return left;
};

fn percentage(x: int, y: int, value: int) void = {
	if (value < 0) return;
	draw(x,y,percent);
	number(x,y,value,-1);
};

fn duration(x: int, t: int) void = {
	if (t < 0) return;
	if (t > 3599) return draw(x-(overtime.width: int),168,overtime);
	const sep = number(x,168,t%60,2)-(colon.width: int);
	draw(sep,168,colon);
	if (t >= 60) number(sep,168,t/60,2);
};

fn solo() void = {
	const h = 3*(numbers[0].height: int)/2;
	for (let i = 0; i < 3; i += 1) {
		draw(50,50+i*h,if (i == 2) secrets else headings[i]);
		percentage(270,50+i*h,columns[results.local][i]);
	};
	draw(16,168,time_label);
	duration(144,elapsed);
	if (results.episode < 3) {
		draw(176,168,par_label);
		duration(304,par);
	};
};

fn coop() void = {
	const x = 32+(star.width: int)/2+32*(1-showfrags);
	for (let j = 0; j < 3+showfrags; j += 1) {
		draw(x+64*(j+1)-(headings[j].width: int),50,headings[j]);
	};
	let y = 50+(headings[0].height: int);
	for (let i = 0; i < 4; i += 1) {
		if (playeringame[i] == 0) continue;
		const left = x-(badges[i].width: int);
		draw(left,y,badges[i]);
		if (i == results.local) draw(left,y,star);
		for (let j = 0; j < 3; j += 1) {
			percentage(x+64*(j+1)-(percent.width: int),y+10,columns[i][j]);
		};
		if (showfrags != 0) number(x+256,y+10,columns[i][3],-1);
		y += 33;
	};
};

fn scores() void = {
	draw(269-(total.width: int)/2,45,total);
	draw(10,100,killers);
	draw(5,50,victims);
	for (let i = 0; i < 4; i += 1) {
		if (playeringame[i] == 0) continue;
		const left = 42-(badges[i].width: int)/2;
		draw(left+40*(i+1),35,badges[i]);
		draw(left,68+33*i,badges[i]);
		if (i == results.local) {
			draw(left+40*(i+1),35,dead);
			draw(left,68+33*i,star);
		};
	};
	const w = numbers[0].width: int;
	for (let i = 0; i < 4; i += 1) {
		if (playeringame[i] == 0) continue;
		for (let j = 0; j < 4; j += 1) {
			if (playeringame[j] != 0) number(82+40*j+w,78+33*i,matrix[i][j],2);
		};
		number(269+w,78+33*i,totals[i],2);
	};
};

fn marker(index: int, arrow: bool) void = {
	if (index < 0 || index > 8) return;
	const ep = results.episode;
	const x = nodes[ep][2*index], y = nodes[ep][2*index+1];
	for (let i = 0; i < 2; i += 1) {
		const p = if (arrow) arrows[i] else splat;
		const l = x-(p.left: int), t = y-(p.top: int);
		if (l >= 0 && t >= 0 && l+(p.width: int) < 320 && t+(p.height: int) < 200) {
			return draw(x,y,p);
		};
		if (!arrow) break;
	};
};

fn center(y: int, p: *patch) void = draw((320-(p.width: int))/2,y,p);

export @symbol("WI_Drawer") fn render() void = {
	draw(0,0,backdrop);
	for (let i = 0; i < count; i += 1) {
		const a = &anims[i];
		if (a.frame >= 0) draw(a.x,a.y,a.images[a.frame]);
	};
	const limit = if (gamemode == 2) 32 else 9;
	if (phase == 0) {
		if (results.last >= 0 && results.last < limit) {
			match (titles[results.last]) {
			case null => void;
			case let title: *patch =>
				center(2,title);
				center(2+5*(title.height: int)/4,finished);
			};
		};
		if (deathmatch != 0) scores()
		else if (netgame != 0) coop()
		else solo();
		return;
	};
	if (phase == -1) pointer = true;
	if (gamemode != 2 && results.episode < 3) {
		const last = if (results.last == 8) results.next-1 else results.last;
		for (let i = 0; i <= last && i < 9; i += 1) marker(i,false);
		if (results.secret != 0) marker(8,false);
		if (pointer) marker(results.next,true);
	};
	if (gamemode == 2 && results.next == 30) return;
	if (results.next >= 0 && results.next < limit) {
		match (titles[results.next]) {
		case null => void;
		case let title: *patch =>
			center(2,entering);
			center(2+5*(title.height: int)/4,title);
		};
	};
};
