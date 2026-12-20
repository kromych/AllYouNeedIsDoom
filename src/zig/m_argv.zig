// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
export var myargc: c_int = 0;
export var myargv: [*][*:0]u8 = undefined;
extern fn strcasecmp(a: [*:0]const u8, b: [*:0]const u8) c_int;

export fn M_CheckParmWithArgs(name: [*:0]const u8, required: c_int) c_int {
    var i: c_int = 1;
    while (i < myargc - required) : (i += 1) {
        if (strcasecmp(name, myargv[@intCast(i)]) == 0) return i;
    }
    return 0;
}

export fn M_CheckParm(name: [*:0]const u8) c_int {
    return M_CheckParmWithArgs(name, 0);
}

export fn M_ParmExists(name: [*:0]const u8) c_int {
    return @intFromBool(M_CheckParm(name) != 0);
}

// The pinned configuration disables response-file expansion.
export fn M_FindResponseFile() void {}

extern fn DoomPathSeparator() c_int;
export fn M_GetExecutableName() [*:0]u8 {
    const path = myargv[0];
    const separator: u8 = @intCast(DoomPathSeparator());
    var start: usize = 0;
    var i: usize = 0;
    while (path[i] != 0) : (i += 1) {
        if (path[i] == separator) start = i + 1;
    }
    return path + start;
}

extern fn D_TryFindWADByName(name: [*:0]u8) [*:0]u8;
extern fn W_AddFile(path: [*:0]u8) ?*anyopaque;
extern fn printf(fmt: [*:0]const u8, ...) c_int;
extern fn I_Error(msg: [*:0]const u8, ...) noreturn;

export fn W_ParseCommandLine() c_int {
    var modified = false;
    var loading = false;
    const args = myargv[0..@intCast(myargc)];
    for (args[1..], 1..) |arg, i| {
        if (arg[0] == '-' or !loading) {
            loading = strcasecmp(arg, "-file") == 0;
            if (loading and (i + 1 == args.len or args[i + 1][0] == '-'))
                I_Error("-file requires a filename");
            continue;
        }
        if (arg[0] == 0) I_Error("-file requires a filename");
        const path = D_TryFindWADByName(arg);
        _ = printf(" adding %s\n", path);
        _ = W_AddFile(path) orelse I_Error("Cannot load -file '%s'", path);
        modified = true;
    }
    return @intFromBool(modified);
}
