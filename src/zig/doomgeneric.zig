// SPDX-License-Identifier: GPL-2.0-or-later
const Args = [*][*:0]u8;
extern var myargc: c_int;
extern var myargv: Args;
extern fn M_FindResponseFile() void;
extern fn malloc(size: usize) ?*anyopaque;
extern fn DG_Init() void;
extern fn D_DoomMain() void;

export var DG_ScreenBuffer: ?[*]u32 = null;

export fn doomgeneric_Create(argc: c_int, argv: Args) void {
    myargc = argc;
    myargv = argv;
    M_FindResponseFile();
    DG_ScreenBuffer = @ptrCast(@alignCast(malloc(640 * 400 * @sizeOf(u32))));
    DG_Init();
    D_DoomMain();
}
