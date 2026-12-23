// SPDX-License-Identifier: GPL-2.0-or-later
export type text = *[*]u8;
type texture = struct { id: u32, width: int, height: int, levels: int, format: int };
type image = struct { pixels: *opaque, width: int, height: int, levels: int, format: int };
type rect = struct { x: f32, y: f32, w: f32, h: f32 };
type delta = struct { x: f32, y: f32 };
type event = struct { kind: int, buttons: int, dx: int, dy: int, unused: int };

@symbol("DG_ScreenBuffer") let screen: *[*]u32;
@symbol("DoomInitTables") fn tables() void;
@symbol("doomgeneric_Create") fn create(argc: int, argv: *[*]text) void;
@symbol("doomgeneric_Tick") fn tick() void;
@symbol("I_AtExit") fn on_exit(hook: *fn() void, error: int) void;
@symbol("I_Quit") fn quit() void;
@symbol("D_GrabMouseCallback") fn grab() int;
@symbol("D_PostEvent") fn post(e: *event) void;
@symbol("M_CheckParm") fn option(name: text) int;
@symbol("memset") fn fill(dst: *opaque, c: int, n: size) *opaque;
@symbol("exit") fn exit(status: int) never;

@symbol("SetConfigFlags") fn flags(bits: u32) void;
@symbol("InitWindow") fn open_window(w: int, h: int, title: text) void;
@symbol("IsWindowReady") fn ready() bool;
@symbol("SetExitKey") fn exit_key(key: int) void;
@symbol("GetWorkingDirectory") fn directory() text;
@symbol("GetApplicationDirectory") fn app_directory() text;
@symbol("D_SetGameDirectory") fn set_directory(path: text) void;
@symbol("ChangeDirectory") fn change(path: text) int;
@symbol("strdup") fn duplicate(s: text) text;
@symbol("free") fn dispose(s: text) void;
@symbol("CloseWindow") fn close_window() void;
@symbol("WindowShouldClose") fn closing() bool;
@symbol("IsWindowFocused") fn focused() bool;
@symbol("GetScreenWidth") fn width() int;
@symbol("GetScreenHeight") fn height() int;
@symbol("GetRenderWidth") fn render_width() int;
@symbol("GetRenderHeight") fn render_height() int;
@symbol("rlDrawRenderBatchActive") fn flush() void;
@symbol("rlReadScreenPixels") fn read_pixels(w: int, h: int) *opaque;
@symbol("GetTime") fn seconds() f64;
@symbol("WaitTime") fn wait(seconds: f64) void;
@symbol("BeginDrawing") fn begin() void;
@symbol("EndDrawing") fn end() void;
@symbol("rlClearToBlack") fn clear() void;
@symbol("rlLoadImageTexture") fn load(tex: *texture, src: *image) void;
@symbol("rlRefreshTexture") fn upload(tex: *texture, pixels: *opaque) void;
@symbol("rlDrawImageTexture") fn draw(tex: *texture, src: *rect, dst: *rect) void;
@symbol("rlReleaseTexture") fn release(tex: *texture) void;
@symbol("rlImageColors") fn colors(src: *image) *opaque;
@symbol("UnloadImageColors") fn unload(p: *opaque) void;
@symbol("SaveFileData") fn save(name: text, data: *opaque, n: int) bool;
@symbol("IsKeyDown") fn down(key: int) bool;
@symbol("IsMouseButtonDown") fn button(index: int) bool;
@symbol("rlGetMouseDelta") fn motion(d: *delta) void;
@symbol("DisableCursor") fn capture() void;
@symbol("EnableCursor") fn ungrab() void;

fn cstr(s: str) text = *(&s: *text);
let tex: texture = texture { ... };
@symbol("R_ConfigureView") fn configure() int;
@symbol("R_PresentView") fn display(out: *[*]u32) void;
@symbol("R_CycleScale") fn cycle(key: int) void;
let frame_width: int = 640;
let frame_height: int = 400;
let rgba: [1024000]u32 = [0...];
let held: [347]bool = [false...];
let captured: bool = false;
let testing: bool = false;
let cycle_test: bool = false;
let timed: bool = false;
let finished: bool = false;
let clock: u64 = 35000;
let frames: int = 0;
let changes: int = 0;
export @symbol("DesktopSmoke") fn offscreen() int = if (testing) 1 else 0;

