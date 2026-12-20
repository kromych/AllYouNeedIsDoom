// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const Text = [*:0]const u8;
const Callback = *const fn () callconv(.c) void;
const Hook = struct {
    run: Callback,
    on_error: bool,
    next: ?*Hook,
};
var hooks: ?*Hook = null;
var quitting = false;

extern var myargc: i32;
extern var myargv: [*]Text;
extern fn malloc(n: usize) ?*anyopaque;
extern fn atoi(s: Text) i32;
extern fn strlen(s: Text) usize;
extern fn puts(s: Text) i32;
extern fn putchar(c: i32) i32;
extern fn strcasecmp(a: Text, b: Text) i32;
extern fn M_CheckParmWithArgs(key: Text, count: i32) i32;
extern fn M_StrToInt(s: Text, out: *i32) i32;
extern fn DoomErrorInt(format: [*:0]const u8, value: i32) noreturn;
extern fn I_Error(msg: Text, ...) noreturn;
extern fn DoomZoneLog(base: *anyopaque, n: i32) void;

export fn I_AtExit(run: Callback, on_error: i32) void {
    const mem = malloc(@sizeOf(Hook)) orelse I_Error("Cannot register exit callback");
    const hook: *Hook = @ptrCast(@alignCast(mem));
    hook.* = .{ .run = run, .on_error = on_error != 0, .next = hooks };
    hooks = hook;
}

fn finish(failed: bool) void {
    var current = hooks;
    while (current) |hook| : (current = hook.next) {
        if (!failed or hook.on_error) hook.run();
    }
}

export fn I_Quit() void {
    finish(false);
}
export fn DoomQuitError() void {
    finish(true);
}
export fn DoomBeginError() i32 {
    if (quitting) return 1;
    quitting = true;
    return 0;
}
export fn I_Tactile(_: i32, _: i32, _: i32) void {}
export fn I_ConsoleStdout() i32 {
    return 0;
}

export fn I_ZoneBase(bytes: *i32) *anyopaque {
    const pos = M_CheckParmWithArgs("-mb", 1);
    const mb = if (pos > 0) atoi(myargv[@intCast(pos + 1)]) else 6;
    bytes.* = mb *% 1024 *% 1024;
    const base = malloc(@intCast(bytes.*)) orelse DoomErrorInt("Unable to allocate %i MiB of RAM for zone", mb);
    DoomZoneLog(base, bytes.*);
    return base;
}

export fn I_PrintBanner(msg: Text) void {
    const len = strlen(msg);
    if (len < 70) {
        for (0..35 - len / 2) |_| _ = putchar(' ');
    }
    _ = puts(msg);
}

export fn I_PrintDivider() void {
    for (0..75) |_| _ = putchar('=');
    _ = putchar('\n');
}

export fn I_PrintStartupBanner(msg: Text) void {
    I_PrintDivider();
    I_PrintBanner(msg);
    I_PrintDivider();
    _ = puts(" Doom Generic is free software, covered by the GNU General Public");
    _ = puts(" License.  There is NO warranty; not even for MERCHANTABILITY or FITNESS");
    _ = puts(" FOR A PARTICULAR PURPOSE. You are welcome to change and distribute");
    _ = puts(" copies under certain conditions. See the source for more information.");
    I_PrintDivider();
}

const Dump = [10]u8;
const dos: Dump = .{ 0x57, 0x92, 0x19, 0, 0xf4, 6, 0x70, 0, 0x16, 0 };
const win: Dump = .{ 0x9e, 0x0f, 0xc9, 0, 0x65, 4, 0x70, 0, 0x16, 0 };
const dosbox: Dump = .{ 0, 0, 0, 0xf1, 0, 0, 0, 0, 7, 0 };
var custom: Dump = @splat(0);
var memory: ?*const Dump = null;

fn selectMemory() *const Dump {
    const pos = M_CheckParmWithArgs("-setmem", 1);
    if (pos == 0) return &dos;
    const start: usize = @intCast(pos + 1);
    const arg = myargv[start];
    if (strcasecmp(arg, "dos622") == 0) return &dos;
    if (strcasecmp(arg, "dos71") == 0) return &win;
    if (strcasecmp(arg, "dosbox") == 0) return &dosbox;
    // Preserve the two increments per argument in the original.
    for (myargv[start..@as(usize, @intCast(myargc))], 0..) |s, i| {
        if (i == 5 or s[0] == '-') break;
        var v: i32 = 0;
        _ = M_StrToInt(s, &v);
        custom[i * 2] = @truncate(@as(u32, @bitCast(v)));
    }
    return &custom;
}

export fn I_GetMemoryValue(start: u32, dest: [*]u8, size: i32) i32 {
    if (memory == null) memory = selectMemory();
    if (size != 1 and size != 2 and size != 4) return 0;
    const n: usize = @intCast(size);
    if (start > 10 - n) return 0;
    @memcpy(dest[0..n], memory.?[start..][0..n]);
    return 1;
}
