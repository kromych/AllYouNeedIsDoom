// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export type cheat = struct {
	sequence: [25]u8,
	original_len: size,
	nparams: int,
	matched: size,
	read: int,
	params: [5]u8,
};

def UNIT: int = 65536;
def WIDTH: int = 320;
def HEIGHT: int = 168;
def BLOCK: int = 128*UNIT;
def MAX: int = 2147483647;
type text = *[*]u8;
export type event = struct { kind: int, code: int, key: int, axes: [2]int };
export type point = struct { x: int, y: int };
export type stroke = struct { x: int, y: int, u: int, v: int };
export type slope = struct { direct: int, inverse: int };
type window = struct { x: int, y: int, w: int, h: int };
type actor = struct {
	link: [3]uintptr, x: int, y: int, z: int, next: nullable *actor, prev: uintptr, angle: uint,
};
type layer = struct { state: nullable *opaque, values: [3]int };
type player = struct {
	body: *actor, data: [48]u8, powers: [6]int, stats: [37]int, message: nullable *[*]u8,
	counts: [2]int, attacker: uintptr, colors: [3]int,
	layers: [2]layer, secret: int,
};
type origin = struct { thinker: [3]uintptr, x: int, y: int, z: int };
type sector = struct {
	floor: int, ceiling: int, data: [5]i16, heard: int, target: uintptr, bounds: [4]int,
	origin: origin, valid: int, things: nullable *actor,
	action: uintptr, count: int, lines: uintptr,
};
type wall = struct {
	a: *point, b: *point, dx: int, dy: int, flags: i16, special: i16, tag: i16, sides: [2]i16,
	bounds: [4]int, slope: int, front: *sector, back: nullable *sector,
	valid: int, data: uintptr,
};
let players: [4]player;
let playeringame: [4]int;
let consoleplayer: int;
let netgame: int;
let deathmatch: int;
let singledemo: int;
let gamemap: int;
let gameepisode: int;
let viewactive: int;
let vertexes: *[*]point;
let numvertexes: int;
let lines: *[*]wall;
let numlines: int;
let sectors: *[*]sector;
let numsectors: int;
let bmaporgx: int;
let bmaporgy: int;
let finesine: [10240]int;
let I_VideoBuffer: *[*]u8;
let key_map_east: int;
let key_map_west: int;
let key_map_north: int;
let key_map_south: int;
let key_map_zoomin: int;
let key_map_zoomout: int;
let key_map_toggle: int;
let key_map_maxzoom: int;
let key_map_follow: int;
let key_map_grid: int;
let key_map_mark: int;
let key_map_clearmark: int;
@symbol("FixedMul") fn mul(a: int, b: int) int;
@symbol("FixedDiv") fn divide(a: int, b: int) int;
@symbol("memset") fn fill(p: *opaque, v: int, n: size) *opaque;
@symbol("abs") fn abs(x: int) int;
@symbol("W_CacheLumpName") fn load(name: text, tag: int) *opaque;
@symbol("W_ReleaseLumpName") fn release(name: text) void;
@symbol("ST_Responder") fn notify(e: *event) int;
@symbol("cht_CheckCheat") fn check(c: *cheat, ch: u8) int;
@symbol("DoomFormatInt") fn format(p: text, n: size, fmt: text, i: int) void;
@symbol("V_DrawPatch") fn patch(x: int, y: int, p: *opaque) void;
@symbol("V_MarkRect") fn dirty(x: int, y: int, w: int, h: int) void;
fn cstr(s: str) text = *(&s: *text);

export let automapactive = 0;
export let cheat_amap = cheat { sequence = ['i','d','d','t',0...], original_len = 4, ... };
let fb: *[*]u8 = 0: uintptr: *[*]u8;
let local = 0;
let view = window { ... };
let saved = window { ... };
let low = point { ... };
let high = point { ... };
let pan = point { ... };
let previous = point { ... };
let zoom = UNIT;
let scale = 13107;
let inverse = 0;
let minimum = 0;
let maximum = 0;
let episode = -1;
let level = -1;
let stopped = true;
let follow = true;
let grid = false;
let full = false;
let reveal = 0;
let markers: [10]point = [point { ... }...];
let digits: [10]nullable *opaque = [null...];
let next_mark = 0;
let message: [20]u8 = [0...];
let ticks = 0;
let light = 0;
let next_tick = 0;
let phase = 0;
let levels: [8]int = [0,4,7,10,12,14,15,15];