// Settings are shared by the desktop ports. Values are decimal. Bindings use
// raylib keyboard codes, separate from the engine's original key numbers.
@symbol("DoomPreferencesPath") fn settings_path() nullable *[*]u8;
@symbol("DoomTempPath") fn temporary(path: text) nullable *[*]u8;
@symbol("DoomReplaceFile") fn replace(tmp: text, path: text) int;
@symbol("fopen") fn open(path: text, mode: text) nullable *opaque;
@symbol("fread") fn read(p: *opaque, size_: size, n: size, f: *opaque) size;
@symbol("fwrite") fn write(p: *opaque, size_: size, n: size, f: *opaque) size;
@symbol("fclose") fn close(f: *opaque) int;
@symbol("remove") fn remove(path: text) int;
@symbol("strlen") fn length(s: text) size;
@symbol("DoomFormatInt") fn format(p: text, n: size, fmt: text, i: int) void;
@symbol("R_GetRenderPreference") fn render_scale() int;
@symbol("R_GetArtPreference") fn art_scale() int;
@symbol("R_GetFilterPreference") fn filter() int;
@symbol("I_UpdateSound") fn pump() void;
@symbol("ST_GodMode") fn god_mode() int;
let musicVolume: int;
let sfxVolume: int;
let mouseSensitivity: int;
let screenblocks: int;
let detailLevel: int;
let showMessages: int;
let usegamma: int;
const labels: [18]str = [
	"render_scale=", "art_scale=", "mmpx=", "music_volume=", "sfx_volume=",
	"mouse_sensitivity=", "screenblocks=", "detaillevel=", "show_messages=", "usegamma=",
	"key_forward=", "key_backward=", "key_left=", "key_right=", "key_use=", "key_fire=", "key_run=", "always_run=",
];
let prefs: [18]int = [4,8,0,8,8,5,10,0,1,0,87,83,65,68,69,341,340,0];
let config: nullable *[*]u8 = null;

export @symbol("DesktopPreference") fn preference(i: int, fallback: int) int =
	if (i >= 0 && i < 18) prefs[i] else fallback;

fn valid(i: int, n: int) bool = switch (i) {
case 0,1 => yield n == 1 || n == 2 || n == 4 || (i == 1 && n == 8);
case 2,7,8,17 => yield n <= 1;
case 3,4 => yield n <= 15;
case 5 => yield n <= 9;
case 6 => yield n >= 3 && n <= 11;
case 9 => yield n <= 4;
case => yield (n >= 32 && n <= 96) || (n >= 340 && n <= 346);
};

fn parse(line: text, n: int) void = {
	if (n > 0 && line[n-1] == 13) n -= 1;
	for (let i = 0; i < 18; i += 1) {
		const name = labels[i], key = cstr(name);
		const end = len(name): int;
		if (n <= end || n > end+3) continue;
		let j = 0;
		for (j < end && line[j] == key[j]) j += 1;
		if (j != end) continue;
		let value = 0;
		for (j < n; j += 1) {
			if (line[j] < 48 || line[j] > 57) return;
			value = value*10 + (line[j]: int)-48;
		};
		if (valid(i, value)) prefs[i] = value;
		return;
	};
};

fn restore() void = {
	if ((testing || timed) && option(cstr("-test-prefs\0")) == 0) return;
	config = settings_path();
	if (config == null) return;
	const file = open(config as *[*]u8, cstr("rb\0"));
	if (file == null) return;
	let data: [4096]u8 = [0...];
	const n = read(&data, 1, len(data), file as *opaque): int;
	close(file as *opaque);
	if (n == 4096) {
		config = null;
		return;
	};
	let start = 0;
	for (let i = 0; i <= n; i += 1) {
		if (i != n && data[i] != 10) continue;
		parse(&data[start]: text, i-start);
		start = i+1;
	};
	musicVolume = prefs[3];
	sfxVolume = prefs[4];
	mouseSensitivity = prefs[5];
	screenblocks = prefs[6];
	detailLevel = prefs[7];
	showMessages = prefs[8];
	usegamma = prefs[9];
};

export @symbol("DesktopRemember") fn remember() void = {
	if (config == null) return;
	const path = config as *[*]u8;
	if (render_scale() != 0) {
		prefs[0] = render_scale();
		prefs[1] = art_scale();
		prefs[2] = filter();
	};
	prefs[3] = musicVolume;
	prefs[4] = sfxVolume;
	prefs[5] = mouseSensitivity;
	prefs[6] = screenblocks;
	prefs[7] = detailLevel;
	prefs[8] = showMessages;
	prefs[9] = usegamma;
	const name = temporary(path);
	if (name == null) return;
	const tmp = name as *[*]u8;
	defer dispose(tmp);
	const file = open(tmp, cstr("wb\0"));
	if (file == null) return;
	const f = file as *opaque;
	let ok = true;
	for (let i = 0; i < 18; i += 1) {
		let number: [16]u8 = [0...];
		format(&number,16,cstr("%i\n\0"),prefs[i]);
		const key = labels[i], n = length(&number);
		if (write(cstr(key),1,len(key),f) != len(key) || write(&number,1,n,f) != n) {
			ok = false;
			break;
		};
	};
	if (close(f) != 0 || !ok || replace(tmp,path) != 0) remove(tmp);
};

