// SPDX-License-Identifier: GPL-2.0-or-later
// The runtime entry points that compiled Hare calls. The port allocates only
// through C, so rt.malloc, rt.free, rt.ensure and rt.unensure are left out.
@symbol("abort") fn terminate() never;
@symbol("write") fn write(fd: int, bytes: *opaque, n: size) size;
@symbol("memcpy") fn copy_bytes(dst: *opaque, src: *opaque, n: size) *opaque;
@symbol("memmove") fn move_bytes(dst: *opaque, src: *opaque, n: size) *opaque;
@symbol("memset") fn fill_bytes(dst: *opaque, c: int, n: size) *opaque;

fn put(s: str) void = {
	write(2, *(&s: **opaque), len(s));
};

fn put_number(n: u64) void = {
	if (n >= 10) put_number(n / 10);
	const digit = '0': u8 + (n % 10): u8;
	write(2, &digit, 1);
};

export @symbol("rt.abort") fn fail(path: *str, line: u64, col: u64, msg: str) never = {
	put("Abort: ");
	put(*path);
	put(":");
	put_number(line);
	put(":");
	put_number(col);
	put(": ");
	put(msg);
	put("\n");
	terminate();
};

// In the order of the compiler's reason codes.
const reasons: [_]str = [
	"slice or array access out of bounds",
	"type assertion failed",
	"unreachable code",
	"slice allocation capacity smaller than initializer",
	"assertion failed",
	"error occurred",
];

export @symbol("rt.abort_fixed") fn fail_fixed(path: *str, line: u64,
		col: u64, reason: u64) never = {
	fail(path, line, col, if (reason < len(reasons): u64) reasons[reason: size] else "abort");
};

export @symbol("rt.memcpy") fn copy(dst: *opaque, src: *opaque, n: size) void = {
	copy_bytes(dst, src, n);
};

export @symbol("rt.memmove") fn move(dst: *opaque, src: *opaque, n: size) void = {
	move_bytes(dst, src, n);
};

export @symbol("rt.memset") fn fill(dst: *opaque, val: u8, n: size) void = {
	fill_bytes(dst, val: int, n);
};

export @symbol("rt.strcmp") fn equal(a: str, b: str) bool = {
	if (len(a) != len(b)) return false;
	const x = *(&a: **[*]u8), y = *(&b: **[*]u8);
	for (let i = 0z; i < len(a); i += 1) if (x[i] != y[i]) return false;
	return true;
};

// A C entry point does not run the Hare runtime's @init list.
@symbol("D_InitQuitMessages") fn init_messages() void;
@symbol("D_InitSounds") fn init_sounds() void;
@symbol("D_InitActors") fn init_actors() void;
export @symbol("DoomInitTables") fn init_tables() void = {
	init_messages();
	init_sounds();
	init_actors();
};
