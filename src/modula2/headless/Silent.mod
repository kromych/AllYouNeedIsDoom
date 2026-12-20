(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Silent;
FROM SYSTEM IMPORT ADDRESS;
(* The headless engine has no sound effects or music drivers. *)
PROCEDURE ["C"] I_InitSound(prefix: INTEGER);
BEGIN END I_InitSound;
PROCEDURE ["C"] I_ShutdownSound;
BEGIN END I_ShutdownSound;
PROCEDURE ["C"] I_GetSfxLumpNum(sfx: ADDRESS): INTEGER;
BEGIN RETURN 0 END I_GetSfxLumpNum;
PROCEDURE ["C"] I_UpdateSound;
BEGIN END I_UpdateSound;
PROCEDURE ["C"] I_UpdateSoundParams(channel, volume, pan: INTEGER);
BEGIN END I_UpdateSoundParams;
PROCEDURE ["C"] I_StartSound(sfx: ADDRESS; channel, volume, pan: INTEGER): INTEGER;
BEGIN RETURN 0 END I_StartSound;
PROCEDURE ["C"] I_StopSound(channel: INTEGER);
BEGIN END I_StopSound;
PROCEDURE ["C"] I_SoundIsPlaying(channel: INTEGER): INTEGER;
BEGIN RETURN 0 END I_SoundIsPlaying;
PROCEDURE ["C"] I_PrecacheSounds(sounds: ADDRESS; count: INTEGER);
BEGIN END I_PrecacheSounds;
PROCEDURE ["C"] I_InitMusic;
BEGIN END I_InitMusic;
PROCEDURE ["C"] I_ShutdownMusic;
BEGIN END I_ShutdownMusic;
PROCEDURE ["C"] I_SetMusicVolume(volume: INTEGER);
BEGIN END I_SetMusicVolume;
PROCEDURE ["C"] I_PauseSong;
BEGIN END I_PauseSong;
PROCEDURE ["C"] I_ResumeSong;
BEGIN END I_ResumeSong;
PROCEDURE ["C"] I_RegisterSong(data: ADDRESS; length: INTEGER): ADDRESS;
BEGIN RETURN NIL END I_RegisterSong;
PROCEDURE ["C"] I_UnRegisterSong(handle: ADDRESS);
BEGIN END I_UnRegisterSong;
PROCEDURE ["C"] I_PlaySong(handle: ADDRESS; looping: INTEGER);
BEGIN END I_PlaySong;
PROCEDURE ["C"] I_StopSong;
BEGIN END I_StopSong;
PROCEDURE ["C"] I_MusicIsPlaying(): INTEGER;
BEGIN RETURN 0 END I_MusicIsPlaying;
END Silent.