fn pixels(n: int) int = mul(n, scale)>>16;
fn world(n: int) int = mul(n<<16, inverse);
fn project_x(x: int) int = pixels(x-view.x);
fn project_y(y: int) int = HEIGHT-pixels(y-view.y);

fn ratio(a: int, b: int) int = {
	if (b != 0) return divide(a,b);
	return if (a < 0) -MAX else MAX;
};

export @symbol("AM_getIslope") fn gradients(s: *stroke, out: *slope) void = {
	const dx = s.u-s.x, dy = s.y-s.v;
	out.inverse = ratio(dx,dy);
	out.direct = ratio(dy,dx);
};

export @symbol("AM_activateNewScale") fn resize() void = {
	view.x += view.w/2;
	view.y += view.h/2;
	view.w = world(WIDTH);
	view.h = world(HEIGHT);
	view.x -= view.w/2;
	view.y -= view.h/2;
};
export @symbol("AM_saveScaleAndLoc") fn save() void = {
	saved = view;
};
fn center(x: int, y: int) void = {
	view.x = x-view.w/2;
	view.y = y-view.h/2;
};
export @symbol("AM_restoreScaleAndLoc") fn restore() void = {
	view = saved;
	const m = players[local].body;
	if (follow) center(m.x,m.y);
	scale = divide(WIDTH*UNIT, view.w);
	inverse = divide(UNIT, scale);
};
export @symbol("AM_addMark") fn mark() void = {
	markers[next_mark] = point { x = view.x+view.w/2, y = view.y+view.h/2 };
	next_mark = (next_mark+1)%10;
};
export @symbol("AM_clearMarks") fn clear_marks() void = {
	for (let i = 0; i < 10; i += 1) markers[i].x = -1;
	next_mark = 0;
};

export @symbol("AM_findMinMaxBoundaries") fn bounds() void = {
	low = point { x = MAX, y = MAX };
	high = point { x = -MAX, y = -MAX };
	for (let i = 0; i < numvertexes; i += 1) {
		const p = &vertexes[i];
		if (p.x < low.x) low.x = p.x else if (p.x > high.x) high.x = p.x;
		if (p.y < low.y) low.y = p.y else if (p.y > high.y) high.y = p.y;
	};
	const x = divide(WIDTH*UNIT,high.x-low.x), y = divide(HEIGHT*UNIT,high.y-low.y);
	minimum = if (x < y) x else y;
	maximum = divide(HEIGHT*UNIT,32*UNIT);
};

export @symbol("AM_changeWindowLoc") fn move() void = {
	if (pan.x != 0 || pan.y != 0) {
		follow = false;
		previous.x = MAX;
	};
	view.x += pan.x;
	view.y += pan.y;
	if (view.x+view.w/2 > high.x) view.x = high.x-view.w/2
	else if (view.x+view.w/2 < low.x) view.x = low.x-view.w/2;
	if (view.y+view.h/2 > high.y) view.y = high.y-view.h/2
	else if (view.y+view.h/2 < low.y) view.y = low.y-view.h/2;
};

export @symbol("AM_initVariables") fn init() void = {
	automapactive = 1;
	fb = I_VideoBuffer;
	previous.x = MAX;
	ticks = 0;
	light = 0;
	pan = point { ... };
	zoom = UNIT;
	view.w = world(WIDTH);
	view.h = world(HEIGHT);
	local = consoleplayer;
	if (playeringame[local] == 0) {
		local = 0;
		for (let i = 0; i < 4; i += 1) {
			if (playeringame[i] == 0) continue;
			local = i;
			break;
		};
	};
	const m = players[local].body;
	center(m.x,m.y);
	move();
	save();
	let e = event { kind = 1, code = 0x616d6500, ... };
	notify(&e);
};

fn pictures(cache: bool) void = {
	let name: [9]u8 = ['A','M','M','N','U','M','0',0,0];
	for (let i = 0; i < 10; i += 1) {
		name[6] = 48+(i: u8);
		if (cache) digits[i] = load(&name,1) else release(&name);
	};
};
export @symbol("AM_loadPics") fn load_pics() void = pictures(true);
export @symbol("AM_unloadPics") fn unload_pics() void = pictures(false);