let letter: int = -1;
let sources: [256]int = [0...];
let help_test = false;
let cheat_test = false;
export @symbol("DesktopInputText") fn physical() int = letter;

fn simulated(i: int) bool = {
	if (help_test) return i == 290 && frames >= 55 && frames < 60;
	if (cheat_test) {
		const sequence: [5]int = [73,68,68,81,68];
		const t = frames-55;
		return t >= 0 && t < 30 && t%6 < 2 && sequence[t/6] == i;
	};
	return (i == 87 && frames >= 55 && frames < 73) ||
		(i == 341 && frames >= 65 && frames < 101) ||
		(cycle_test && ((i == 300 && frames >= 75 && frames < 80) ||
		(i == 301 && ((frames >= 85 && frames < 90) || (frames >= 95 && frames < 100)))));
};

export @symbol("DG_Init") fn init() void = {
	set_directory(app_directory());
	testing = option(cstr("-smoke\0")) != 0;
	timed = option(cstr("-window-test\0")) != 0;
	help_test = testing && option(cstr("-test-help\0")) != 0;
	cheat_test = testing && option(cstr("-test-cheats\0")) != 0;
	restore();
	if (configure() != 0) {
		frame_width = 1280;
		frame_height = 800;
	};
	fill(screen, 0, size([256000]u32));
	cycle_test = testing && option(cstr("-cycle-scales\0")) != 0;
	if (testing) return;
	flags(if (timed) 0x2084u32 else 0x2004u32); // hide the high-DPI window during tests
	const cwd = duplicate(directory());
	open_window(960, 720, cstr("All You Need Is Doom\0"));
	change(cwd);
	dispose(cwd);
	if (!ready()) exit(1);
	exit_key(0);
	let src = image { pixels = &rgba, width = frame_width, height = frame_height, levels = 1, format = 7 };
	load(&tex, &src);
	if (tex.id == 0) exit(1);
};

export @symbol("DG_SetWindowTitle") fn title(name: text) void = {
	// Keep the application title when the engine announces the IWAD.
	_ = name;
};
export @symbol("DG_GetTicksMs") fn ticks() u32 = {
	if (testing) return ((clock + 34) / 35): u32;
	return 1000 + (seconds() * 1000.0f64): u32;
};
export @symbol("DG_SleepMs") fn sleep(ms: u32) void = {
	if (testing) clock += ms: u64 * 35 else wait(ms: f64 / 1000.0f64);
};

@symbol("rlGetMouseWheelMove") fn wheel(d: *delta) void;
let mousex: int;
let scroll: f32 = 0.0f32;
let turn: f32 = 0.0f32;
let posted: int = 0;
fn mouse() void = {
	const active = focused() && grab() != 0;
	if (active != captured) {
		if (active) capture() else ungrab();
		captured = active;
		scroll = 0.0f32;
		turn = 0.0f32;
		posted = 0;
		let reset = event { kind = 2, ... };
		post(&reset);
		return;
	};
	if (!active) return;
	let d = delta { ... };
	motion(&d);
	turn += d.x;
	wheel(&d);
	scroll += d.y;
};

// The game keeps the last movement it was sent and clears it on use.
// Send the unused movement again, or an event without any would erase it.
// An open menu would take the buttons for a choice.
fn post_mouse() void = {
	if (!captured || grab() == 0) return;
	let ev = event { kind = 2, ... };
	if (button(0)) ev.buttons |= 1;
	if (button(1)) ev.buttons |= 2;
	if (scroll >= 1.0f32 || scroll <= -1.0f32) {
		let pulse = event { kind = 2, buttons = ev.buttons | (if (scroll > 0.0f32) 8 else 16), ... };
		post(&pulse);
		scroll = 0.0f32;
	};
	if (mousex == 0) turn -= posted: f32;
	posted = turn: int;
	ev.dx = posted;
	post(&ev);
};

// The melt draws frames without asking for input.
export @symbol("DG_DropMouse") fn drop_mouse() void = {
	turn = 0.0f32;
	posted = 0;
	scroll = 0.0f32;
};

