(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Levels;
FROM SYSTEM IMPORT ADDRESS, ADR, ADDADR, BITSET16, CAST, size_t;
FROM MapAPI IMPORT LevelData, Globals, ActorData, GridData, BindLevel, BindMap,
  BindActors, BindGrid, Area, Room, Wall, Line, Side, Face, Vertex, Position,
  Leaf, Subarea, Segment, Seg, Branch, Partition, Box, SpawnPoint, View,
  VertexAt, SegmentAt, SectorAt, SwitchSide, LeafAt, BranchAt, WallAt,
  P_SpawnMapThing, S_Start, Z_FreeTags, P_InitThinkers, R_ClearArt, R_PrecacheLevel,
  R_FlatNumForName, R_TextureNumForName, W_ReadLump, W_LumpLength,
  W_CacheLumpNum, W_ReleaseLumpNum, W_GetMap, I_Error, I_GetMemoryValue,
  M_ClearBox, M_AddToBox, M_CheckParm, DoomWarnInt, DoomFormatInt,
  G_DeathMatchSpawnPlayer, P_SpawnSpecials, P_InitSwitchList, P_InitPicAnims,
  R_InitSprites, PlayerAt, PlayerInGame, ConsolePlayer, GameMode, DeathMatch,
  Z_Malloc, memset, FixedDiv;
CONST
  Unit = 65536; Level = 5; Radius = 32*Unit; BlockSize = 128*Unit;
TYPE
  Words = POINTER TO ARRAY [0..1073741823] OF INTEGER16;
VAR
  glass: Room; initialized: BOOLEAN;
  total: INTEGER;

PROCEDURE Allocate(count: INTEGER; stride: size_t): ADDRESS;
VAR n: INTEGER;
BEGIN
  n := count*VAL(INTEGER,stride);
  RETURN memset(Z_Malloc(n,Level,NIL),0,VAL(size_t,n))
END Allocate;

PROCEDURE Fixed(n: INTEGER16): INTEGER;
BEGIN RETURN VAL(INTEGER,n)*Unit END Fixed;
PROCEDURE Min(a,b: INTEGER): INTEGER;
BEGIN IF a < b THEN RETURN a ELSE RETURN b END END Min;
PROCEDURE Max(a,b: INTEGER): INTEGER;
BEGIN IF a > b THEN RETURN a ELSE RETURN b END END Max;

PROCEDURE ["C"] P_LoadVertexes(id: INTEGER);
VAR g: LevelData; src: Words; i: INTEGER; v: Vertex;
BEGIN
  BindLevel(g);
  g.vertices^ := W_LumpLength(id) DIV 4;
  g.vertexBase^ := Allocate(g.vertices^,SIZE(Position));
  src := W_CacheLumpNum(id,1);
  FOR i := 0 TO g.vertices^-1 DO
    v := VertexAt(i); v^.x := Fixed(src^[2*i]); v^.y := Fixed(src^[2*i+1])
  END;
  W_ReleaseLumpNum(id)
END P_LoadVertexes;

PROCEDURE ["C"] GetSectorAtNullAddress(): Area;
VAR ok: INTEGER;
BEGIN
  IF NOT initialized THEN
    ok := I_GetMemoryValue(0,ADR(glass.floor),4);
    ok := I_GetMemoryValue(4,ADR(glass.ceiling),4);
    initialized := TRUE
  END;
  RETURN ADR(glass)
END GetSectorAtNullAddress;

PROCEDURE ["C"] P_LoadSectors(id: INTEGER);
VAR g: LevelData; src: Words; i,j: INTEGER; s: Area;
BEGIN
  BindLevel(g);
  g.areas^ := W_LumpLength(id) DIV 26;
  g.sectorBase^ := Allocate(g.areas^,SIZE(Room));
  src := W_CacheLumpNum(id,1);
  FOR i := 0 TO g.areas^-1 DO
    s := SectorAt(i); j := i*13;
    s^.floor := Fixed(src^[j]); s^.ceiling := Fixed(src^[j+1]);
    s^.floorPic := VAL(INTEGER16,R_FlatNumForName(ADR(src^[j+2])));
    s^.ceilingPic := VAL(INTEGER16,R_FlatNumForName(ADR(src^[j+6])));
    s^.light := src^[j+10]; s^.special := src^[j+11]; s^.tag := src^[j+12]
  END;
  W_ReleaseLumpNum(id)
END P_LoadSectors;

PROCEDURE ["C"] P_LoadSideDefs(id: INTEGER);
VAR g: LevelData; src: Words; i,j: INTEGER; s: Side;
BEGIN
  BindLevel(g);
  g.sides^ := W_LumpLength(id) DIV 30;
  g.sideBase^ := Allocate(g.sides^,SIZE(Face));
  src := W_CacheLumpNum(id,1);
  FOR i := 0 TO g.sides^-1 DO
    s := SwitchSide(i); j := i*15;
    s^.dx := Fixed(src^[j]); s^.dy := Fixed(src^[j+1]);
    s^.top := VAL(INTEGER16,R_TextureNumForName(ADR(src^[j+2])));
    s^.bottom := VAL(INTEGER16,R_TextureNumForName(ADR(src^[j+6])));
    s^.middle := VAL(INTEGER16,R_TextureNumForName(ADR(src^[j+10])));
    s^.sector := SectorAt(src^[j+14])
  END;
  W_ReleaseLumpNum(id)
END P_LoadSideDefs;

PROCEDURE ["C"] P_LoadLineDefs(id: INTEGER);
VAR g: LevelData; src: Words; i,j: INTEGER; w: Wall; a,b: Vertex; s: Side;
BEGIN
  BindLevel(g);
  g.lines^ := W_LumpLength(id) DIV 14;
  g.lineBase^ := Allocate(g.lines^,SIZE(Line));
  src := W_CacheLumpNum(id,1);
  FOR i := 0 TO g.lines^-1 DO
    w := WallAt(i); j := i*7;
    a := VertexAt(src^[j]); b := VertexAt(src^[j+1]);
    w^.v1 := a; w^.v2 := b; w^.dx := b^.x-a^.x; w^.dy := b^.y-a^.y;
    w^.flags := CAST(BITSET16,src^[j+2]);
    w^.special := src^[j+3]; w^.tag := src^[j+4];
    IF w^.dx = 0 THEN w^.slope := 1
    ELSIF w^.dy = 0 THEN w^.slope := 0
    ELSIF FixedDiv(w^.dy,w^.dx) > 0 THEN w^.slope := 2
    ELSE w^.slope := 3 END;
    w^.bounds.top := Max(a^.y,b^.y); w^.bounds.bottom := Min(a^.y,b^.y);
    w^.bounds.left := Min(a^.x,b^.x); w^.bounds.right := Max(a^.x,b^.x);
    w^.side1 := src^[j+5]; w^.side2 := src^[j+6];
    IF w^.side1 >= 0 THEN s := SwitchSide(w^.side1); w^.front := s^.sector END;
    IF w^.side2 >= 0 THEN s := SwitchSide(w^.side2); w^.back := s^.sector END
  END;
  W_ReleaseLumpNum(id)
END P_LoadLineDefs;

PROCEDURE ["C"] P_LoadSegs(id: INTEGER);
VAR g: LevelData; src: Words; i,j,other: INTEGER; part: Segment; w: Wall; s: Side;
BEGIN
  BindLevel(g);
  g.segments^ := W_LumpLength(id) DIV 12;
  g.segmentBase^ := Allocate(g.segments^,SIZE(Seg));
  src := W_CacheLumpNum(id,1);
  FOR i := 0 TO g.segments^-1 DO
    part := SegmentAt(i); j := i*6;
    part^.v1 := VertexAt(src^[j]); part^.v2 := VertexAt(src^[j+1]);
    part^.angle := Fixed(src^[j+2]); part^.distance := Fixed(src^[j+5]);
    w := WallAt(src^[j+3]); part^.wall := w;
    IF src^[j+4] = 0 THEN s := SwitchSide(w^.side1); other := w^.side2
    ELSE s := SwitchSide(w^.side2); other := w^.side1 END;
    part^.side := s; part^.front := s^.sector;
    IF 2 IN w^.flags THEN
      IF (other < 0) OR (other >= g.sides^) THEN part^.back := GetSectorAtNullAddress()
      ELSE s := SwitchSide(other); part^.back := s^.sector END
    END
  END;
  W_ReleaseLumpNum(id)
END P_LoadSegs;

PROCEDURE ["C"] P_LoadSubsectors(id: INTEGER);
VAR g: LevelData; src: Words; i: INTEGER; s: Leaf;
BEGIN
  BindLevel(g);
  g.leaves^ := W_LumpLength(id) DIV 4;
  g.leafBase^ := Allocate(g.leaves^,SIZE(Subarea));
  src := W_CacheLumpNum(id,1);
  FOR i := 0 TO g.leaves^-1 DO
    s := LeafAt(i); s^.count := src^[2*i]; s^.first := src^[2*i+1]
  END;
  W_ReleaseLumpNum(id)
END P_LoadSubsectors;

PROCEDURE ["C"] P_LoadNodes(id: INTEGER);
VAR g: LevelData; src: Words; i,j,k: INTEGER; n: Branch;
BEGIN
  BindLevel(g);
  g.nodes^ := W_LumpLength(id) DIV 28;
  g.nodeBase^ := Allocate(g.nodes^,SIZE(Partition));
  src := W_CacheLumpNum(id,1);
  FOR i := 0 TO g.nodes^-1 DO
    n := BranchAt(i); j := i*14;
    n^.plane.x := Fixed(src^[j]); n^.plane.y := Fixed(src^[j+1]);
    n^.plane.dx := Fixed(src^[j+2]); n^.plane.dy := Fixed(src^[j+3]);
    FOR k := 0 TO 1 DO
      INC(j,4);
      n^.bounds[k].top := Fixed(src^[j]); n^.bounds[k].bottom := Fixed(src^[j+1]);
      n^.bounds[k].left := Fixed(src^[j+2]); n^.bounds[k].right := Fixed(src^[j+3]);
      n^.child[k] := CAST(CARDINAL16,src^[i*14+12+k])
    END
  END;
  W_ReleaseLumpNum(id)
END P_LoadNodes;

PROCEDURE ["C"] P_LoadBlockMap(id: INTEGER);
VAR grid: GridData; g: Globals; src: Words; n, cells, words, i, lines: INTEGER;
BEGIN
  BindMap(g); BindGrid(grid);
  n := W_LumpLength(id);
  IF n < 8 THEN I_Error("Short BLOCKMAP header") END;
  src := Z_Malloc(n,Level,NIL); W_ReadLump(id,src);
  grid.lump^ := ADR(src^[0]); grid.map^ := ADR(src^[4]);
  g.orgX^ := Fixed(src^[0]); g.orgY^ := Fixed(src^[1]);
  grid.width^ := src^[2]; grid.height^ := src^[3];
  cells := grid.width^ * grid.height^; words := n DIV 2;
  IF (grid.width^ <= 0) OR (grid.height^ <= 0) OR (cells >= words - 4) THEN
    I_Error("Invalid BLOCKMAP dimensions")
  END;
  (* Cell lists can overlap. Exclude trailing padding, then check the pool once. *)
  WHILE (words > cells + 4) AND (src^[words - 1] # -1) DO DEC(words) END;
  IF words = cells + 4 THEN I_Error("Unterminated BLOCKMAP list") END;
  FOR i := 4 TO cells + 3 DO
    IF (VAL(INTEGER,src^[i]) < cells + 4) OR (VAL(INTEGER,src^[i]) >= words) THEN I_Error("Invalid BLOCKMAP offset") END
  END;
  lines := W_LumpLength(id - 8) DIV 14; (* LINEDEFS *)
  FOR i := cells + 4 TO words - 1 DO
    IF (VAL(INTEGER,src^[i]) < -1) OR (VAL(INTEGER,src^[i]) >= lines) THEN I_Error("Invalid BLOCKMAP line") END
  END;
  grid.links^ := Allocate(cells,SIZE(ADDRESS))
END P_LoadBlockMap;

PROCEDURE Append(s: Area; w: Wall);
BEGIN s^.lines^[s^.count] := w; INC(s^.count) END Append;

PROCEDURE Bounds(s: Area; VAR g: Globals; VAR grid: GridData);
VAR b: Box; i: INTEGER; w: Wall; v: Vertex;
BEGIN
  M_ClearBox(b);
  FOR i := 0 TO s^.count-1 DO
    w := s^.lines^[i];
    v := w^.v1; M_AddToBox(b,v^.x,v^.y);
    v := w^.v2; M_AddToBox(b,v^.x,v^.y)
  END;
  s^.origin.x := (b.right+b.left) / 2; s^.origin.y := (b.top+b.bottom) / 2;
  s^.blocks.top := Min((b.top-g.orgY^+Radius) DIV BlockSize,grid.height^-1);
  s^.blocks.bottom := Max((b.bottom-g.orgY^-Radius) DIV BlockSize,0);
  s^.blocks.left := Max((b.left-g.orgX^-Radius) DIV BlockSize,0);
  s^.blocks.right := Min((b.right-g.orgX^+Radius) DIV BlockSize,grid.width^-1)
END Bounds;

PROCEDURE ["C"] P_GroupLines;
VAR data: LevelData; g: Globals; grid: GridData; i: INTEGER;
    leaf: Leaf; part: Segment; face: Side; w: Wall; s: Area; buffer: ADDRESS;
BEGIN
  BindLevel(data); BindGrid(grid); BindMap(g);
  FOR i := 0 TO data.leaves^-1 DO
    leaf := LeafAt(i); part := SegmentAt(leaf^.first); face := part^.side;
    leaf^.sector := face^.sector
  END;
  total := data.lines^;
  FOR i := 0 TO data.lines^-1 DO
    w := WallAt(i); INC(w^.front^.count);
    IF (w^.back # NIL) AND (w^.back # w^.front) THEN
      INC(w^.back^.count); INC(total)
    END
  END;
  buffer := Allocate(total,SIZE(ADDRESS));
  FOR i := 0 TO data.areas^-1 DO
    s := SectorAt(i); s^.lines := buffer;
    buffer := ADDADR(buffer,s^.count*VAL(INTEGER,SIZE(ADDRESS))); s^.count := 0
  END;
  FOR i := 0 TO data.lines^-1 DO
    w := WallAt(i); Append(w^.front,w);
    IF (w^.back # NIL) AND (w^.back # w^.front) THEN Append(w^.back,w) END
  END;
  FOR i := 0 TO data.areas^-1 DO Bounds(SectorAt(i),g,grid) END
END P_GroupLines;

PROCEDURE Reject(id: INTEGER);
VAR g: LevelData; n, actual, missing, value, i: INTEGER; unused: ADDRESS;
    pad: ARRAY [0..3] OF INTEGER; contents: POINTER TO ARRAY [0..15] OF CARDINAL8;
BEGIN
  BindLevel(g);
  n := (g.areas^*g.areas^+7) DIV 8; actual := W_LumpLength(id);
  IF actual >= n THEN g.reject^ := W_CacheLumpNum(id,Level); RETURN END;
  g.reject^ := Z_Malloc(n,Level,g.reject); W_ReadLump(id,g.reject^);
  (* The DOS zone header following the short REJECT lump. *)
  pad[0] := total*4+24; pad[1] := 0; pad[2] := 50; pad[3] := 1D4A11H;
  contents := ADR(pad); missing := n-actual;
  FOR i := 0 TO Min(missing,16)-1 DO g.reject^^[actual+i] := contents^[i] END;
  IF missing > 16 THEN
    DoomWarnInt("PadRejectArray: REJECT lump too short to pad! (%i > 16)\n",missing);
    IF M_CheckParm("-reject_pad_with_ff") # 0 THEN value := 255 ELSE value := 0 END;
    unused := memset(ADR(g.reject^^[actual+16]),value,VAL(size_t,missing-16))
  END
END Reject;

PROCEDURE ["C"] P_LoadThings(id: INTEGER);
VAR src: POINTER TO ARRAY [0..107374181] OF SpawnPoint;
    at: SpawnPoint; n, i: INTEGER;
BEGIN
  src := W_CacheLumpNum(id,1); n := W_LumpLength(id) DIV 10; i := 0;
  LOOP
    IF i >= n THEN EXIT END;
    at := src^[i];
    IF GameMode() # 2 THEN
      CASE at.kind OF
        64..69,71,84,88,89: EXIT
      ELSE END
    END;
    P_SpawnMapThing(ADR(at)); INC(i)
  END;
  W_ReleaseLumpNum(id)
END P_LoadThings;

PROCEDURE MapId(episode, map: INTEGER): INTEGER;
VAR name: ARRAY [0..8] OF CHAR;
BEGIN
  IF GameMode() = 2 THEN DoomFormatInt(ADR(name),9,"MAP%02i",map)
  ELSE
    name[0] := "E"; name[1] := CHR(48+episode);
    name[2] := "M"; name[3] := CHR(48+map); name[4] := 0C
  END;
  RETURN W_GetMap(name)
END MapId;

PROCEDURE ["C"] P_SetupLevel(episode, map, mask, skill: INTEGER);
VAR g: LevelData; a: ActorData; world: Globals; i, id: INTEGER; p: View;
BEGIN
  BindLevel(g); BindActors(a); BindMap(world);
  a.kills^ := 0; a.items^ := 0; g.secrets^ := 0; g.frags^ := 0; g.par^ := 180;
  FOR i := 0 TO 3 DO
    p := PlayerAt(i); p^.kills := 0; p^.items := 0; p^.secrets := 0
  END;
  p := PlayerAt(ConsolePlayer()); p^.z := 1;
  (* Demo playback skips the optional preload. *)
  S_Start; R_ClearArt; Z_FreeTags(Level,6); P_InitThinkers;
  id := MapId(episode,map); world.time^ := 0;
  P_LoadBlockMap(id+10); P_LoadVertexes(id+4); P_LoadSectors(id+8);
  P_LoadSideDefs(id+3); P_LoadLineDefs(id+2); P_LoadSubsectors(id+6);
  P_LoadNodes(id+7); P_LoadSegs(id+5); P_GroupLines; Reject(id+9);
  g.bodies^ := 0; a.next^ := ADR(a.deathStarts^[0]);
  P_LoadThings(id+1);
  IF DeathMatch() # 0 THEN
    FOR i := 0 TO 3 DO
      IF PlayerInGame(i) # 0 THEN
        p := PlayerAt(i); p^.owner := NIL; G_DeathMatchSpawnPlayer(i)
      END
    END
  END;
  a.head^ := 0; a.tail^ := 0;
  P_SpawnSpecials;
  IF g.precache^ # 0 THEN R_PrecacheLevel END
END P_SetupLevel;

PROCEDURE ["C"] P_Init;
VAR g: LevelData;
BEGIN
  BindLevel(g); P_InitSwitchList; P_InitPicAnims; R_InitSprites(g.names)
END P_Init;
END Levels.