export @symbol("AM_LevelInit") fn level_init() void = {
	clear_marks();
	bounds();
	scale = divide(minimum,45875);
	if (scale > maximum) scale = minimum;
	inverse = divide(UNIT,scale);
};
export @symbol("AM_Stop") fn stop() void = {
	unload_pics();
	automapactive = 0;
	// Keep the original exit notification's field order.
	let e = event { code = 1, key = 0x616d7800, ... };
	notify(&e);
	stopped = true;
};
export @symbol("AM_Start") fn start() void = {
	if (!stopped) stop();
	stopped = false;
	if (level != gamemap || episode != gameepisode) {
		level_init();
		level = gamemap;
		episode = gameepisode;
	};
	init();
	load_pics();
};

fn rescale(s: int) void = {
	scale = s;
	inverse = divide(UNIT,s);
	resize();
};
export @symbol("AM_minOutWindowScale") fn far() void = rescale(minimum);
export @symbol("AM_maxOutWindowScale") fn near() void = rescale(maximum);
export @symbol("AM_changeWindowScale") fn change() void = {
	const s = mul(scale,zoom);
	if (s < minimum) far() else if (s > maximum) near() else rescale(s);
};

fn press(k: int) int = {
	const p = &players[local];
	if (k == key_map_east || k == key_map_west) {
		if (follow) return 0;
		pan.x = if (k == key_map_east) world(4) else -world(4);
	} else if (k == key_map_north || k == key_map_south) {
		if (follow) return 0;
		pan.y = if (k == key_map_north) world(4) else -world(4);
	} else if (k == key_map_zoomout) zoom = 64250
	else if (k == key_map_zoomin) zoom = 66846
	else if (k == key_map_toggle) {
		full = false;
		viewactive = 1;
		stop();
	} else if (k == key_map_maxzoom) {
		full = !full;
		if (full) {
			save();
			far();
		} else restore();
	} else if (k == key_map_follow) {
		follow = !follow;
		previous.x = MAX;
		p.message = if (follow) cstr("Follow Mode ON\0") else cstr("Follow Mode OFF\0");
	} else if (k == key_map_grid) {
		grid = !grid;
		p.message = if (grid) cstr("Grid ON\0") else cstr("Grid OFF\0");
	} else if (k == key_map_mark) {
		format(&message,20,cstr("Marked Spot %d\0"),next_mark);
		p.message = &message;
		mark();
	} else if (k == key_map_clearmark) {
		clear_marks();
		p.message = cstr("All Marks Cleared\0");
	} else return 0;
	return 1;
};

export @symbol("AM_Responder") fn respond(e: *event) int = {
	const k = e.code;
	if (automapactive == 0) {
		if (e.kind != 0 || k != key_map_toggle) return 0;
		start();
		viewactive = 0;
		return 1;
	};
	if (e.kind == 0) {
		const used = press(k);
		if (deathmatch == 0 && check(&cheat_amap,e.key: u8) != 0) {
			reveal = (reveal+1)%3;
			return 0;
		};
		return used;
	};
	if (e.kind == 1) {
		if (k == key_map_east || k == key_map_west) {
			if (!follow) pan.x = 0;
		} else if (k == key_map_north || k == key_map_south) {
			if (!follow) pan.y = 0;
		} else if (k == key_map_zoomout || k == key_map_zoomin) zoom = UNIT;
	};
	return 0;
};

export @symbol("AM_doFollowPlayer") fn track() void = {
	const m = players[local].body;
	if (previous.x == m.x && previous.y == m.y) return;
	center(world(pixels(m.x)),world(pixels(m.y)));
	previous = point { x = m.x, y = m.y };
};
export @symbol("AM_updateLightLev") fn pulse() void = {
	if (ticks <= next_tick) return;
	light = levels[phase];
	phase = (phase+1)%8;
	next_tick = ticks+6-ticks%6;
};
export @symbol("AM_Ticker") fn tick() void = {
	if (automapactive == 0) return;
	ticks += 1;
	if (follow) track();
	if (zoom != UNIT) change();
	if (pan.x != 0 || pan.y != 0) move();
};
export @symbol("AM_clearFB") fn clear(color: int) void = {
	fill(fb,color,(WIDTH*HEIGHT): size);
};

