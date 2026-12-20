(* SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Music;
FROM SYSTEM IMPORT ADDRESS, ADR;
FROM Raylib IMPORT M_CheckParm, W_CheckNumForName, W_LumpLength, W_CacheLumpNum, W_ReleaseLumpNum;

CONST MaxEvents = 32768; Polyphony = 48; Rate = 22050;
TYPE
  Bytes = POINTER TO ARRAY [0..16777215] OF CARDINAL8;
  Reader = RECORD data: Bytes; pos, limit: INTEGER END;
  Event = RECORD time, status, a, b: INTEGER END;
  Part = RECORD first, limit: INTEGER END;
  Operator = RECORD
    phase, step, multiple, flags, wave, gain: INTEGER;
    env, attack, decay, sustain, tail: INTEGER
  END;
  Voice = RECORD
    state, channel, key, velocity, pitch, age: INTEGER;
    modulator, carrier: Operator;
    feedback, prior: INTEGER;
    additive: BOOLEAN
  END;
  Channel = RECORD
    program, level, pan, expression, bend, span, rpn: INTEGER;
    pedal: BOOLEAN;
    vibrato: INTEGER
  END;
  Factors = ARRAY [0..15] OF INTEGER;
  Levels = ARRAY [0..7] OF INTEGER;
  Notes = ARRAY [0..11] OF INTEGER;
CONST
  Mult = Factors {1,2,4,6,8,10,12,14,16,18,20,20,24,24,30,30};
  Gains = Levels {4096,3756,3444,3158,2896,2656,2435,2233};
  Octave = Notes {199063,210900,223441,236728,250804,265718,
                  281518,298258,315993,334783,354691,375782};
VAR
  bank: Bytes; bankId, gain: INTEGER;
  events: ARRAY [0..MaxEvents-1] OF Event;
  order: ARRAY [0..MaxEvents-1] OF INTEGER;
  count, duration, cursor, frame, biasL, biasR: INTEGER;
  playing, paused, loopingSong: BOOLEAN;
  channels: ARRAY [0..15] OF Channel;
  voices: ARRAY [0..Polyphony-1] OF Voice;
  sine: ARRAY [0..1023] OF INTEGER;
  powers: ARRAY [0..15] OF INTEGER;

PROCEDURE Take(VAR r: Reader; n: INTEGER): INTEGER;
VAR x, i: INTEGER;
BEGIN
  IF n > r.limit-r.pos THEN RETURN -1 END;
  x := 0;
  FOR i := 1 TO n DO
    IF x >= 8388608 THEN RETURN -1 END;
    x := x*256 + VAL(INTEGER,r.data^[r.pos]); INC(r.pos)
  END;
  RETURN x
END Take;

PROCEDURE Variable(VAR r: Reader): INTEGER;
VAR x, b, i: INTEGER;
BEGIN
  x := 0;
  FOR i := 1 TO 4 DO
    b := Take(r,1); IF b < 0 THEN RETURN -1 END;
    x := x*128 + b MOD 128;
    IF b < 128 THEN RETURN x END
  END;
  RETURN -1
END Variable;

PROCEDURE ParseTrack(VAR r: Reader): BOOLEAN;
VAR tick, running, delta, st, a, b, tag, n: INTEGER;
BEGIN
  tick := 0; running := 0;
  WHILE r.pos < r.limit DO
    delta := Variable(r);
    IF (delta < 0) OR (delta > 16000000-tick) OR (count = MaxEvents) THEN RETURN FALSE END;
    INC(tick,delta);
    st := Take(r,1); IF st < 0 THEN RETURN FALSE END;
    a := 0; b := 0;
    IF st >= 240 THEN
      IF (st # 255) AND (st # 240) AND (st # 247) THEN RETURN FALSE END;
      tag := 0; IF st = 255 THEN tag := Take(r,1) END;
      n := Variable(r);
      IF (tag < 0) OR (n < 0) OR (n > r.limit-r.pos) THEN RETURN FALSE END;
      IF tag = 81 THEN
        IF n # 3 THEN RETURN FALSE END;
        a := Take(r,3); IF a <= 0 THEN RETURN FALSE END
      ELSE INC(r.pos,n)
      END;
      st := 0; running := 0;
      IF tag = 47 THEN
        IF n # 0 THEN RETURN FALSE END;
        r.pos := r.limit
      END
    ELSE
      IF st < 128 THEN
        IF running = 0 THEN RETURN FALSE END;
        a := st; st := running
      ELSE running := st; a := Take(r,1)
      END;
      IF (st < 192) OR (st >= 224) THEN b := Take(r,1) END;
      IF (a < 0) OR (a > 127) OR (b < 0) OR (b > 127) THEN RETURN FALSE END
    END;
    events[count].time := tick; events[count].status := st;
    events[count].a := a; events[count].b := b; INC(count)
  END;
  RETURN TRUE
END ParseTrack;

(* Unlike MIDI, MUS header words are little-endian. Each group shares a
   timestamp and its last descriptor introduces a delay in 1/140 seconds. *)
PROCEDURE MusWord(data: Bytes; pos: INTEGER): INTEGER;
BEGIN
  RETURN VAL(INTEGER,data^[pos]) + 256*VAL(INTEGER,data^[pos+1])
END MusWord;

PROCEDURE DecodeMus(data: Bytes; n: INTEGER): BOOLEAN;
TYPE Controllers = ARRAY [0..14] OF INTEGER;
CONST Control = Controllers {0,32,1,7,10,11,91,93,64,67,120,123,126,127,121};
VAR r: Reader; velocities: ARRAY [0..15] OF INTEGER;
    size, start, i, desc, kind, ch, status, a, b, value, delta: INTEGER;
    ticks, stamp: LONGINT;
BEGIN
  IF n < 16 THEN RETURN FALSE END;
  size := MusWord(data,4); start := MusWord(data,6);
  IF (start < 16+2*MusWord(data,12)) OR (start > n) OR (size > n-start) THEN RETURN FALSE END;
  IF (MusWord(data,8) > 15) OR (MusWord(data,10) > 15) THEN RETURN FALSE END;
  r.data := data; r.pos := start; r.limit := start+size;
  FOR i := 0 TO 15 DO velocities[i] := 127 END;
  count := 0; duration := 0; ticks := 0;
  WHILE r.pos < r.limit DO
    desc := Take(r,1); kind := desc DIV 16 MOD 8;
    IF kind = 6 THEN RETURN (count > 0) AND (duration > 0) END;
    IF count = MaxEvents THEN RETURN FALSE END;
    ch := desc MOD 16;
    IF ch = 15 THEN ch := 9 ELSIF ch >= 9 THEN INC(ch) END;
    a := Take(r,1); b := 0;
    IF a < 0 THEN RETURN FALSE END;
    CASE kind OF
      0: IF a > 127 THEN RETURN FALSE END;
         status := 128
    | 1: IF a >= 128 THEN
           value := Take(r,1);
           IF (value < 0) OR (value > 127) THEN RETURN FALSE END;
           velocities[ch] := value; DEC(a,128)
         END;
         b := velocities[ch]; status := 144
    | 2: b := a DIV 2; a := (a MOD 2)*64; status := 224
    | 3: IF (a < 10) OR (a > 14) THEN RETURN FALSE END;
         a := Control[a]; status := 176
    | 4: value := Take(r,1);
         IF (a > 9) OR (value < 0) THEN RETURN FALSE END;
         IF a = 0 THEN
           IF value > 127 THEN RETURN FALSE END;
           a := value; status := 192
         ELSE
           a := Control[a]; status := 176;
           IF value > 127 THEN b := 127 ELSE b := value END
         END
    ELSE RETURN FALSE
    END;
    events[count].time := duration; events[count].status := status+ch;
    events[count].a := a; events[count].b := b;
    order[count] := count; INC(count);
    IF desc >= 128 THEN
      delta := Variable(r); IF delta < 0 THEN RETURN FALSE END;
      ticks := ticks + VAL(LONGINT,delta);
      stamp := ticks*Rate DIV 140;
      IF stamp > 2000000000 THEN RETURN FALSE END;
      duration := VAL(INTEGER,stamp)
    END
  END;
  RETURN FALSE
END DecodeMus;

(* Merge the tempo track and performers. Keep fractional sample times across
   tempo changes by accumulating the exact product of ticks and microseconds. *)
PROCEDURE Decode(data: ADDRESS; n: INTEGER): BOOLEAN;
VAR r: Reader; parts: ARRAY [0..63] OF Part;
    header, format, tracks, division, span, i, j, k, first, tick, last: INTEGER;
    elapsed, tempo, stamp: LONGINT;
BEGIN
  r.data := data; r.pos := 0; r.limit := n;
  CASE Take(r,4) OF
    4D55531AH: RETURN DecodeMus(r.data,n)
  | 4D546864H:
  ELSE RETURN FALSE
  END;
  header := Take(r,4);
  IF (header < 6) OR (header > n-8) THEN RETURN FALSE END;
  format := Take(r,2); tracks := Take(r,2); division := Take(r,2);
  IF (format > 1) OR (tracks < 1) OR (tracks > 64) OR (division < 1) OR (division > 32767) THEN
    RETURN FALSE
  END;
  r.pos := 8+header; count := 0;
  FOR i := 0 TO tracks-1 DO
    IF Take(r,4) # 4D54726BH THEN RETURN FALSE END;
    span := Take(r,4);
    IF (span < 0) OR (span > n-r.pos) THEN RETURN FALSE END;
    r.limit := r.pos+span; parts[i].first := count;
    IF NOT ParseTrack(r) THEN RETURN FALSE END;
    parts[i].limit := count; r.limit := n
  END;
  elapsed := 0; tempo := 500000; last := 0;
  FOR i := 0 TO count-1 DO
    first := -1; tick := 16000001;
    FOR j := 0 TO tracks-1 DO
      k := parts[j].first;
      IF (k < parts[j].limit) AND (events[k].time < tick) THEN
        first := j; tick := events[k].time
      END
    END;
    IF first < 0 THEN RETURN FALSE END;
    k := parts[first].first; INC(parts[first].first); order[i] := k;
    elapsed := elapsed + VAL(LONGINT,tick-last)*tempo;
    last := tick;
    stamp := elapsed*Rate DIV (VAL(LONGINT,division)*1000000);
    IF stamp > 2000000000 THEN RETURN FALSE END;
    duration := VAL(INTEGER,stamp); events[k].time := duration;
    IF (events[k].status = 0) AND (events[k].a # 0) THEN tempo := VAL(LONGINT,events[k].a) END
  END;
  RETURN (count > 0) AND (duration > 0)
END Decode;

PROCEDURE Frequency(key: INTEGER): INTEGER;
BEGIN RETURN Octave[key MOD 12]*2 DIV powers[10-key DIV 12]
END Frequency;

PROCEDURE Tune(VAR v: Voice);
VAR p, a, step: INTEGER;
BEGIN
  p := v.pitch + channels[v.channel].bend*channels[v.channel].span / 64;
  IF p < 0 THEN p := 0 ELSIF p > 16256 THEN p := 16256 END;
  a := Frequency(p DIV 128);
  step := a + (Frequency(p DIV 128 + 1)-a)*(p MOD 128) DIV 128;
  v.modulator.step := step*v.modulator.multiple DIV 2;
  v.carrier.step := step*v.carrier.multiple DIV 2
END Tune;

PROCEDURE Byte(p: INTEGER): INTEGER;
BEGIN RETURN VAL(INTEGER,bank^[p]) END Byte;

PROCEDURE Configure(VAR op: Operator; p: INTEGER);
VAR ad, sr, level: INTEGER;
BEGIN
  ad := Byte(p+1); sr := Byte(p+2); level := Byte(p+5) MOD 64;
  op.flags := Byte(p); op.multiple := Mult[op.flags MOD 16];
  op.wave := Byte(p+3) MOD 4;
  op.gain := Gains[level MOD 8] DIV powers[level DIV 8];
  op.env := 0; op.phase := 0;
  op.attack := powers[ad DIV 16];
  IF ad MOD 16 = 0 THEN op.decay := 0 ELSE op.decay := powers[ad MOD 16] END;
  IF sr DIV 16 = 15 THEN op.sustain := 0
  ELSE op.sustain := Gains[(sr DIV 16 MOD 2)*4]*8 DIV powers[sr DIV 32]
  END;
  IF sr MOD 16 < 4 THEN op.tail := 16 ELSE op.tail := powers[sr MOD 16] END
END Configure;

(* Oscillator phase has 20 fractional bits. The signed sample calculations
   use truncation toward zero to keep every backend bit-identical. *)
PROCEDURE Oscillator(VAR op: Operator; shift: INTEGER; off: BOOLEAN; lfo, depth: INTEGER): INTEGER;
VAR speed, step, x, y: INTEGER;
BEGIN
  IF NOT off AND (op.attack # 0) THEN
    INC(op.env,op.attack);
    IF op.env >= 32768 THEN op.env := 32768; op.attack := 0 END
  ELSE
    speed := op.decay;
    IF off OR ((op.env <= op.sustain) AND (op.flags DIV 32 MOD 2 = 0)) THEN speed := op.tail
    ELSIF op.env <= op.sustain THEN speed := 0
    END;
    DEC(op.env,(op.env*speed + 262143) DIV 262144)
  END;
  step := op.step;
  IF (op.flags DIV 64 MOD 2 # 0) OR (depth # 0) THEN INC(step,step DIV 2048*lfo) END;
  op.phase := (op.phase+step) MOD 1048576;
  x := (op.phase DIV 1024 + shift + 2048) MOD 1024;
  y := sine[x];
  IF (op.wave = 1) AND (y < 0) THEN y := 0 END;
  IF (op.wave >= 2) AND (y < 0) THEN y := -y END;
  IF (op.wave = 3) AND (x DIV 256 MOD 2 # 0) THEN y := 0 END;
  IF op.flags >= 128 THEN y := y*(240+lfo) / 256 END;
  RETURN y*(op.env*op.gain DIV 32768) / 4096
END Oscillator;

PROCEDURE Note(ch, key, velocity: INTEGER);
VAR patch, base, flags, layers, layer, i, p, shift, pitch: INTEGER; v: POINTER TO Voice;
BEGIN
  patch := channels[ch].program;
  IF ch = 9 THEN
    IF (key < 35) OR (key > 81) THEN RETURN END;
    patch := 128+key-35
  END;
  base := 8+36*patch; flags := Byte(base);
  IF flags DIV 4 MOD 2 # 0 THEN layers := 2 ELSE layers := 1 END;
  FOR layer := 0 TO layers-1 DO
    v := ADR(voices[0]);
    i := 0;
    LOOP
      IF voices[i].state = 0 THEN v := ADR(voices[i]); EXIT END;
      IF (voices[i].state > v^.state) OR
         ((voices[i].state = v^.state) AND (voices[i].age < v^.age)) THEN v := ADR(voices[i]) END;
      INC(i);
      IF i = Polyphony THEN EXIT END
    END;
    p := base+4+layer*16;
    shift := Byte(p+14)+256*Byte(p+15);
    IF shift >= 32768 THEN DEC(shift,65536) END;
    IF ODD(flags) THEN pitch := Byte(base+3) ELSE pitch := key+shift END;
    v^.state := 1; v^.age := frame; v^.channel := ch; v^.key := key;
    v^.velocity := velocity; v^.pitch := (pitch+12)*128;
    IF layer # 0 THEN INC(v^.pitch,(Byte(base+2)-128) / 2) END;
    v^.prior := 0; v^.additive := ODD(Byte(p+6));
    v^.feedback := powers[Byte(p+6) DIV 2 MOD 8];
    Configure(v^.modulator,p); Configure(v^.carrier,p+7);
    Tune(v^)
  END
END Note;

PROCEDURE ResetChannel(VAR c: Channel);
BEGIN
  c.program := 0; c.level := 100; c.pan := 64; c.expression := 127;
  c.bend := 0; c.span := 2; c.rpn := 16383; c.pedal := FALSE; c.vibrato := 0
END ResetChannel;

PROCEDURE Dispatch(VAR e: Event);
VAR cmd, ch, a, b, i, patch: INTEGER; c: POINTER TO Channel; v: POINTER TO Voice;
BEGIN
  cmd := e.status DIV 16; ch := e.status MOD 16;
  a := e.a; b := e.b; c := ADR(channels[ch]);
  IF (cmd = 9) AND (b # 0) THEN Note(ch,a,b); RETURN END;
  IF cmd = 12 THEN c^.program := a END;
  IF cmd = 14 THEN c^.bend := a + b*128 - 8192 END;
  IF cmd = 11 THEN
    CASE a OF
       1: c^.vibrato := b
    |  7: c^.level := b
    | 10: c^.pan := b
    | 11: c^.expression := b
    | 64: c^.pedal := b >= 64
    | 100: c^.rpn := c^.rpn DIV 128 * 128 + b
    | 101: c^.rpn := b*128 + c^.rpn MOD 128
    | 6: IF c^.rpn = 0 THEN c^.span := b END
    | 121: patch := c^.program; ResetChannel(c^); c^.program := patch
    ELSE
    END
  END;
  FOR i := 0 TO Polyphony-1 DO
    v := ADR(voices[i]);
    IF (v^.state # 0) AND (v^.channel = ch) THEN
      IF (((cmd = 8) OR (cmd = 9)) AND (a = v^.key)) OR ((cmd = 11) AND (a = 123)) THEN
        IF c^.pedal THEN v^.state := 2 ELSE v^.state := 3 END
      END;
      IF (v^.state = 2) AND NOT c^.pedal THEN v^.state := 3 END;
      IF (cmd = 11) AND (a = 120) THEN v^.state := 0 END;
      IF (cmd = 14) OR ((cmd = 11) AND ((a = 6) OR (a = 121))) THEN Tune(v^) END
    END
  END
END Dispatch;

PROCEDURE Rewind;
VAR i: INTEGER;
BEGIN
  cursor := 0; frame := 0;
  biasL := 0; biasR := 0;
  FOR i := 0 TO 15 DO ResetChannel(channels[i]) END;
  FOR i := 0 TO Polyphony-1 DO voices[i].state := 0 END
END Rewind;

PROCEDURE ["C"] DoomMusicFrame(VAR left, right: INTEGER);
VAR i, lfo, m, phase, y: INTEGER; v: POINTER TO Voice; c: POINTER TO Channel;
BEGIN
  left := 0; right := 0;
  IF NOT playing OR paused THEN RETURN END;
  WHILE (cursor < count) AND (events[order[cursor]].time <= frame) DO
    Dispatch(events[order[cursor]]); INC(cursor)
  END;
  lfo := frame DIV 128 MOD 64;
  IF lfo > 32 THEN lfo := 64-lfo END;
  DEC(lfo,16);
  FOR i := 0 TO Polyphony-1 DO
    v := ADR(voices[i]);
    IF v^.state # 0 THEN
      c := ADR(channels[v^.channel]);
      m := Oscillator(v^.modulator,v^.prior*v^.feedback / 1024,v^.state = 3,lfo,c^.vibrato);
      v^.prior := m;
      IF v^.additive THEN phase := 0 ELSE phase := m / 4 END;
      y := Oscillator(v^.carrier,phase,v^.state = 3,lfo,c^.vibrato);
      IF v^.additive THEN INC(y,m) END;
      IF (v^.carrier.env = 0) AND (NOT v^.additive OR (v^.modulator.env = 0)) THEN v^.state := 0 END;
      y := (y*v^.velocity*c^.level / 16384)*c^.expression / 128;
      INC(left,y*(127-c^.pan) / 64); INC(right,y*c^.pan / 64)
    END
  END;
  (* Remove the DC component of rectified waves before applying volume. *)
  DEC(left,biasL / 256); DEC(right,biasR / 256);
  INC(biasL,left); INC(biasR,right);
  left := left*gain / 128; right := right*gain / 128;
  INC(frame);
  IF frame >= duration THEN
    IF loopingSong THEN Rewind ELSE playing := FALSE END
  END
END DoomMusicFrame;

PROCEDURE ["C"] I_InitMusic;
VAR id, i, x, y, amp: INTEGER; r: Reader;
BEGIN
  IF bank # NIL THEN RETURN END;
  gain := 64; bankId := -1;
  IF (M_CheckParm("-nosound") # 0) OR (M_CheckParm("-nomusic") # 0) THEN RETURN END;
  id := W_CheckNumForName("GENMIDI");
  IF (id < 0) OR (W_LumpLength(id) < 6308) THEN RETURN END;
  bank := W_CacheLumpNum(id,1);
  r.data := bank; r.pos := 0; r.limit := 8;
  IF (Take(r,4) # 234F504CH) OR (Take(r,4) # 5F494923H) THEN
    W_ReleaseLumpNum(id); bank := NIL; RETURN
  END;
  bankId := id;
  powers[0] := 1;
  FOR i := 1 TO 15 DO powers[i] := powers[i-1]*2 END;
  FOR i := 0 TO 1023 DO
    x := i MOD 512; y := x*(512-x) DIV 4;
    amp := (y - y*(16384-y) DIV 72818) DIV 4;
    IF i < 512 THEN sine[i] := amp ELSE sine[i] := -amp END
  END
END I_InitMusic;

PROCEDURE ["C"] I_ShutdownMusic;
BEGIN
  playing := FALSE;
  IF bank # NIL THEN W_ReleaseLumpNum(bankId); bank := NIL END;
  bankId := -1
END I_ShutdownMusic;
PROCEDURE ["C"] I_SetMusicVolume(volume: INTEGER);
BEGIN IF (volume >= 0) AND (volume <= 127) THEN gain := volume END END I_SetMusicVolume;
PROCEDURE ["C"] I_PauseSong;
BEGIN paused := TRUE END I_PauseSong;
PROCEDURE ["C"] I_ResumeSong;
BEGIN paused := FALSE END I_ResumeSong;
PROCEDURE ["C"] I_RegisterSong(data: ADDRESS; length: INTEGER): ADDRESS;
BEGIN
  playing := FALSE;
  IF (bank = NIL) OR (data = NIL) OR (length < 14) OR (length > 16777216) THEN RETURN NIL END;
  IF NOT Decode(data,length) THEN RETURN NIL END;
  RETURN ADR(events)
END I_RegisterSong;
PROCEDURE ["C"] I_UnRegisterSong(handle: ADDRESS);
BEGIN playing := FALSE; count := 0 END I_UnRegisterSong;
PROCEDURE ["C"] I_PlaySong(handle: ADDRESS; looping: INTEGER);
BEGIN
  IF (handle = NIL) OR (count = 0) OR (bankId < 0) THEN RETURN END;
  Rewind; paused := FALSE; loopingSong := looping # 0; playing := TRUE
END I_PlaySong;
PROCEDURE ["C"] I_StopSong;
BEGIN playing := FALSE END I_StopSong;
PROCEDURE ["C"] I_MusicIsPlaying(): INTEGER;
BEGIN RETURN ORD(playing) END I_MusicIsPlaying;
END Music.
