// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
def SOUND_BLASTER: int = 3;
export let snd_samplerate: int = 44100;
export let snd_cachesize: int = 64 * 1024 * 1024;
export let snd_maxslicetime_ms: int = 28;
export let snd_musicdevice: int = SOUND_BLASTER;
export let snd_sfxdevice: int = SOUND_BLASTER;
let empty: [1]u8 = [0];
export let snd_musiccmd: *[*]u8 = &empty;
let port: int = 0;
let irq: int = 0;
let dma: int = 0;
let midi: int = 0;

@symbol("M_BindVariable") fn bind(name: *[*]u8, address: *opaque) void;
fn setting(name: str, address: *opaque) void = bind(*(&name: **[*]u8), address);
export @symbol("I_BindSoundVariables") fn configure() void = {
	setting("snd_musicdevice\0", &snd_musicdevice);
	setting("snd_sfxdevice\0", &snd_sfxdevice);
	setting("snd_sbport\0", &port);
	setting("snd_sbirq\0", &irq);
	setting("snd_sbdma\0", &dma);
	setting("snd_mport\0", &midi);
	setting("snd_maxslicetime_ms\0", &snd_maxslicetime_ms);
	setting("snd_musiccmd\0", &snd_musiccmd);
	setting("snd_samplerate\0", &snd_samplerate);
	setting("snd_cachesize\0", &snd_cachesize);
};