fn outside(x: int, y: int) int = {
	let code = if (x < 0) 1 else if (x >= WIDTH) 2 else 0;
	if (y < 0) code |= 8 else if (y >= HEIGHT) code |= 4;
	return code;
};

export @symbol("AM_clipMline") fn clip(s: *stroke, f: *stroke) int = {
	if ((s.x < view.x && s.u < view.x) || (s.y < view.y && s.v < view.y) ||
			(s.x > view.x+view.w && s.u > view.x+view.w) ||
			(s.y > view.y+view.h && s.v > view.y+view.h)) return 0;
	f.x = project_x(s.x);
	f.y = project_y(s.y);
	f.u = project_x(s.u);
	f.v = project_y(s.v);
	for (true) {
		const a = outside(f.x,f.y), b = outside(f.u,f.v);
		if ((a & b) != 0) return 0;
		if ((a | b) == 0) return 1;
		const edge = if (a != 0) a else b;
		const dx = f.u-f.x, dy = f.v-f.y;
		let x = 0, y = 0;
		if ((edge & 12) != 0) {
			// The bottom intersection uses the image height, then snaps one row up.
			const row = if ((edge & 8) != 0) 0 else HEIGHT;
			x = f.x+dx*(row-f.y)/dy;
			y = if (row == 0) 0 else HEIGHT-1;
		} else {
			x = if ((edge & 2) != 0) WIDTH-1 else 0;
			y = f.y+dy*(x-f.x)/dx;
		};
		if (a != 0) {
			f.x = x;
			f.y = y;
		} else {
			f.u = x;
			f.v = y;
		};
	};
};

export @symbol("AM_drawFline") fn raster(f: *stroke, color: int) void = {
	if ((outside(f.x,f.y) | outside(f.u,f.v)) != 0) return;
	let x = f.x, y = f.y;
	const dx = abs(f.u-x), dy = abs(f.v-y);
	const sx = if (x > f.u) -1 else 1;
	const sy = if (y > f.v) -1 else 1;
	let err = dx-dy;
	for (true) {
		fb[y*WIDTH+x] = color: u8;
		if (x == f.u && y == f.v) return;
		const twice = 2*err;
		if (twice >= -dy) {
			err -= dy;
			x += sx;
		};
		if (twice <= dx) {
			err += dx;
			y += sy;
		};
	};
};

export @symbol("AM_drawMline") fn draw(s: *stroke, color: int) void = {
	let f = stroke { ... };
	if (clip(s,&f) != 0) raster(&f,color);
};
fn segment(x: int, y: int, u: int, v: int, color: int) void = {
	let s = stroke { x = x, y = y, u = u, v = v };
	draw(&s,color);
};

fn first_line(n: int, origin: int) int = {
	const rem = (n-origin)%BLOCK;
	return if (rem == 0) n else n+BLOCK-rem;
};
export @symbol("AM_drawGrid") fn draw_grid(color: int) void = {
	const right = view.x+view.w, top = view.y+view.h;
	for (let x = first_line(view.x,bmaporgx); x < right; x += BLOCK)
		segment(x,view.y,x,top,color);
	for (let y = first_line(view.y,bmaporgy); y < top; y += BLOCK)
		segment(view.x,y,right,y,color);
};

fn paint(w: *wall) int = {
	if (reveal == 0 && (w.flags & 128) != 0) return -1;
	if (reveal == 0 && (w.flags & 256) == 0)
		return if (players[local].powers[4] != 0) 99 else -1;
	if (w.back == null) return 176+light;
	if (w.special == 39) return 184;
	if ((w.flags & 32) != 0) return 176+light;
	const back = w.back as *sector;
	if (back.floor != w.front.floor) return 64+light;
	if (back.ceiling != w.front.ceiling) return 231+light;
	return if (reveal != 0) 96+light else -1;
};
export @symbol("AM_drawWalls") fn walls() void = {
	for (let i = 0; i < numlines; i += 1) {
		const w = &lines[i], color = paint(w);
		if (color >= 0) segment(w.a.x,w.a.y,w.b.x,w.b.y,color);
	};
};

