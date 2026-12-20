// Copyright (C) 1993-1996 Id Software, Inc., 1993-2008 Raven Software,
// 2005-2014 Simon Howard, 2015 Florian
// SPDX-License-Identifier: GPL-2.0-or-later
// With ORIGCODE disabled the joystick has configuration but no SDL polling.
@symbol("M_BindVariable") fn bind(name: *[*]u8, value: *int) void;
@symbol("M_snprintf") fn format(dst: *[*]u8, n: size, fmt: *[*]u8, ...) int;
fn cstr(s: str) *[*]u8 = *(&s: **[*]u8);

let enabled: int = 0;
let device: int = -1;
let horizontal: int = 0;
let vertical: int = 1;
let strafe: int = -1;
let invert_x: int = 0;
let invert_y: int = 0;
let invert_strafe: int = 0;
let buttons: [10]int = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9];

export @symbol("I_BindJoystickVariables") fn configure() void = {
	bind(cstr("use_joystick\0"), &enabled);
	bind(cstr("joystick_index\0"), &device);
	bind(cstr("joystick_x_axis\0"), &horizontal);
	bind(cstr("joystick_y_axis\0"), &vertical);
	bind(cstr("joystick_strafe_axis\0"), &strafe);
	bind(cstr("joystick_x_invert\0"), &invert_x);
	bind(cstr("joystick_y_invert\0"), &invert_y);
	bind(cstr("joystick_strafe_invert\0"), &invert_strafe);
	let name: [32]u8 = [0...];
	for (let i = 0z; i < len(buttons); i += 1) {
		format(&name, len(name), cstr("joystick_physical_button%i\0"), i: int);
		bind(&name, &buttons[i]);
	};
};

export @symbol("I_InitJoystick") fn init() void = void;
export @symbol("I_UpdateJoystick") fn poll() void = void;
export @symbol("I_ShutdownJoystick") fn shutdown() void = void;

// The headless target has no text-mode display or physical CD drive.
export @symbol("I_Endoom") fn end_screen(data: *opaque) void = { _ = data; };
export @symbol("cd_Error") let cd_error: int = 0;
export @symbol("I_CDMusInit") fn cd_init() int = 0;
export @symbol("I_CDMusPrintStartup") fn cd_startup() void = void;
export @symbol("I_CDMusPlay") fn play(track: int) int = { _ = track; return 0; };
export @symbol("I_CDMusStop") fn stop() int = 0;
export @symbol("I_CDMusResume") fn resume() int = 0;
export @symbol("I_CDMusSetVolume") fn volume(value: int) int = {
	_ = value;
	cd_error = 0;
	return 0;
};
export @symbol("I_CDMusFirstTrack") fn first() int = 0;
export @symbol("I_CDMusLastTrack") fn last() int = 0;
export @symbol("I_CDMusTrackLength") fn duration(track: int) int = { _ = track; return 0; };

// dummy.c supplies the offline flags and the optional MIDI hook.
export let net_client_connected: int = 0;
export let drone: int = 0;
export @symbol("I_InitTimidityConfig") fn midi_init() void = void;
