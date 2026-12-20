// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
const sound_blaster = 3;
export var snd_samplerate: i32 = 44100;
export var snd_cachesize: i32 = 64 * 1024 * 1024;
export var snd_maxslicetime_ms: i32 = 28;
export var snd_musicdevice: c_int = sound_blaster;
export var snd_sfxdevice: c_int = sound_blaster;
export var snd_musiccmd: [*:0]const u8 = "";
var port: i32 = 0;
var irq: i32 = 0;
var dma: i32 = 0;
var midi: i32 = 0;

extern fn M_BindVariable(name: [*:0]const u8, location: *anyopaque) void;

export fn I_BindSoundVariables() void {
    M_BindVariable("snd_musicdevice", &snd_musicdevice);
    M_BindVariable("snd_sfxdevice", &snd_sfxdevice);
    M_BindVariable("snd_sbport", &port);
    M_BindVariable("snd_sbirq", &irq);
    M_BindVariable("snd_sbdma", &dma);
    M_BindVariable("snd_mport", &midi);
    M_BindVariable("snd_maxslicetime_ms", &snd_maxslicetime_ms);
    M_BindVariable("snd_musiccmd", @ptrCast(&snd_musiccmd));
    M_BindVariable("snd_samplerate", &snd_samplerate);
    M_BindVariable("snd_cachesize", &snd_cachesize);
}