export @symbol("AM_rotate") fn rotate(x: *int, y: *int, angle: uint) void = {
	const i = angle>>19;
	const c = finesine[i+2048], s = finesine[i];
	const u = mul(*x,c)-mul(*y,s);
	*y = mul(*x,s)+mul(*y,c);
	*x = u;
};

fn glyph(s: *stroke, factor: int, angle: uint, color: int, x: int, y: int) void = {
	let l = *s;
	if (factor != 0) {
		l.x = mul(factor,l.x);
		l.y = mul(factor,l.y);
		l.u = mul(factor,l.u);
		l.v = mul(factor,l.v);
	};
	if (angle != 0) {
		rotate(&l.x,&l.y,angle);
		rotate(&l.u,&l.v,angle);
	};
	segment(l.x+x,l.y+y,l.u+x,l.v+y,color);
};
export @symbol("AM_drawLineCharacter") fn character(shape: *[*]stroke, n: int, factor: int,
		angle: uint, color: int, x: int, y: int) void = {
	for (let i = 0; i < n; i += 1) glyph(&shape[i],factor,angle,color,x,y);
};

fn edge(m: *actor, color: int, x: int, y: int, u: int, v: int) void = {
	let s = stroke { x = x, y = y, u = u, v = v };
	glyph(&s,0,m.angle,color,m.x,m.y);
};

def R: int = 128*UNIT/7;
fn arrow(m: *actor, color: int, detailed: bool) void = {
	const tail = -R+R/8, h = if (detailed) R/6 else R/4;
	edge(m,color,tail,0,R,0);
	for (let sign = 1; sign >= -1; sign -= 2) {
		edge(m,color,R,0,R-R/2,sign*h);
		edge(m,color,tail,0,-R-R/8,sign*h);
		edge(m,color,-R+3*R/8,0,tail,sign*h);
	};
	if (!detailed) return;
	edge(m,color,-R/2,0,-R/2,-h);
	edge(m,color,-R/2,-h,-R/2+h,-h);
	edge(m,color,-R/2+h,-h,-R/2+h,R/4);
	edge(m,color,-h,0,-h,-h);
	edge(m,color,-h,-h,0,-h);
	edge(m,color,0,-h,0,R/4);
	edge(m,color,h,R/4,h,-R/7);
	edge(m,color,h,-R/7,h+R/32,-R/7-R/32);
	edge(m,color,h+R/32,-R/7-R/32,h+R/10,-R/7);
};

export @symbol("AM_drawPlayers") fn draw_players() void = {
	if (netgame == 0) {
		arrow(players[local].body,209,reveal != 0);
		return;
	};
	const colors: [4]int = [112,96,64,176];
	for (let i = 0; i < 4; i += 1) {
		if (playeringame[i] == 0 || (deathmatch != 0 && singledemo == 0 && i != local)) continue;
		const color = if (players[i].powers[2] != 0) 246 else colors[i];
		arrow(players[i].body,color,false);
	};
};

export @symbol("AM_drawThings") fn things(color: int, range: int) void = {
	const h = 45875*16, x = -8*UNIT, u = 16*UNIT;
	for (let i = 0; i < numsectors; i += 1) {
		let t = sectors[i].things;
		for (t != null) {
			const m = t as *actor;
			edge(m,color+light,x,-h,u,0);
			edge(m,color+light,u,0,x,h);
			edge(m,color+light,x,h,x,-h);
			t = m.next;
		};
	};
};

export @symbol("AM_drawMarks") fn marks() void = {
	for (let i = 0; i < 10; i += 1) {
		if (markers[i].x == -1) continue;
		const x = project_x(markers[i].x), y = project_y(markers[i].y);
		if (x >= 0 && x <= WIDTH-5 && y >= 0 && y <= HEIGHT-6)
			patch(x,y,digits[i] as *opaque);
	};
};
export @symbol("AM_drawCrosshair") fn aim(color: int) void = {
	fb[WIDTH*(HEIGHT+1)/2] = color: u8;
};
export @symbol("AM_Drawer") fn render() void = {
	if (automapactive == 0) return;
	clear(0);
	if (grid) draw_grid(104);
	walls();
	draw_players();
	if (reveal == 2) things(112,16);
	aim(96);
	marks();
	dirty(0,0,WIDTH,HEIGHT);
};
