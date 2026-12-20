// Copyright (C) 1993-1996 Id Software, Inc., 1993-2008 Raven Software,
// 2005-2014 Simon Howard, 2015 Florian
// SPDX-License-Identifier: GPL-2.0-or-later
extern fn M_BindVariable(name: [*:0]const u8, location: *c_int) void;

const Axis = struct { index: i32, invert: i32 = 0 };
var enabled: i32 = 0;
var device: i32 = -1;
var horizontal = Axis{ .index = 0 };
var vertical = Axis{ .index = 1 };
var strafe = Axis{ .index = -1 };
var buttons = [_]i32{ 0, 1, 2, 3, 4, 5, 6, 7, 8, 9 };

export fn I_BindJoystickVariables() void {
    M_BindVariable("use_joystick", &enabled);
    M_BindVariable("joystick_index", &device);
    M_BindVariable("joystick_x_axis", &horizontal.index);
    M_BindVariable("joystick_y_axis", &vertical.index);
    M_BindVariable("joystick_strafe_axis", &strafe.index);
    M_BindVariable("joystick_x_invert", &horizontal.invert);
    M_BindVariable("joystick_y_invert", &vertical.invert);
    M_BindVariable("joystick_strafe_invert", &strafe.invert);
    const prefix = "joystick_physical_button";
    var name: [prefix.len + 2]u8 = undefined;
    @memcpy(name[0..prefix.len], prefix);
    name[prefix.len + 1] = 0;
    for (&buttons, 0..) |*button, i| {
        name[prefix.len] = '0' + @as(u8, @intCast(i));
        M_BindVariable(name[0 .. prefix.len + 1 :0], button);
    }
}

// No SDL joystick, CD or text display in the headless configuration.
export fn I_InitJoystick() void {}
export fn I_UpdateJoystick() void {}
export fn I_ShutdownJoystick() void {}
export fn I_Endoom(_: [*]u8) void {}

export var cd_Error: c_int = 0;
export fn I_CDMusInit() c_int {
    return 0;
}
export fn I_CDMusPrintStartup() void {}
export fn I_CDMusPlay(_: c_int) c_int {
    return 0;
}
export fn I_CDMusStop() c_int {
    return 0;
}
export fn I_CDMusResume() c_int {
    return 0;
}
export fn I_CDMusSetVolume(_: c_int) c_int {
    cd_Error = 0;
    return 0;
}
export fn I_CDMusFirstTrack() c_int {
    return 0;
}
export fn I_CDMusLastTrack() c_int {
    return 0;
}
export fn I_CDMusTrackLength(_: c_int) c_int {
    return 0;
}

export var net_client_connected: c_int = 0;
export var drone: c_int = 0;
export fn I_InitTimidityConfig() void {}
