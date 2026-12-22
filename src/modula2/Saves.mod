(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Saves;
FROM SYSTEM IMPORT ADDRESS, ADR, ADDADR, CAST, size_t;
FROM MapAPI IMPORT SaveData, BindSave, Node, Thing, Actor, Area, Wall, Side, View,
  Subsector, GunState, Ceiling, Roof, Platform, Floor, FloorPtr, Ceilings, CeilingTable, SectorAt, SectorIndex, WallAt,
  SwitchSide, PlayerAt, StateAt, ActorInfo, ThinkerHead, ActorAction, P_SetThingPosition,
  P_InitThinkers, P_AddThinker, P_RemoveMobj, P_AddActiveCeiling, P_AddActivePlat,
  I_Error, Z_Malloc, Z_Free, G_VanillaVersionCode, DoomFormatInt, DoomWarnInt,
  DoomJoin, ftell, fread, fwrite, malloc, strlen, strncmp, memset, memcpy;
TYPE
  Links = ARRAY [1..3] OF ADDRESS;
  Door = RECORD link: Links; kind: INTEGER; sector: Area; fields: ARRAY [1..5] OF INTEGER END;
  Flash = RECORD link: Links; sector: Area; fields: ARRAY [1..5] OF INTEGER END;
  Glow = RECORD link: Links; sector: Area; fields: ARRAY [1..3] OF INTEGER END;
VAR
  g: SaveData; loading: BOOLEAN;
  temporary, filename: ADDRESS;
  capacity: size_t;

PROCEDURE ["C"] P_TempSaveGameFile(): ADDRESS;
VAR parts: ARRAY [0..1] OF ADDRESS; name: ARRAY [0..8] OF CHAR;
BEGIN
  IF temporary = NIL THEN
    BindSave(g); name := "temp.dsg";
    parts[0] := g.directory^; parts[1] := ADR(name);
    temporary := DoomJoin(ADR(parts),2)
  END;
  RETURN temporary
END P_TempSaveGameFile;

PROCEDURE ["C"] P_SaveGameFile(slot: INTEGER): ADDRESS;
VAR n: size_t; p: ADDRESS;
BEGIN
  BindSave(g); n := strlen(g.directory^);
  IF capacity < n+32 THEN capacity := n+32; filename := malloc(capacity) END;
  p := memcpy(filename,g.directory^,n);
  DoomFormatInt(ADDADR(filename,VAL(INTEGER,n)),32,"doomsav%d.dsg",slot);
  RETURN filename
END P_SaveGameFile;

PROCEDURE Start(read: BOOLEAN);
BEGIN BindSave(g); loading := read END Start;

PROCEDURE Transfer(p: ADDRESS; n: size_t);
VAR done: size_t;
BEGIN
  IF g.error^ # 0 THEN RETURN END;
  IF loading THEN done := fread(p,1,n,g.stream^)
  ELSE done := fwrite(p,1,n,g.stream^) END;
  IF done # n THEN
    g.error^ := 1;
    IF loading THEN DoomWarnInt("saveg_read8: Unexpected end of file while reading save game\n",0)
    ELSE DoomWarnInt("saveg_write8: Error while writing save game\n",0) END
  END
END Transfer;

PROCEDURE Octet(n: INTEGER): INTEGER;
VAR b: CARDINAL8;
BEGIN b := VAL(CARDINAL8,n); Transfer(ADR(b),1); RETURN VAL(INTEGER,b) END Octet;

PROCEDURE Emit(n: INTEGER);
VAR ignored: INTEGER;
BEGIN ignored := Octet(n) END Emit;

PROCEDURE Pad;
VAR zero: INTEGER;
BEGIN zero := 0; Transfer(ADR(zero),VAL(size_t,(-VAL(INTEGER,ftell(g.stream^))) MOD 4)) END Pad;

PROCEDURE Header(description: ADDRESS): INTEGER;
VAR title: ARRAY [0..23] OF CHAR; expected, tag: ARRAY [0..15] OF CHAR;
    a,b,c,i: INTEGER; unused: ADDRESS; n: size_t;
BEGIN
  unused := memset(ADR(title),0,24);
  IF NOT loading THEN
    n := strlen(description); IF n > 24 THEN n := 24 END;
    unused := memcpy(ADR(title),description,n)
  END;
  Transfer(ADR(title),24);
  unused := memset(ADR(expected),0,16);
  DoomFormatInt(ADR(expected),16,"version %i",G_VanillaVersionCode());
  tag := expected; Transfer(ADR(tag),16);
  IF (g.error^ # 0) OR (strncmp(ADR(tag),ADR(expected),16) # 0) THEN RETURN 0 END;
  IF loading THEN
    g.skill^ := Octet(0); g.episode^ := Octet(0); g.map^ := Octet(0);
    FOR i := 0 TO 3 DO g.active^[i] := Octet(0) END;
    a := Octet(0); b := Octet(0); c := Octet(0);
    g.time^ := 65536*a+256*b+c
  ELSE
    Emit(g.skill^); Emit(g.episode^); Emit(g.map^);
    FOR i := 0 TO 3 DO Emit(g.active^[i]) END;
    Emit(g.time^ DIV 65536); Emit(g.time^ DIV 256); Emit(g.time^)
  END;
  RETURN ORD(g.error^ = 0)
END Header;

PROCEDURE ["C"] P_WriteSaveGameHeader(description: ADDRESS);
VAR ignored: INTEGER;
BEGIN Start(FALSE); ignored := Header(description) END P_WriteSaveGameHeader;
PROCEDURE ["C"] P_ReadSaveGameHeader(): INTEGER;
BEGIN Start(TRUE); RETURN Header(NIL) END P_ReadSaveGameHeader;
PROCEDURE ["C"] P_WriteSaveGameEOF;
BEGIN Start(FALSE); Emit(29) END P_WriteSaveGameEOF;
PROCEDURE ["C"] P_ReadSaveGameEOF(): INTEGER;
BEGIN Start(TRUE); RETURN ORD(Octet(0) = 29) END P_ReadSaveGameEOF;

(* Discard saved 32-bit addresses. Rebuild references from indices. *)
PROCEDURE Pointer(p: ADDRESS);
VAR unused: ADDRESS;
BEGIN
  Transfer(p,4);
  IF loading THEN unused := memset(p,0,SIZE(ADDRESS)) END
END Pointer;

PROCEDURE Image(VAR state: ADDRESS; weapon: BOOLEAN);
VAR i: INTEGER; frame: GunState;
BEGIN
  i := 0;
  IF NOT loading AND (state # NIL) THEN
    i := VAL(INTEGER,CAST(size_t,state)-CAST(size_t,StateAt(0))) DIV VAL(INTEGER,SIZE(frame^))
  END;
  Transfer(ADR(i),4);
  IF loading THEN
    IF (i < 0) OR (i >= 967) THEN I_Error("Invalid savegame state %i",i) END;
    IF weapon AND (i = 0) THEN state := NIL ELSE state := StateAt(i) END
  END
END Image;

PROCEDURE Heroes;
VAR p: View; i,j: INTEGER; check: CARDINAL16; state: ADDRESS;
BEGIN
  FOR i := 0 TO 3 DO
    IF g.active^[i] # 0 THEN
      p := PlayerAt(i); Pad;
      Pointer(ADR(p^.owner));
      Transfer(ADR(p^.state),8);
      check := p^.cmd.check; Transfer(ADR(check),2); p^.cmd.check := VAL(CARDINAL8,check);
      Transfer(ADR(p^.cmd.chat),2);
      (* 50 consecutive 32-bit fields from view height through secret count. *)
      Transfer(ADR(p^.z),200);
      Pointer(ADR(p^.message)); Transfer(ADR(p^.damage),8); Pointer(ADR(p^.attacker));
      Transfer(ADR(p^.extra),12);
      FOR j := 0 TO 1 DO
        state := p^.weapons[j].state; Image(state,TRUE); p^.weapons[j].state := state;
        Transfer(ADR(p^.weapons[j].tics),12)
      END;
      Transfer(ADR(p^.secret),4)
    END
  END
END Heroes;

PROCEDURE ["C"] P_ArchivePlayers;
BEGIN Start(FALSE); Heroes END P_ArchivePlayers;
PROCEDURE ["C"] P_UnArchivePlayers;
BEGIN Start(TRUE); Heroes END P_UnArchivePlayers;

PROCEDURE Height(VAR h: INTEGER);
VAR n: INTEGER16;
BEGIN
  n := VAL(INTEGER16,h DIV 65536); Transfer(ADR(n),2);
  IF loading THEN h := VAL(INTEGER,n)*65536 END
END Height;

PROCEDURE Face(i: INTEGER16);
VAR s: Side;
BEGIN
  IF i < 0 THEN RETURN END;
  s := SwitchSide(i); Height(s^.dx); Height(s^.dy); Transfer(ADR(s^.top),6)
END Face;

PROCEDURE World;
VAR s: Area; w: Wall; i: INTEGER;
BEGIN
  FOR i := 0 TO g.areas^-1 DO
    s := SectorAt(i);
    Height(s^.floor); Height(s^.ceiling); Transfer(ADR(s^.floorPic),10);
    IF loading THEN s^.action := NIL; s^.soundTarget := NIL END
  END;
  FOR i := 0 TO g.lines^-1 DO
    w := WallAt(i); Transfer(ADR(w^.flags),6); Face(w^.side1); Face(w^.side2)
  END
END World;

PROCEDURE ["C"] P_ArchiveWorld;
BEGIN Start(FALSE); World END P_ArchiveWorld;
PROCEDURE ["C"] P_UnArchiveWorld;
BEGIN Start(TRUE); World END P_UnArchiveWorld;

PROCEDURE Thinker(t: Node): BOOLEAN;
VAR action: INTEGER;
BEGIN
  Pointer(ADR(t^.prev)); Pointer(ADR(t^.next));
  action := VAL(INTEGER,CAST(size_t,t^.action)); Transfer(ADR(action),4);
  RETURN action # 0
END Thinker;

PROCEDURE Entity(m: Thing);
VAR id: INTEGER; p: View; ignored: BOOLEAN;
BEGIN
  ignored := Thinker(CAST(Node,m));
  Transfer(ADR(m^.x),12);
  Pointer(ADR(m^.snext)); Pointer(ADR(m^.sprev));
  Transfer(ADR(m^.angle),12);
  Pointer(ADR(m^.bnext)); Pointer(ADR(m^.bprev)); Pointer(ADR(m^.subsector));
  Transfer(ADR(m^.floorZ),36); Pointer(ADR(m^.stats)); Transfer(ADR(m^.tics),4);
  Image(m^.state,FALSE); Transfer(ADR(m^.flags),16);
  Pointer(ADR(m^.target)); Transfer(ADR(m^.reaction),8);
  id := 0;
  IF NOT loading AND (m^.player # NIL) THEN
    id := 1 + VAL(INTEGER,CAST(size_t,m^.player)-CAST(size_t,PlayerAt(0))) DIV VAL(INTEGER,SIZE(p^))
  END;
  Transfer(ADR(id),4);
  IF loading AND (id > 0) THEN
    IF id > 4 THEN I_Error("Invalid savegame player %i",id) END;
    p := PlayerAt(id-1); m^.player := p; p^.owner := m
  END;
  Transfer(ADR(m^.lastlook),14); Pointer(ADR(m^.tracer))
END Entity;

PROCEDURE Fresh(n: size_t): ADDRESS;
BEGIN RETURN memset(Z_Malloc(VAL(INTEGER,n),5,NIL),0,n) END Fresh;

PROCEDURE ["C"] P_ArchiveThinkers;
VAR head,t: Node;
BEGIN
  Start(FALSE); head := ThinkerHead(); t := head^.next;
  WHILE t # head DO
    IF t^.action = ActorAction() THEN Emit(1); Pad; Entity(CAST(Thing,t)) END;
    t := t^.next
  END;
  Emit(0)
END P_ArchiveThinkers;

PROCEDURE ["C"] P_UnArchiveThinkers;
VAR head,t,next: Node; tag: INTEGER; m: Thing; leaf: Subsector;
BEGIN
  Start(TRUE); head := ThinkerHead(); t := head^.next;
  WHILE t # head DO
    next := t^.next;
    IF t^.action = ActorAction() THEN P_RemoveMobj(CAST(Thing,t)) ELSE Z_Free(t) END;
    t := next
  END;
  P_InitThinkers;
  WHILE g.error^ = 0 DO
    tag := Octet(0);
    IF tag = 0 THEN RETURN END;
    IF tag # 1 THEN I_Error("Unknown tclass %i in savegame",tag) END;
    Pad; m := Fresh(SIZE(Actor)); Entity(m);
    IF g.error^ # 0 THEN RETURN END;
    IF (m^.kind < 0) OR (m^.kind >= 137) THEN I_Error("Invalid savegame actor %i",m^.kind) END;
    P_SetThingPosition(m); m^.stats := ActorInfo(m^.kind);
    leaf := m^.subsector; m^.floorZ := leaf^^.floor; m^.ceilingZ := leaf^^.ceiling;
    m^.thinker[3] := ActorAction(); P_AddThinker(m)
  END
END P_UnArchiveThinkers;

PROCEDURE Classify(t: Node): INTEGER;
VAR i: INTEGER; table: Ceilings;
BEGIN
  IF t^.action = NIL THEN
    table := CeilingTable();
    FOR i := 0 TO 29 DO IF CAST(Node,table^[i]) = t THEN RETURN 0 END END
  ELSE
    FOR i := 0 TO 6 DO IF g.actions[i] = t^.action THEN RETURN i END END
  END;
  RETURN -1
END Classify;

PROCEDURE Room(VAR s: Area);
VAR i: INTEGER;
BEGIN
  IF loading THEN i := 0 ELSE i := SectorIndex(s) END;
  Transfer(ADR(i),4);
  IF loading THEN
    IF (i < 0) OR (i >= g.areas^) THEN I_Error("Invalid savegame sector %i",i) END;
    s := SectorAt(i)
  END
END Room;

PROCEDURE Special(t: Node; tag: INTEGER);
TYPE
  Hatch = POINTER TO Door;
  Effect = POINTER TO RECORD link: Links; sector: Area; fields: ARRAY [1..10] OF INTEGER END;
VAR running: BOOLEAN; c: Roof; d: Hatch; f: FloorPtr; e: Effect;
BEGIN
  running := Thinker(t);
  IF tag <= 2 THEN
    CASE tag OF
      0: c := CAST(Roof,t); Transfer(ADR(c^.kind),4); Room(c^.sector);
         Transfer(ADR(c^.low),28);
         IF loading THEN c^.sector^.action := t END
    | 1: d := CAST(Hatch,t); Transfer(ADR(d^.kind),4); Room(d^.sector);
         Transfer(ADR(d^.fields),20);
         IF loading THEN d^.sector^.action := t END
    | 2: f := CAST(FloorPtr,t); Transfer(ADR(f^.kind),8); Room(f^.sector);
         (* Texture is a short, followed by two bytes of memory padding. *)
         Transfer(ADR(f^.direction),10); Transfer(ADR(f^.dest),8);
         IF loading THEN f^.sector^.action := t END
    ELSE END
  ELSE
    e := CAST(Effect,t);
    Room(e^.sector);
    IF tag = 3 THEN
      Transfer(ADR(e^.fields),40);
      IF loading THEN e^.sector^.action := t END
    ELSIF tag = 6 THEN Transfer(ADR(e^.fields),12)
    ELSE Transfer(ADR(e^.fields),20) END
  END;
  IF loading AND (g.error^ = 0) THEN
    IF running OR ((tag # 0) AND (tag # 3)) THEN t^.action := g.actions[tag] END;
    P_AddThinker(t);
    IF tag = 0 THEN P_AddActiveCeiling(t) END;
    IF tag = 3 THEN P_AddActivePlat(t) END
  END
END Special;

PROCEDURE ["C"] P_ArchiveSpecials;
VAR head,t: Node; tag: INTEGER;
BEGIN
  Start(FALSE); head := ThinkerHead(); t := head^.next;
  WHILE t # head DO
    tag := Classify(t);
    IF tag >= 0 THEN Emit(tag); Pad; Special(t,tag) END;
    t := t^.next
  END;
  Emit(7)
END P_ArchiveSpecials;

PROCEDURE ["C"] P_UnArchiveSpecials;
VAR tag: INTEGER; n: size_t; t: Node;
BEGIN
  Start(TRUE);
  WHILE g.error^ = 0 DO
    tag := Octet(7);
    CASE tag OF
      0: n := SIZE(Ceiling)
    | 1: n := SIZE(Door)
    | 2: n := SIZE(Floor)
    | 3: n := SIZE(Platform)
    | 4,5: n := SIZE(Flash)
    | 6: n := SIZE(Glow)
    | 7: RETURN
    ELSE I_Error("P_UnarchiveSpecials:Unknown tclass %i in savegame",tag); RETURN
    END;
    Pad; t := Fresh(n); Special(t,tag)
  END
END P_UnArchiveSpecials;
END Saves.
