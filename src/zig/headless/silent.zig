// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
// The headless build has neither a sound effects driver nor a music driver.
export fn I_InitSound(_: c_int) void {}
export fn I_ShutdownSound() void {}
export fn I_GetSfxLumpNum(_: ?*anyopaque) i32 {
    return 0;
}
export fn I_UpdateSound() void {}
export fn I_UpdateSoundParams(_: i32, _: i32, _: i32) void {}
export fn I_StartSound(_: ?*anyopaque, _: i32, _: i32, _: i32) i32 {
    return 0;
}
export fn I_StopSound(_: i32) void {}
export fn I_SoundIsPlaying(_: i32) c_int {
    return 0;
}
export fn I_PrecacheSounds(_: ?*anyopaque, _: i32) void {}

export fn I_InitMusic() void {}
export fn I_ShutdownMusic() void {}
export fn I_SetMusicVolume(_: i32) void {}
export fn I_PauseSong() void {}
export fn I_ResumeSong() void {}
export fn I_RegisterSong(_: ?*anyopaque, _: i32) ?*anyopaque {
    return null;
}
export fn I_UnRegisterSong(_: ?*anyopaque) void {}
export fn I_PlaySong(_: ?*anyopaque, _: c_int) void {}
export fn I_StopSong() void {}
export fn I_MusicIsPlaying() c_int {
    return 0;
}
