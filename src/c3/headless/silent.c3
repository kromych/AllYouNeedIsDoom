// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::silent;
// No drivers are registered in the headless build.
fn void init(int prefix) @export("I_InitSound") {}
fn void shutdown() @export("I_ShutdownSound") {}
fn int lump(void* sfx) @export("I_GetSfxLumpNum") => 0;
fn void update() @export("I_UpdateSound") {}
fn void params(int channel, int volume, int pan) @export("I_UpdateSoundParams") {}
fn int start(void* sfx, int channel, int volume, int pan) @export("I_StartSound") => 0;
fn void stop(int channel) @export("I_StopSound") {}
fn int playing(int channel) @export("I_SoundIsPlaying") => 0;
fn void preload(void* sounds, int count) @export("I_PrecacheSounds") {}

fn void init_music() @export("I_InitMusic") {}
fn void shutdown_music() @export("I_ShutdownMusic") {}
fn void music_volume(int volume) @export("I_SetMusicVolume") {}
fn void pause() @export("I_PauseSong") {}
fn void resume() @export("I_ResumeSong") {}
fn void* song(void* data, int length) @export("I_RegisterSong") => null;
fn void discard(void* handle) @export("I_UnRegisterSong") {}
fn void play(void* handle, int looping) @export("I_PlaySong") {}
fn void stop_music() @export("I_StopSong") {}
fn int music_playing() @export("I_MusicIsPlaying") => 0;
