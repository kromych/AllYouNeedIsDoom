// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export type text = *[*]u8;
export type callback = *fn() void;
type hook = struct { run: callback, on_error: bool, next: nullable *hook };
let hooks: nullable *hook = null;
let quitting: bool = false;
let myargc: int;
let myargv: *[*]text;
@symbol("malloc") fn alloc_bytes(n: size) nullable *opaque;
@symbol("atoi") fn atoi(s: text) int;
@symbol("strlen") fn length(s: text) size;
@symbol("puts") fn puts(s: text) int;
@symbol("putchar") fn put(c: int) int;
@symbol("strcasecmp") fn compare(a: text, b: text) int;
@symbol("M_CheckParmWithArgs") fn option(key: text, n: int) int;
@symbol("M_StrToInt") fn number(s: text, out: *int) int;
@symbol("I_Error") fn fail(fmt: text, ...) never;
@symbol("DoomZoneLog") fn zone_log(base: *opaque, n: int) void;

fn cstr(s: str) text = *(&s: *text);

export @symbol("I_AtExit") fn at_exit(run: callback, on_error: int) void = {
	const mem = alloc_bytes(size(hook));
	if (mem == null) fail(cstr("Cannot register exit callback\0"));
	const entry = (mem as *opaque): *hook;
	entry.run = run;
	entry.on_error = on_error != 0;
	entry.next = hooks;
	hooks = entry;
};

fn finish(error: bool) void = {
	let current = hooks;
	for (current != null) {
		const entry = current as *hook;
		if (!error || entry.on_error) {
			const run = entry.run;
			run();
		};
		current = entry.next;
	};
};

export @symbol("I_Quit") fn quit() void = finish(false);
export @symbol("DoomQuitError") fn quit_error() void = finish(true);
export @symbol("DoomBeginError") fn begin_error() int = {
	if (quitting) return 1;
	quitting = true;
	return 0;
};

export @symbol("I_Tactile") fn tactile(on: int, off: int, total: int) void = {
	_ = on;
	_ = off;
	_ = total;
};
export @symbol("I_ConsoleStdout") fn console() int = 0;

export @symbol("I_ZoneBase") fn zone(n: *int) *opaque = {
	const at = option(cstr("-mb\0"), 1);
	const mb = if (at > 0) atoi(myargv[at+1]) else 6;
	*n = mb * 1024 * 1024;
	const base = alloc_bytes(*n: size);
	if (base == null) fail(cstr("Unable to allocate %i MiB of RAM for zone\0"), mb);
	const p = base as *opaque;
	zone_log(p, *n);
	return p;
};

export @symbol("I_PrintBanner") fn banner(msg: text) void = {
	const spaces = 35 - (length(msg)/2): int;
	for (let i = 0; i < spaces; i += 1) put(32);
	puts(msg);
};

export @symbol("I_PrintDivider") fn divider() void = {
	for (let i = 0; i < 75; i += 1) put(61);
	put(10);
};

export @symbol("I_PrintStartupBanner") fn startup(msg: text) void = {
	divider();
	banner(msg);
	divider();
	puts(cstr(" Doom Generic is free software, covered by the GNU General Public\0"));
	puts(cstr(" License.  There is NO warranty; not even for MERCHANTABILITY or FITNESS\0"));
	puts(cstr(" FOR A PARTICULAR PURPOSE. You are welcome to change and distribute\0"));
	puts(cstr(" copies under certain conditions. See the source for more information.\0"));
	divider();
};

let dos: [10]u8 = [0x57, 0x92, 0x19, 0, 0xf4, 6, 0x70, 0, 0x16, 0];
let win: [10]u8 = [0x9e, 0x0f, 0xc9, 0, 0x65, 4, 0x70, 0, 0x16, 0];
let dosbox: [10]u8 = [0, 0, 0, 0xf1, 0, 0, 0, 0, 7, 0];
let custom: [10]u8 = [0...];
let memory: nullable *[10]u8 = null;

fn select_memory() *[10]u8 = {
	let pos = option(cstr("-setmem\0"), 1);
	if (pos == 0) return &dos;
	const arg = myargv[pos+1];
	if (compare(arg, cstr("dos622\0")) == 0) return &dos;
	if (compare(arg, cstr("dos71\0")) == 0) return &win;
	if (compare(arg, cstr("dosbox\0")) == 0) return &dosbox;
	// The original advances twice per argument, leaving odd bytes zero.
	for (let i = 0; i < 10; i += 2) {
		pos += 1;
		if (pos >= myargc || myargv[pos][0] == '-') break;
		let value = 0;
		number(myargv[pos], &value);
		custom[i] = value: u8;
	};
	return &custom;
};

export @symbol("I_GetMemoryValue") fn read_memory(start: uint, dst: text, n: int) int = {
	if (memory == null) memory = select_memory();
	if (n != 1 && n != 2 && n != 4) return 0;
	if (start > (10-n): uint) return 0;
	const dump = memory as *[10]u8;
	for (let i = 0; i < n; i += 1) dst[i] = dump[start + i: uint];
	return 1;
};
