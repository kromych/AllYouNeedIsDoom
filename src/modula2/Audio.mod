(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Audio;
FROM SYSTEM IMPORT ADDRESS, ADR;
FROM SoundIO IMPORT Settings, SoundSettings, M_BindVariable;
CONST SoundBlaster = 3;
VAR s: Settings;
    port, irq, dma, midi: INTEGER;
    empty: ARRAY [0..0] OF CHAR;

PROCEDURE ["C"] I_BindSoundVariables;
BEGIN
  M_BindVariable("snd_musicdevice", s.music);
  M_BindVariable("snd_sfxdevice", s.effects);
  M_BindVariable("snd_sbport", ADR(port));
  M_BindVariable("snd_sbirq", ADR(irq));
  M_BindVariable("snd_sbdma", ADR(dma));
  M_BindVariable("snd_mport", ADR(midi));
  M_BindVariable("snd_maxslicetime_ms", s.slice);
  M_BindVariable("snd_musiccmd", s.command);
  M_BindVariable("snd_samplerate", s.rate);
  M_BindVariable("snd_cachesize", s.cache)
END I_BindSoundVariables;


BEGIN
  SoundSettings(s);
  s.music^ := SoundBlaster; s.effects^ := SoundBlaster;
  s.rate^ := 44100; s.cache^ := 64*1024*1024; s.slice^ := 28;
  empty[0] := 0C; s.command^ := ADR(empty)
END Audio.
