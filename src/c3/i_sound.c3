// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::audio;

const int SOUND_BLASTER = 3;
int snd_samplerate @export("snd_samplerate") = 44100;
int snd_cachesize @export("snd_cachesize") = 64 * 1024 * 1024;
int snd_maxslicetime_ms @export("snd_maxslicetime_ms") = 28;
int snd_musicdevice @export("snd_musicdevice") = SOUND_BLASTER;
int snd_sfxdevice @export("snd_sfxdevice") = SOUND_BLASTER;
char empty;
char* snd_musiccmd @export("snd_musiccmd") = &empty;
int port, irq, dma, midi;

extern fn void bind(char* name, void* value) @cname("M_BindVariable");

fn void configure() @export("I_BindSoundVariables")
{
    bind("snd_musicdevice", &snd_musicdevice);
    bind("snd_sfxdevice", &snd_sfxdevice);
    bind("snd_sbport", &port);
    bind("snd_sbirq", &irq);
    bind("snd_sbdma", &dma);
    bind("snd_mport", &midi);
    bind("snd_maxslicetime_ms", &snd_maxslicetime_ms);
    bind("snd_musiccmd", &snd_musiccmd);
    bind("snd_samplerate", &snd_samplerate);
    bind("snd_cachesize", &snd_cachesize);
}
