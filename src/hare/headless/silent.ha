// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later

export @symbol("I_InitSound") fn init(prefix: int) void = { _ = prefix; };
export @symbol("I_ShutdownSound") fn shutdown() void = void;
export @symbol("I_GetSfxLumpNum") fn lump(sfx: nullable *opaque) int = {
	_ = sfx;
	return 0;
};
export @symbol("I_UpdateSound") fn update() void = void;
export @symbol("I_UpdateSoundParams") fn params(channel: int, volume: int, pan: int) void = {
	_ = channel; _ = volume; _ = pan;
};
export @symbol("I_StartSound") fn start(sfx: nullable *opaque, channel: int,
		volume: int, pan: int) int = {
	_ = sfx; _ = channel; _ = volume; _ = pan;
	return 0;
};
export @symbol("I_StopSound") fn stop(channel: int) void = { _ = channel; };
export @symbol("I_SoundIsPlaying") fn playing(channel: int) int = {
	_ = channel;
	return 0;
};
export @symbol("I_PrecacheSounds") fn preload(sounds: nullable *opaque, count: int) void = {
	_ = sounds; _ = count;
};

export @symbol("I_InitMusic") fn init_music() void = void;
export @symbol("I_ShutdownMusic") fn shutdown_music() void = void;
export @symbol("I_SetMusicVolume") fn music_volume(volume: int) void = { _ = volume; };
export @symbol("I_PauseSong") fn pause() void = void;
export @symbol("I_ResumeSong") fn resume() void = void;
export @symbol("I_RegisterSong") fn song(data: nullable *opaque, n: int) nullable *opaque = {
	_ = data; _ = n;
	return null;
};
export @symbol("I_UnRegisterSong") fn discard(handle: nullable *opaque) void = { _ = handle; };
export @symbol("I_PlaySong") fn play(handle: nullable *opaque, looping: int) void = {
	_ = handle; _ = looping;
};
export @symbol("I_StopSong") fn stop_music() void = void;
export @symbol("I_MusicIsPlaying") fn music_playing() int = 0;
