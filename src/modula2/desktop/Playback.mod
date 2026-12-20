(* SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Playback;
FROM SYSTEM IMPORT ADDRESS, ADR, CAST;
FROM Raylib IMPORT Stream, DoomMusicFrame, DesktopSmoke, M_CheckParm, W_CheckNumForName,
  W_LumpLength, W_ReadLump, malloc, free, InitAudioDevice, IsAudioDeviceReady,
  CloseAudioDevice, SetAudioStreamBufferSizeDefault, rlLoadStream, rlStreamReady,
  rlStreamProcessed, rlStartStream, rlSubmitStream, rlReleaseStream, SaveFileData;
CONST Rate = 22050; ChannelCount = 32;
TYPE
  Effect = POINTER TO RECORD
    tag: ADDRESS; name: ARRAY [0..8] OF CHAR; priority: INTEGER; link: Effect;
    pitch, volume, usefulness, lump: INTEGER
  END;
  Bytes = POINTER TO ARRAY [0..2147483646] OF CARDINAL8;
  Header = POINTER TO RECORD kind, rate: CARDINAL16; count: CARDINAL END;
  Voice = RECORD
    data: Bytes;
    pos, limit, rate, phase, left, right: INTEGER
  END;
VAR
  output: Stream;
  voices: ARRAY [0..ChannelCount-1] OF Voice;
  samples: ARRAY [0..2047] OF INTEGER16;
  enabled, saved, effects: BOOLEAN;

PROCEDURE ["C"] I_InitSound(prefix: INTEGER);
BEGIN
  IF M_CheckParm("-nosound") # 0 THEN RETURN END;
  effects := M_CheckParm("-nosfx") = 0;
  IF DesktopSmoke() # 0 THEN enabled := TRUE; RETURN END;
  InitAudioDevice;
  IF NOT IsAudioDeviceReady() THEN RETURN END;
  SetAudioStreamBufferSizeDefault(1024);
  rlLoadStream(output, Rate, 16, 2);
  IF rlStreamReady(output) = 0 THEN CloseAudioDevice; RETURN END;
  rlStartStream(output); enabled := TRUE
END I_InitSound;

PROCEDURE ["C"] I_GetSfxLumpNum(sfx: ADDRESS): INTEGER;
VAR key: ARRAY [0..8] OF CHAR; s: Effect; i: INTEGER;
BEGIN
  s := sfx; IF s^.link # NIL THEN s := s^.link END;
  key[0] := 'D'; key[1] := 'S'; key[8] := 0C;
  FOR i := 0 TO 5 DO key[i+2] := s^.name[i] END;
  RETURN W_CheckNumForName(key)
END I_GetSfxLumpNum;

PROCEDURE ["C"] I_StopSound(channel: INTEGER);
BEGIN
  IF (channel < 0) OR (channel >= ChannelCount) THEN RETURN END;
  free(voices[channel].data); voices[channel].data := NIL
END I_StopSound;

PROCEDURE ["C"] I_SoundIsPlaying(channel: INTEGER): INTEGER;
BEGIN
  IF (channel < 0) OR (channel >= ChannelCount) THEN RETURN 0 END;
  RETURN ORD(voices[channel].data # NIL)
END I_SoundIsPlaying;

PROCEDURE ["C"] I_UpdateSoundParams(channel, volume, pan: INTEGER);
BEGIN
  IF (channel < 0) OR (channel >= ChannelCount) THEN RETURN END;
  voices[channel].left := volume*(255-pan) DIV 128;
  voices[channel].right := volume*pan DIV 128
END I_UpdateSoundParams;

PROCEDURE ["C"] I_StartSound(sfx: ADDRESS; channel, volume, pan: INTEGER): INTEGER;
VAR s: Effect; n: INTEGER; h: Header; v: POINTER TO Voice;
BEGIN
  s := sfx;
  IF NOT enabled OR NOT effects OR (channel < 0) OR (channel >= ChannelCount) OR (s^.lump < 0) THEN RETURN -1 END;
  I_StopSound(channel);
  n := W_LumpLength(s^.lump);
  IF n <= 40 THEN RETURN -1 END;
  h := malloc(VAL(LONGCARD,n));
  IF h = NIL THEN RETURN -1 END;
  W_ReadLump(s^.lump,h);
  IF (h^.kind # 3) OR (h^.rate = 0) OR (h^.count <= 32) OR (h^.count > VAL(CARDINAL,n-8)) THEN
    free(h); RETURN -1
  END;
  (* Skip the DMX header and 16 guard samples at each end. *)
  v := ADR(voices[channel]);
  v^.data := CAST(Bytes,h); v^.pos := 24; v^.limit := VAL(INTEGER,h^.count)-8;
  v^.rate := VAL(INTEGER,h^.rate); v^.phase := 0;
  I_UpdateSoundParams(channel,volume,pan);
  RETURN channel
END I_StartSound;

PROCEDURE Clip(n: INTEGER): INTEGER16;
BEGIN
  IF n > 32767 THEN n := 32767 ELSIF n < -32768 THEN n := -32768 END;
  RETURN VAL(INTEGER16,n)
END Clip;

PROCEDURE Mix(): BOOLEAN;
VAR i, j, left, right, ml, mr, value: INTEGER; v: POINTER TO Voice; audible: BOOLEAN;
BEGIN
  audible := FALSE;
  FOR i := 0 TO 1023 DO
    left := 0; right := 0;
    FOR j := 0 TO ChannelCount-1 DO
      v := ADR(voices[j]);
      IF v^.data # NIL THEN
        value := VAL(INTEGER,v^.data^[v^.pos])-128;
        INC(left,value*v^.left); INC(right,value*v^.right);
        INC(v^.phase,v^.rate);
        INC(v^.pos,v^.phase DIV Rate);
        v^.phase := v^.phase MOD Rate;
        IF v^.pos >= v^.limit THEN I_StopSound(j) END
      END
    END;
    DoomMusicFrame(ml,mr);
    IF (left # 0) OR (right # 0) OR (NOT effects AND ((ml # 0) OR (mr # 0))) THEN
      audible := TRUE
    END;
    INC(left,ml); INC(right,mr);
    samples[2*i] := Clip(left); samples[2*i+1] := Clip(right)
  END;
  RETURN audible
END Mix;

PROCEDURE ["C"] I_UpdateSound;
VAR i: INTEGER; audible: BOOLEAN;
BEGIN
  IF NOT enabled THEN RETURN END;
  IF DesktopSmoke() # 0 THEN
    audible := Mix();
    IF audible AND NOT saved THEN saved := SaveFileData("sound.pcm",ADR(samples),4096) END
  ELSE
    FOR i := 1 TO 2 DO
      IF rlStreamProcessed(output) = 0 THEN RETURN END;
      audible := Mix(); rlSubmitStream(output,ADR(samples),1024)
    END
  END
END I_UpdateSound;

PROCEDURE ["C"] I_ShutdownSound;
VAR i: INTEGER;
BEGIN
  IF NOT enabled THEN RETURN END;
  enabled := FALSE;
  FOR i := 0 TO ChannelCount-1 DO I_StopSound(i) END;
  IF DesktopSmoke() = 0 THEN rlReleaseStream(output); CloseAudioDevice END
END I_ShutdownSound;
PROCEDURE ["C"] I_PrecacheSounds(sounds: ADDRESS; count: INTEGER);
BEGIN END I_PrecacheSounds;
END Playback.
