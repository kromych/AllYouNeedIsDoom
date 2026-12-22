// Copyright (C) 1993-1996 Id Software, Inc., 1993-2008 Raven Software,
// 2005-2014 Simon Howard, 2015 Florian
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::devices;

extern fn void bind(char* name, int* location) @cname("M_BindVariable");
extern fn void* memcpy(void* dst, void* src, usz n);

struct Axis { int index, invert; }
int enabled;
int device = -1;
Axis horizontal;
Axis vertical = { 1, 0 };
Axis strafe = { -1, 0 };
int[10] buttons = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 9 };

fn void configure() @export("I_BindJoystickVariables")
{
    bind("use_joystick", &enabled);
    bind("joystick_index", &device);
    bind("joystick_x_axis", &horizontal.index);
    bind("joystick_y_axis", &vertical.index);
    bind("joystick_strafe_axis", &strafe.index);
    bind("joystick_x_invert", &horizontal.invert);
    bind("joystick_y_invert", &vertical.invert);
    bind("joystick_strafe_invert", &strafe.invert);
    // NUM_VIRTUAL_BUTTONS is ten, so one decimal digit names every key.
    char[26] name;
    memcpy(&name[0], "joystick_physical_button0", name.len);
    for (int i = 0; i < buttons.len; i++)
    {
        name[name.len - 2] = (char)('0' + i);
        bind(&name[0], &buttons[i]);
    }
}

// This build has no SDL joystick, CD or text display.
fn void init() @export("I_InitJoystick") {}
fn void update() @export("I_UpdateJoystick") {}
fn void shutdown() @export("I_ShutdownJoystick") {}
fn void end_screen(char* data) @export("I_Endoom") {}

int cd_error @export("cd_Error");
fn int cd_init() @export("I_CDMusInit") => 0;
fn void cd_startup() @export("I_CDMusPrintStartup") {}
fn int play(int track) @export("I_CDMusPlay") => 0;
fn int stop() @export("I_CDMusStop") => 0;
fn int resume() @export("I_CDMusResume") => 0;
fn int volume(int value) @export("I_CDMusSetVolume")
{
    cd_error = 0;
    return 0;
}
fn int first() @export("I_CDMusFirstTrack") => 0;
fn int last() @export("I_CDMusLastTrack") => 0;
fn int duration(int track) @export("I_CDMusTrackLength") => 0;

int net_client_connected @export("net_client_connected");
int drone @export("drone");
fn void midi_init() @export("I_InitTimidityConfig") {}
