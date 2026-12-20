// Hooks emitted by badc for checked array access and record assignment.
@symbol("abort") fn terminate() never;
@symbol("memcpy") fn copy_bytes(dst: *opaque, src: *opaque, n: size) *opaque;

export @symbol("rt.abort_fixed") fn fail(path: *str, line: u64,
		col: u64, reason: u64) never = {
	_ = path;
	_ = line;
	_ = col;
	_ = reason;
	terminate();
};

export @symbol("rt.memcpy") fn copy(dst: *opaque, src: *opaque, n: size) void = {
	copy_bytes(dst, src, n);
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