// Use the original 4:3 display aspect, including when resizing.
export @symbol("DG_DrawFrame") fn present() void = {
	frames += 1;
	if (testing) {
		clock += 1000;
		if (frames != 120) return;
	};
	if (frame_width == 1280) display(&rgba[0]: *[*]u32)
	else for (let i = 0; i < 256000; i += 1) {
		const p = screen[i];
		rgba[i] = 0xff000000u32 | ((p & 255) << 16) | (p & 0xff00) | ((p >> 16) & 255);
	};
	if (testing) {
		let src = image { pixels = &rgba, width = frame_width, height = frame_height, levels = 1, format = 7 };
		const pixels = colors(&src);
		if (!save(cstr("video.rgba\0"), pixels, frame_width * frame_height * 4)) exit(2);
		unload(pixels);
		return;
	};
	upload(&tex, &rgba);
	const w = width(): f32, h = height(): f32;
	const unit = if (w*3.0f32 < h*4.0f32) w/4.0f32 else h/3.0f32;
	let source = rect { w = frame_width: f32, h = frame_height: f32, ... };
	let dest = rect { x = w/2.0f32 - unit*2.0f32, y = h/2.0f32 - unit*1.5f32,
		w = unit*4.0f32, h = unit*3.0f32 };
	begin();
	clear();
	draw(&tex, &source, &dest);
	if (timed && frames == 120) {
		flush();
		const rw = render_width(), rh = render_height();
		const pixels = read_pixels(rw, rh);
		if (!save(cstr("window.rgba\0"), pixels, rw*rh*4)) exit(2);
		unload(pixels);
	};
	end();
	// Screen melts draw several frames without returning to the game tick.
	pump();
	if (!timed) mouse();
};

fn translate(key: int) int = {
	if (testing || grab() != 0) {
		const actions: [7]int = [173,175,160,161,162,163,182];
		for (let i = 0; i < 7; i += 1)
			if (prefs[10+i] == key) return actions[i];
		if (key == 32) return 162;
	};
	if (key >= 290 && key <= 299) return 187 + key - 290;
	switch (key) {
	case 256 => return 27;
	case 257 => return 13;
	case 258 => return 9;
	case 259 => return 127;
	case 262 => return 174;
	case 263 => return 172;
	case 264 => return 175;
	case 265 => return 173;
	case 284 => return 255;
	case 300, 301 => return key - 85;
	case 340, 344 => return 182;
	case 341, 345 => return 163;
	case 342, 346 => return 184;
	case => void;
	};
	if (key >= 65 && key <= 90) return key + 32;
	if (key < 128) return key;
	return 0;
};

// Remember the code sent on key-down even when a menu opens mid-press.
let sent: [347]u8 = [0...];
let polling: bool = false;
export @symbol("DG_GetKey") fn read_key(pressed: *int, key: *u8) int = {
	// The mouse goes first, as a key can open the menu. A release ends the poll.
	if (!polling) post_mouse();
	polling = false;
	for (let i = 32; i < 347; i += 1) {
		const active = if (testing) simulated(i) else focused() && down(i);
		if (active == held[i]) continue;
		held[i] = active;
		if (i == 268) {
			if (active && grab() != 0) prefs[17] = 1 - prefs[17];
			continue;
		};
		if (frame_width == 1280 && (i == 300 || i == 301)) {
			if (active) cycle(i);
			continue;
		};
		if (active) sent[i] = translate(i): u8;
		if (sent[i] == 0) continue;
		// Multiple physical keys can hold the same action.
		const code = sent[i];
		sources[code] += if (active) 1 else -1;
		if (sources[code] != (if (active) 1 else 0)) continue;
		letter = if (i >= 65 && i <= 90) i+32 else -1;
		*pressed = if (active) 1 else 0;
		*key = sent[i];
		changes += 1;
		polling = active;
		return 1;
	};
	return 0;
};

fn finish() void = { finished = true; };
export @symbol("main") fn run(argc: int, argv: *[*]text) int = {
	tables();
	create(argc, argv);
	on_exit(&finish, 0);
	on_exit(&remember, 0);
	for (!finished) {
		if (testing && frames >= 120) {
			remember();
			const expected = if (help_test) 2 else if (cheat_test) 10 else 4;
			if (cheat_test && god_mode() == 0) return 4;
			return if (changes == expected) 0 else 3;
		};
		if (!testing && (closing() || (timed && frames >= 120))) {
			quit();
			break;
		};
		tick();
	};
	if (!testing) {
		release(&tex);
		close_window();
	};
	return 0;
};
