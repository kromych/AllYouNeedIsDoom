// SPDX-License-Identifier: GPL-2.0-or-later
@symbol("myargc") let arg_count: int;
@symbol("myargv") let arg_values: *[*]*[*]u8;
@symbol("M_FindResponseFile") fn find_response_file() void;
@symbol("malloc") fn allocate(n: size) nullable *opaque;
@symbol("DG_Init") fn init_backend() void;
@symbol("D_DoomMain") fn doom_main() void;

export @symbol("DG_ScreenBuffer") let pixels: nullable *[*]u32 = null;

export @symbol("doomgeneric_Create") fn create(argc: int, argv: *[*]*[*]u8) void = {
	arg_count = argc;
	arg_values = argv;
	find_response_file();
	pixels = allocate(640 * 400 * size(u32)): nullable *[*]u32;
	init_backend();
	doom_main();
};
