(* Copyright (C) 1993-1996 Id Software, Inc., 1993-2008 Raven Software,
   2005-2014 Simon Howard, 2015 Florian
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Devices;
FROM SYSTEM IMPORT ADDRESS, ADR;
FROM DeviceIO IMPORT Flag, M_BindVariable, M_snprintf, CdError, Connected, Drone;
TYPE Buttons = ARRAY [0..9] OF INTEGER;
VAR enabled, device, horizontal, vertical, strafe, invertX, invertY, invertStrafe: INTEGER;
    buttons: Buttons;
    error, connected, drone: Flag;

PROCEDURE ["C"] I_BindJoystickVariables;
VAR i, rc: INTEGER; name: ARRAY [0..31] OF CHAR;
BEGIN
  M_BindVariable("use_joystick", enabled);
  M_BindVariable("joystick_index", device);
  M_BindVariable("joystick_x_axis", horizontal);
  M_BindVariable("joystick_y_axis", vertical);
  M_BindVariable("joystick_strafe_axis", strafe);
  M_BindVariable("joystick_x_invert", invertX);
  M_BindVariable("joystick_y_invert", invertY);
  M_BindVariable("joystick_strafe_invert", invertStrafe);
  FOR i := 0 TO HIGH(buttons) DO
    rc := M_snprintf(ADR(name), 32, "joystick_physical_button%i", i);
    M_BindVariable(name, buttons[i])
  END
END I_BindJoystickVariables;

(* The pinned configuration has no SDL joystick, CD or text display. *)
PROCEDURE ["C"] I_InitJoystick;
BEGIN END I_InitJoystick;
PROCEDURE ["C"] I_UpdateJoystick;
BEGIN END I_UpdateJoystick;
PROCEDURE ["C"] I_ShutdownJoystick;
BEGIN END I_ShutdownJoystick;
PROCEDURE ["C"] I_Endoom(data: ADDRESS);
BEGIN END I_Endoom;
PROCEDURE ["C"] I_CDMusInit(): INTEGER;
BEGIN RETURN 0 END I_CDMusInit;
PROCEDURE ["C"] I_CDMusPrintStartup;
BEGIN END I_CDMusPrintStartup;
PROCEDURE ["C"] I_CDMusPlay(track: INTEGER): INTEGER;
BEGIN RETURN 0 END I_CDMusPlay;
PROCEDURE ["C"] I_CDMusStop(): INTEGER;
BEGIN RETURN 0 END I_CDMusStop;
PROCEDURE ["C"] I_CDMusResume(): INTEGER;
BEGIN RETURN 0 END I_CDMusResume;
PROCEDURE ["C"] I_CDMusSetVolume(volume: INTEGER): INTEGER;
BEGIN error^ := 0; RETURN 0 END I_CDMusSetVolume;
PROCEDURE ["C"] I_CDMusFirstTrack(): INTEGER;
BEGIN RETURN 0 END I_CDMusFirstTrack;
PROCEDURE ["C"] I_CDMusLastTrack(): INTEGER;
BEGIN RETURN 0 END I_CDMusLastTrack;
PROCEDURE ["C"] I_CDMusTrackLength(track: INTEGER): INTEGER;
BEGIN RETURN 0 END I_CDMusTrackLength;
PROCEDURE ["C"] I_InitTimidityConfig;
BEGIN END I_InitTimidityConfig;

BEGIN
  device := -1; strafe := -1; vertical := 1;
  buttons := Buttons{0, 1, 2, 3, 4, 5, 6, 7, 8, 9};
  error := CdError(); error^ := 0;
  connected := Connected(); connected^ := 0;
  drone := Drone(); drone^ := 0
END Devices.
