(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Mixer;
FROM SYSTEM IMPORT ADR, ADDRESS;
FROM SoundTable IMPORT Actor, Player, Effect, Effects, Song, Music, EffectTable,
  MusicTable, MixerState, BindMixer, PlayerAt, ConsolePlayer, GameMode,
  Z_Malloc, I_Error, I_AtExit, I_PrecacheSounds, I_StartSound, I_StopSound,
  I_SoundIsPlaying, I_UpdateSound, I_UpdateSoundParams, I_GetSfxLumpNum,
  I_ShutdownSound, I_ShutdownMusic, I_SetMusicVolume, I_PauseSong, I_ResumeSong,
  I_StopSong, I_RegisterSong, I_UnRegisterSong, I_PlaySong, I_MusicIsPlaying,
  W_GetNumForName, W_CacheLumpNum, W_LumpLength, W_ReleaseLumpNum, R_PointToAngle2,
  FixedMul;

CONST Unit = 65536; Close = 200*Unit; Limit = 1200*Unit; Center = 128;
TYPE
  Sound = POINTER TO Effect;
  SongRef = POINTER TO Song;
  Channel = RECORD sound: Sound; origin: Actor; handle: INTEGER END;
  Order = ARRAY [1..9] OF INTEGER;
VAR
  g: MixerState;
  channels: POINTER TO ARRAY [0..65535] OF Channel;
  master: INTEGER;
  track: SongRef;
  paused: BOOLEAN;
  sounds: Effects;
  songs: Music;
  fourth: Order;

PROCEDURE ["C"] S_SetSfxVolume(n: INTEGER);
BEGIN
  IF (n < 0) OR (n > 127) THEN I_Error("Attempt to set sfx volume at %d",n) END;
  master := n
END S_SetSfxVolume;

PROCEDURE ["C"] S_SetMusicVolume(n: INTEGER);
BEGIN
  IF (n < 0) OR (n > 127) THEN I_Error("Attempt to set music volume at %d",n) END;
  I_SetMusicVolume(n)
END S_SetMusicVolume;

PROCEDURE ["C"] S_Shutdown;
BEGIN I_ShutdownSound; I_ShutdownMusic END S_Shutdown;

PROCEDURE ["C"] S_Init(fx, music: INTEGER);
VAR i: INTEGER;
BEGIN
  I_PrecacheSounds(sounds,109);
  S_SetSfxVolume(fx); S_SetMusicVolume(music);
  channels := Z_Malloc(g.count^*VAL(INTEGER,SIZE(Channel)),1,NIL);
  FOR i := 0 TO g.count^-1 DO channels^[i].sound := NIL END;
  paused := FALSE;
  FOR i := 1 TO 108 DO
    sounds^[i].lump := -1; sounds^[i].usefulness := -1
  END;
  I_AtExit(S_Shutdown,1)
END S_Init;

PROCEDURE Clear(VAR c: Channel);
BEGIN
  IF c.sound = NIL THEN RETURN END;
  IF I_SoundIsPlaying(c.handle) # 0 THEN I_StopSound(c.handle) END;
  DEC(c.sound^.usefulness);
  c.sound := NIL
END Clear;

PROCEDURE ["C"] S_StopSound(origin: Actor);
VAR i: INTEGER;
BEGIN
  FOR i := 0 TO g.count^-1 DO
    IF (channels^[i].sound # NIL) AND (channels^[i].origin = origin) THEN
      Clear(channels^[i]); RETURN
    END
  END
END S_StopSound;

PROCEDURE Choose(origin: Actor; priority: INTEGER): INTEGER;
VAR i: INTEGER;
BEGIN
  FOR i := 0 TO g.count^-1 DO
    IF (channels^[i].sound = NIL) OR ((origin # NIL) AND (channels^[i].origin = origin)) THEN
      RETURN i
    END
  END;
  FOR i := 0 TO g.count^-1 DO
    IF channels^[i].sound^.priority >= priority THEN RETURN i END
  END;
  RETURN -1
END Choose;

PROCEDURE ["C"] DoomSpatial(ear, src: Actor; VAR vol, pan: INTEGER): INTEGER;
VAR dx, dy, distance, minimum: INTEGER; angle: CARDINAL;
BEGIN
  dx := ABS(ear^.x-src^.x); dy := ABS(ear^.y-src^.y);
  distance := dx+dy;
  IF dx < dy THEN DEC(distance,dx DIV 2) ELSE DEC(distance,dy DIV 2) END;
  IF (g.map^ # 8) AND (distance > Limit) THEN RETURN 0 END;
  angle := R_PointToAngle2(ear^.x,ear^.y,src^.x,src^.y);
  IF angle > ear^.angle THEN angle := angle-ear^.angle
  ELSE angle := angle+(MAX(CARDINAL)-ear^.angle) END;
  pan := Center - FixedMul(96*Unit,g.sine^[angle DIV 524288]) DIV Unit;
  IF distance < Close THEN vol := master
  ELSE
    IF distance > Limit THEN distance := Limit END;
    IF g.map^ = 8 THEN minimum := 15 ELSE minimum := 0 END;
    vol := minimum + (master-minimum)*((Limit-distance) DIV Unit)/1000
  END;
  RETURN ORD(vol > 0)
END DoomSpatial;

PROCEDURE Volume(s: Sound): INTEGER;
VAR v: INTEGER;
BEGIN
  IF s^.link = NIL THEN RETURN master END;
  v := master+s^.volume;
  IF v < 1 THEN RETURN -1 END;
  IF v > master THEN RETURN master END;
  RETURN v
END Volume;

PROCEDURE ["C"] S_StartSound(origin: Actor; id: INTEGER);
VAR s: Sound; vol, pan, i: INTEGER; ear: Actor; p: Player;
BEGIN
  IF (id < 1) OR (id >= 109) THEN I_Error("Bad sfx #: %d",id) END;
  s := ADR(sounds^[id]); vol := Volume(s); pan := Center;
  IF vol < 0 THEN RETURN END;
  IF origin # NIL THEN
    p := PlayerAt(ConsolePlayer()); ear := p^.body;
    IF origin # ear THEN
      IF DoomSpatial(ear,origin,vol,pan) = 0 THEN RETURN END;
      IF (origin^.x = ear^.x) AND (origin^.y = ear^.y) THEN pan := Center END
    END
  END;
  S_StopSound(origin);
  i := Choose(origin,s^.priority);
  IF i < 0 THEN RETURN END;
  Clear(channels^[i]);
  channels^[i].sound := s;
  channels^[i].origin := origin;
  IF s^.usefulness < 0 THEN s^.usefulness := 1 ELSE INC(s^.usefulness) END;
  IF s^.lump < 0 THEN s^.lump := I_GetSfxLumpNum(s) END;
  channels^[i].handle := I_StartSound(s,i,vol,pan)
END S_StartSound;

PROCEDURE Update(VAR c: Channel; ear: Actor);
VAR vol, pan: INTEGER;
BEGIN
  IF c.sound = NIL THEN RETURN END;
  vol := Volume(c.sound); pan := Center;
  IF (I_SoundIsPlaying(c.handle) = 0) OR (vol < 0) THEN Clear(c)
  ELSIF (c.origin # NIL) AND (c.origin # ear) THEN
    IF DoomSpatial(ear,c.origin,vol,pan) # 0 THEN I_UpdateSoundParams(c.handle,vol,pan)
    ELSE Clear(c) END
  END
END Update;

PROCEDURE ["C"] S_UpdateSounds(ear: Actor);
VAR i: INTEGER;
BEGIN
  I_UpdateSound;
  FOR i := 0 TO g.count^-1 DO Update(channels^[i],ear) END
END S_UpdateSounds;

PROCEDURE ["C"] S_PauseSound;
BEGIN
  IF (track # NIL) AND NOT paused THEN I_PauseSong; paused := TRUE END
END S_PauseSound;

PROCEDURE ["C"] S_ResumeSound;
BEGIN
  IF (track # NIL) AND paused THEN I_ResumeSong; paused := FALSE END
END S_ResumeSound;

PROCEDURE ["C"] S_MusicPlaying(): INTEGER;
BEGIN RETURN I_MusicIsPlaying() END S_MusicPlaying;

PROCEDURE ["C"] S_StopMusic;
BEGIN
  IF track = NIL THEN RETURN END;
  IF paused THEN I_ResumeSong END;
  I_StopSong;
  I_UnRegisterSong(track^.handle);
  W_ReleaseLumpNum(track^.lump);
  track^.data := NIL;
  track := NIL
END S_StopMusic;

PROCEDURE ["C"] S_ChangeMusic(id, looping: INTEGER);
VAR song: SongRef; name: POINTER TO ARRAY [0..6] OF CHAR;
    key: ARRAY [0..8] OF CHAR; i: INTEGER;
BEGIN
  IF (id = 29) AND ((g.device^ = 2) OR (g.device^ = 3)) THEN id := 32 END;
  IF (id <= 0) OR (id >= 68) THEN I_Error("Bad music number %d",id) END;
  song := ADR(songs^[id]);
  IF track = song THEN RETURN END;
  S_StopMusic;
  IF song^.lump = 0 THEN
    key[0] := "d"; key[1] := "_"; i := 0; name := song^.name;
    WHILE (i < 6) AND (name^[i] # 0C) DO key[i+2] := name^[i]; INC(i) END;
    key[i+2] := 0C;
    song^.lump := W_GetNumForName(ADR(key))
  END;
  song^.data := W_CacheLumpNum(song^.lump,1);
  song^.handle := I_RegisterSong(song^.data,W_LumpLength(song^.lump));
  I_PlaySong(song^.handle,looping);
  track := song
END S_ChangeMusic;

PROCEDURE ["C"] S_StartMusic(id: INTEGER);
BEGIN S_ChangeMusic(id,0) END S_StartMusic;

PROCEDURE ["C"] S_Start;
VAR i, id: INTEGER;
BEGIN
  FOR i := 0 TO g.count^-1 DO Clear(channels^[i]) END;
  paused := FALSE;
  IF GameMode() = 2 THEN id := 32+g.map^
  ELSIF g.episode^ < 4 THEN id := (g.episode^-1)*9+g.map^
  ELSE id := fourth[g.map^] END;
  S_ChangeMusic(id,1)
END S_Start;

BEGIN
  BindMixer(g);
  songs := MusicTable();
  sounds := EffectTable();
  fourth := Order{22,20,21,5,16,13,15,14,9}
END Mixer.
