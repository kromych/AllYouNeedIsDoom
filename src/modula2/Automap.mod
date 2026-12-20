(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Automap;
FROM SYSTEM IMPORT ADDRESS, ADR, CAST;
FROM MapAPI IMPORT Position, Vertex, Area, Wall, Thing, View, Stroke, Slope, MapEvent,
  Pixels, AutomapData, Globals, LevelData, BindAutomap, BindMap, BindLevel,
  PlayerAt, PlayerInGame, ConsolePlayer, Episode, DeathMatch, IsNetGame, VertexAt,
  WallAt, SectorAt, FixedMul, FixedDiv, W_CacheLumpName, W_ReleaseLumpName,
  ST_Responder, cht_CheckCheat, V_DrawPatch, V_MarkRect, DoomFormatInt, memset;
CONST
  Unit = 65536; Width = 320; Height = 168; Block = 128*Unit; Max = 2147483647;
TYPE
  Window = RECORD x,y,w,h: INTEGER END;
  Shape = POINTER TO ARRAY [0..65535] OF Stroke;
VAR
  a: AutomapData; g: Globals; map: LevelData;
  view, saved: Window;
  low, high, pan, previous: Position;
  fb: Pixels; player: View;
  zoom, scale, inverse, minimum, maximum, level, episode: INTEGER;
  ready, stopped, follow, grid, full: BOOLEAN;
  reveal, nextMark, ticks, light, nextTick, phase: INTEGER;
  markers: ARRAY [0..9] OF Position;
  digits: ARRAY [0..9] OF ADDRESS;
  message: ARRAY [0..19] OF CHAR;

PROCEDURE Bind;
BEGIN
  IF ready THEN RETURN END;
  BindAutomap(a); BindMap(g); BindLevel(map);
  episode := -1; level := -1; stopped := TRUE; follow := TRUE;
  zoom := Unit; scale := 13107; ready := TRUE
END Bind;

PROCEDURE Screen(n: INTEGER): INTEGER;
BEGIN RETURN FixedMul(n,scale) DIV Unit END Screen;
PROCEDURE World(n: INTEGER): INTEGER;
BEGIN RETURN FixedMul(n*Unit,inverse) END World;
PROCEDURE X(x: INTEGER): INTEGER;
BEGIN RETURN Screen(x-view.x) END X;
PROCEDURE Y(y: INTEGER): INTEGER;
BEGIN RETURN Height-Screen(y-view.y) END Y;
PROCEDURE Ratio(n,d: INTEGER): INTEGER;
BEGIN
  IF d # 0 THEN RETURN FixedDiv(n,d) END;
  IF n < 0 THEN RETURN -Max END;
  RETURN Max
END Ratio;
PROCEDURE ["C"] AM_getIslope(VAR s: Stroke; VAR result: Slope);
VAR dx,dy: INTEGER;
BEGIN
  dx := s.u-s.x; dy := s.y-s.v;
  result.inverse := Ratio(dx,dy); result.direct := Ratio(dy,dx)
END AM_getIslope;

PROCEDURE Center(x,y: INTEGER);
BEGIN view.x := x-view.w/2; view.y := y-view.h/2 END Center;
PROCEDURE ["C"] AM_activateNewScale;
VAR x,y: INTEGER;
BEGIN
  x := view.x+view.w/2; y := view.y+view.h/2;
  view.w := World(Width); view.h := World(Height); Center(x,y)
END AM_activateNewScale;
PROCEDURE ["C"] AM_saveScaleAndLoc;
BEGIN saved := view END AM_saveScaleAndLoc;
PROCEDURE ["C"] AM_restoreScaleAndLoc;
BEGIN
  view := saved;
  IF follow THEN Center(player^.owner^.x,player^.owner^.y) END;
  scale := FixedDiv(Width*Unit,view.w); inverse := FixedDiv(Unit,scale)
END AM_restoreScaleAndLoc;

PROCEDURE ["C"] AM_addMark;
BEGIN
  markers[nextMark].x := view.x+view.w/2;
  markers[nextMark].y := view.y+view.h/2;
  nextMark := (nextMark+1) MOD 10
END AM_addMark;
PROCEDURE ["C"] AM_clearMarks;
VAR i: INTEGER;
BEGIN FOR i := 0 TO 9 DO markers[i].x := -1 END; nextMark := 0 END AM_clearMarks;

PROCEDURE ["C"] AM_findMinMaxBoundaries;
VAR i,x,y: INTEGER; p: Vertex;
BEGIN
  Bind; low.x := Max; low.y := Max; high.x := -Max; high.y := -Max;
  FOR i := 0 TO map.vertices^-1 DO
    p := VertexAt(i);
    IF p^.x < low.x THEN low.x := p^.x ELSIF p^.x > high.x THEN high.x := p^.x END;
    IF p^.y < low.y THEN low.y := p^.y ELSIF p^.y > high.y THEN high.y := p^.y END
  END;
  x := FixedDiv(Width*Unit,high.x-low.x); y := FixedDiv(Height*Unit,high.y-low.y);
  IF x < y THEN minimum := x ELSE minimum := y END;
  maximum := FixedDiv(Height*Unit,32*Unit)
END AM_findMinMaxBoundaries;

PROCEDURE ["C"] AM_changeWindowLoc;
BEGIN
  IF (pan.x # 0) OR (pan.y # 0) THEN follow := FALSE; previous.x := Max END;
  INC(view.x,pan.x); INC(view.y,pan.y);
  IF view.x+view.w/2 > high.x THEN view.x := high.x-view.w/2
  ELSIF view.x+view.w/2 < low.x THEN view.x := low.x-view.w/2 END;
  IF view.y+view.h/2 > high.y THEN view.y := high.y-view.h/2
  ELSIF view.y+view.h/2 < low.y THEN view.y := low.y-view.h/2 END
END AM_changeWindowLoc;

PROCEDURE Notify(kind,code,key: INTEGER);
VAR e: MapEvent; used: INTEGER;
BEGIN
  e.kind := kind; e.code := code; e.key := key; e.x := 0; e.y := 0;
  used := ST_Responder(e)
END Notify;

PROCEDURE ["C"] AM_initVariables;
VAR id,i: INTEGER;
BEGIN
  Bind; a.active^ := 1; fb := a.video^; previous.x := Max;
  ticks := 0; light := 0; pan.x := 0; pan.y := 0; zoom := Unit;
  view.w := World(Width); view.h := World(Height); id := ConsolePlayer();
  IF PlayerInGame(id) = 0 THEN
    id := 0;
    FOR i := 3 TO 0 BY -1 DO IF PlayerInGame(i) # 0 THEN id := i END END
  END;
  player := PlayerAt(id); Center(player^.owner^.x,player^.owner^.y);
  AM_changeWindowLoc; AM_saveScaleAndLoc; Notify(1,616D6500H,0)
END AM_initVariables;

PROCEDURE Pictures(cache: BOOLEAN);
VAR name: ARRAY [0..8] OF CHAR; i: INTEGER;
BEGIN
  name := "AMMNUM0";
  FOR i := 0 TO 9 DO
    name[6] := CHR(48+i);
    IF cache THEN digits[i] := W_CacheLumpName(name,1)
    ELSE W_ReleaseLumpName(name) END
  END
END Pictures;
PROCEDURE ["C"] AM_loadPics;
BEGIN Pictures(TRUE) END AM_loadPics;
PROCEDURE ["C"] AM_unloadPics;
BEGIN Pictures(FALSE) END AM_unloadPics;
PROCEDURE ["C"] AM_LevelInit;
BEGIN
  AM_clearMarks; AM_findMinMaxBoundaries;
  scale := FixedDiv(minimum,45875);
  IF scale > maximum THEN scale := minimum END;
  inverse := FixedDiv(Unit,scale)
END AM_LevelInit;
PROCEDURE ["C"] AM_Stop;
BEGIN
  Bind; AM_unloadPics; a.active^ := 0; Notify(0,1,616D7800H); stopped := TRUE
END AM_Stop;
PROCEDURE ["C"] AM_Start;
BEGIN
  Bind;
  IF NOT stopped THEN AM_Stop END;
  stopped := FALSE;
  IF (level # g.map^) OR (episode # Episode()) THEN
    AM_LevelInit; level := g.map^; episode := Episode()
  END;
  AM_initVariables; AM_loadPics
END AM_Start;

PROCEDURE Rescale(s: INTEGER);
BEGIN scale := s; inverse := FixedDiv(Unit,s); AM_activateNewScale END Rescale;
PROCEDURE ["C"] AM_minOutWindowScale;
BEGIN Rescale(minimum) END AM_minOutWindowScale;
PROCEDURE ["C"] AM_maxOutWindowScale;
BEGIN Rescale(maximum) END AM_maxOutWindowScale;
PROCEDURE ["C"] AM_changeWindowScale;
VAR s: INTEGER;
BEGIN
  s := FixedMul(scale,zoom);
  IF s < minimum THEN AM_minOutWindowScale
  ELSIF s > maximum THEN AM_maxOutWindowScale
  ELSE Rescale(s) END
END AM_changeWindowScale;

PROCEDURE Press(k: INTEGER): INTEGER;
BEGIN
  IF (k = a.east^) OR (k = a.west^) THEN
    IF follow THEN RETURN 0 END;
    IF k = a.east^ THEN pan.x := World(4) ELSE pan.x := -World(4) END
  ELSIF (k = a.north^) OR (k = a.south^) THEN
    IF follow THEN RETURN 0 END;
    IF k = a.north^ THEN pan.y := World(4) ELSE pan.y := -World(4) END
  ELSIF k = a.zoomOut^ THEN zoom := 64250
  ELSIF k = a.zoomIn^ THEN zoom := 66846
  ELSIF k = a.toggle^ THEN full := FALSE; a.view^ := 1; AM_Stop
  ELSIF k = a.maxZoom^ THEN
    full := NOT full;
    IF full THEN AM_saveScaleAndLoc; AM_minOutWindowScale ELSE AM_restoreScaleAndLoc END
  ELSIF k = a.follow^ THEN
    follow := NOT follow; previous.x := Max;
    IF follow THEN message := "Follow Mode ON" ELSE message := "Follow Mode OFF" END;
    player^.message := ADR(message)
  ELSIF k = a.grid^ THEN
    grid := NOT grid;
    IF grid THEN message := "Grid ON" ELSE message := "Grid OFF" END;
    player^.message := ADR(message)
  ELSIF k = a.mark^ THEN
    DoomFormatInt(ADR(message),20,"Marked Spot %d",nextMark);
    player^.message := ADR(message); AM_addMark
  ELSIF k = a.clear^ THEN
    AM_clearMarks; message := "All Marks Cleared"; player^.message := ADR(message)
  ELSE RETURN 0
  END;
  RETURN 1
END Press;

PROCEDURE ["C"] AM_Responder(VAR e: MapEvent): INTEGER;
VAR k,used: INTEGER;
BEGIN
  Bind; k := e.code;
  IF a.active^ = 0 THEN
    IF (e.kind # 0) OR (k # a.toggle^) THEN RETURN 0 END;
    AM_Start; a.view^ := 0; RETURN 1
  END;
  IF e.kind = 0 THEN
    used := Press(k);
    IF (DeathMatch() = 0) AND (cht_CheckCheat(a.code,CHR(e.key MOD 256)) # 0) THEN
      reveal := (reveal+1) MOD 3; RETURN 0
    END;
    RETURN used
  ELSIF e.kind = 1 THEN
    IF (k = a.east^) OR (k = a.west^) THEN IF NOT follow THEN pan.x := 0 END
    ELSIF (k = a.north^) OR (k = a.south^) THEN IF NOT follow THEN pan.y := 0 END
    ELSIF (k = a.zoomOut^) OR (k = a.zoomIn^) THEN zoom := Unit END
  END;
  RETURN 0
END AM_Responder;

PROCEDURE ["C"] AM_doFollowPlayer;
VAR m: Thing;
BEGIN
  m := player^.owner;
  IF (previous.x = m^.x) AND (previous.y = m^.y) THEN RETURN END;
  Center(World(Screen(m^.x)),World(Screen(m^.y)));
  previous.x := m^.x; previous.y := m^.y
END AM_doFollowPlayer;
PROCEDURE ["C"] AM_updateLightLev;
BEGIN
  IF ticks <= nextTick THEN RETURN END;
  CASE phase OF
    0: light := 0 | 1: light := 4 | 2: light := 7 | 3: light := 10
  | 4: light := 12 | 5: light := 14
  ELSE light := 15 END;
  phase := (phase+1) MOD 8; nextTick := ticks+6-ticks MOD 6
END AM_updateLightLev;
PROCEDURE ["C"] AM_Ticker;
BEGIN
  Bind;
  IF a.active^ = 0 THEN RETURN END;
  INC(ticks);
  IF follow THEN AM_doFollowPlayer END;
  IF zoom # Unit THEN AM_changeWindowScale END;
  IF (pan.x # 0) OR (pan.y # 0) THEN AM_changeWindowLoc END
END AM_Ticker;
PROCEDURE ["C"] AM_clearFB(color: INTEGER);
VAR ignored: ADDRESS;
BEGIN ignored := memset(fb,color,Width*Height) END AM_clearFB;

TYPE Edges = SET OF [0..3];
CONST Left = 0; Right = 1; Bottom = 2; Top = 3;
PROCEDURE Outside(x,y: INTEGER): Edges;
VAR edges: Edges;
BEGIN
  edges := Edges{};
  IF x < 0 THEN INCL(edges,Left) ELSIF x >= Width THEN INCL(edges,Right) END;
  IF y < 0 THEN INCL(edges,Top) ELSIF y >= Height THEN INCL(edges,Bottom) END;
  RETURN edges
END Outside;

PROCEDURE ["C"] AM_clipMline(VAR s,f: Stroke): INTEGER;
VAR first,second,edges: Edges; dx,dy,x,y: INTEGER;
BEGIN
  IF ((s.x < view.x) AND (s.u < view.x)) OR ((s.y < view.y) AND (s.v < view.y)) OR
     ((s.x > view.x+view.w) AND (s.u > view.x+view.w)) OR
     ((s.y > view.y+view.h) AND (s.v > view.y+view.h)) THEN RETURN 0 END;
  f.x := X(s.x); f.y := Y(s.y); f.u := X(s.u); f.v := Y(s.v);
  LOOP
    first := Outside(f.x,f.y); second := Outside(f.u,f.v);
    IF first*second # Edges{} THEN RETURN 0 END;
    IF first+second = Edges{} THEN RETURN 1 END;
    IF first # Edges{} THEN edges := first ELSE edges := second END;
    dx := f.u-f.x; dy := f.v-f.y;
    IF Top IN edges THEN x := f.x-dx*f.y/dy; y := 0
    ELSIF Bottom IN edges THEN x := f.x+dx*(Height-f.y)/dy; y := Height-1
    ELSIF Right IN edges THEN x := Width-1; y := f.y+dy*(x-f.x)/dx
    ELSE x := 0; y := f.y-dy*f.x/dx END;
    IF first # Edges{} THEN f.x := x; f.y := y ELSE f.u := x; f.v := y END
  END
END AM_clipMline;

PROCEDURE ["C"] AM_drawFline(VAR f: Stroke; color: INTEGER);
VAR x,y,dx,dy,sx,sy,err,twice: INTEGER;
BEGIN
  IF Outside(f.x,f.y)+Outside(f.u,f.v) # Edges{} THEN RETURN END;
  x := f.x; y := f.y; dx := ABS(f.u-x); dy := ABS(f.v-y);
  IF x > f.u THEN sx := -1 ELSE sx := 1 END;
  IF y > f.v THEN sy := -1 ELSE sy := 1 END;
  err := dx-dy;
  LOOP
    fb^[y*Width+x] := VAL(CARDINAL8,color MOD 256);
    IF (x = f.u) AND (y = f.v) THEN RETURN END;
    twice := 2*err;
    IF twice >= -dy THEN DEC(err,dy); INC(x,sx) END;
    IF twice <= dx THEN INC(err,dx); INC(y,sy) END
  END
END AM_drawFline;

PROCEDURE ["C"] AM_drawMline(VAR s: Stroke; color: INTEGER);
VAR f: Stroke;
BEGIN IF AM_clipMline(s,f) # 0 THEN AM_drawFline(f,color) END END AM_drawMline;
PROCEDURE Segment(x,y,u,v,color: INTEGER);
VAR s: Stroke;
BEGIN s.x := x; s.y := y; s.u := u; s.v := v; AM_drawMline(s,color) END Segment;

PROCEDURE First(n,origin: INTEGER): INTEGER;
VAR delta,rem: INTEGER;
BEGIN
  delta := n-origin; rem := delta - (delta / Block)*Block;
  IF rem = 0 THEN RETURN n END;
  RETURN n+Block-rem
END First;
PROCEDURE ["C"] AM_drawGrid(color: INTEGER);
VAR x,y,r,t: INTEGER;
BEGIN
  r := view.x+view.w; t := view.y+view.h;
  x := First(view.x,g.orgX^);
  WHILE x < r DO Segment(x,view.y,x,t,color); INC(x,Block) END;
  y := First(view.y,g.orgY^);
  WHILE y < t DO Segment(view.x,y,r,y,color); INC(y,Block) END
END AM_drawGrid;

PROCEDURE Color(w: Wall): INTEGER;
BEGIN
  IF (reveal = 0) AND (7 IN w^.flags) THEN RETURN -1 END;
  IF (reveal = 0) AND NOT (8 IN w^.flags) THEN
    IF player^.powers[4] # 0 THEN RETURN 99 END;
    RETURN -1
  END;
  IF w^.back = NIL THEN RETURN 176+light END;
  IF w^.special = 39 THEN RETURN 184 END;
  IF 5 IN w^.flags THEN RETURN 176+light END;
  IF w^.front^.floor # w^.back^.floor THEN RETURN 64+light END;
  IF w^.front^.ceiling # w^.back^.ceiling THEN RETURN 231+light END;
  IF reveal # 0 THEN RETURN 96+light END;
  RETURN -1
END Color;
PROCEDURE ["C"] AM_drawWalls;
VAR w: Wall; p,q: Vertex; i,c: INTEGER;
BEGIN
  FOR i := 0 TO map.lines^-1 DO
    w := WallAt(i); c := Color(w);
    IF c >= 0 THEN
      p := w^.v1; q := w^.v2; Segment(p^.x,p^.y,q^.x,q^.y,c)
    END
  END
END AM_drawWalls;

PROCEDURE ["C"] AM_rotate(VAR x,y: INTEGER; angle: CARDINAL);
VAR i,c,s,tmp: INTEGER;
BEGIN
  Bind; i := VAL(INTEGER,angle DIV 524288);
  c := g.sine^[i+2048]; s := g.sine^[i];
  tmp := FixedMul(x,c)-FixedMul(y,s);
  y := FixedMul(x,s)+FixedMul(y,c); x := tmp
END AM_rotate;

PROCEDURE Glyph(s: Stroke; factor: INTEGER; angle: CARDINAL; color,x,y: INTEGER);
BEGIN
  IF factor # 0 THEN
    s.x := FixedMul(factor,s.x); s.y := FixedMul(factor,s.y);
    s.u := FixedMul(factor,s.u); s.v := FixedMul(factor,s.v)
  END;
  IF angle # 0 THEN AM_rotate(s.x,s.y,angle); AM_rotate(s.u,s.v,angle) END;
  Segment(s.x+x,s.y+y,s.u+x,s.v+y,color)
END Glyph;
PROCEDURE ["C"] AM_drawLineCharacter(data: ADDRESS; n,factor: INTEGER; angle: CARDINAL; color,x,y: INTEGER);
VAR strokes: Shape; i: INTEGER;
BEGIN
  strokes := data;
  FOR i := 0 TO n-1 DO Glyph(strokes^[i],factor,angle,color,x,y) END
END AM_drawLineCharacter;
PROCEDURE Edge(m: Thing; color,x,y,u,v: INTEGER);
VAR s: Stroke;
BEGIN
  s.x := x; s.y := y; s.u := u; s.v := v; Glyph(s,0,m^.angle,color,m^.x,m^.y)
END Edge;

PROCEDURE Arrow(m: Thing; color: INTEGER; detailed: BOOLEAN);
CONST R = 128*Unit DIV 7; Tail = -R+R DIV 8;
VAR sign,h: INTEGER;
BEGIN
  IF detailed THEN h := R DIV 6 ELSE h := R DIV 4 END;
  Edge(m,color,Tail,0,R,0);
  FOR sign := 1 TO -1 BY -2 DO
    Edge(m,color,R,0,R-R DIV 2,sign*h);
    Edge(m,color,Tail,0,-R-R DIV 8,sign*h);
    Edge(m,color,-R+3*R DIV 8,0,Tail,sign*h)
  END;
  IF NOT detailed THEN RETURN END;
  Edge(m,color,-(R DIV 2),0,-(R DIV 2),-h);
  Edge(m,color,-(R DIV 2),-h,h-R DIV 2,-h);
  Edge(m,color,h-R DIV 2,-h,h-R DIV 2,R DIV 4);
  Edge(m,color,-h,0,-h,-h);
  Edge(m,color,-h,-h,0,-h);
  Edge(m,color,0,-h,0,R DIV 4);
  Edge(m,color,h,R DIV 4,h,-(R DIV 7));
  Edge(m,color,h,-(R DIV 7),h+R DIV 32,-(R DIV 7)-R DIV 32);
  Edge(m,color,h+R DIV 32,-(R DIV 7)-R DIV 32,h+R DIV 10,-(R DIV 7))
END Arrow;

PROCEDURE ["C"] AM_drawPlayers;
VAR i,c: INTEGER; p: View;
BEGIN
  IF IsNetGame() = 0 THEN Arrow(player^.owner,209,reveal # 0); RETURN END;
  FOR i := 0 TO 3 DO
    p := PlayerAt(i);
    IF (PlayerInGame(i) # 0) AND ((DeathMatch() = 0) OR (a.demo^ # 0) OR (p = player)) THEN
      CASE i OF 0: c := 112 | 1: c := 96 | 2: c := 64 ELSE c := 176 END;
      IF p^.powers[2] # 0 THEN c := 246 END;
      Arrow(p^.owner,c,FALSE)
    END
  END
END AM_drawPlayers;
PROCEDURE ["C"] AM_drawThings(color,range: INTEGER);
CONST H = 45875*16; L = -8*Unit; R = 16*Unit;
VAR i: INTEGER; s: Area; m: Thing;
BEGIN
  INC(color,light);
  FOR i := 0 TO map.areas^-1 DO
    s := SectorAt(i); m := s^.things;
    WHILE m # NIL DO
      Edge(m,color,L,-H,R,0); Edge(m,color,R,0,L,H); Edge(m,color,L,H,L,-H);
      m := m^.snext
    END
  END
END AM_drawThings;
PROCEDURE ["C"] AM_drawMarks;
VAR i,x,y: INTEGER;
BEGIN
  FOR i := 0 TO 9 DO
    IF markers[i].x # -1 THEN
      x := X(markers[i].x); y := Y(markers[i].y);
      IF (x >= 0) AND (x <= Width-5) AND (y >= 0) AND (y <= Height-6) THEN
        V_DrawPatch(x,y,digits[i])
      END
    END
  END
END AM_drawMarks;
PROCEDURE ["C"] AM_drawCrosshair(color: INTEGER);
BEGIN fb^[Width*(Height+1) DIV 2] := VAL(CARDINAL8,color) END AM_drawCrosshair;
PROCEDURE ["C"] AM_Drawer;
BEGIN
  Bind;
  IF a.active^ = 0 THEN RETURN END;
  AM_clearFB(0);
  IF grid THEN AM_drawGrid(104) END;
  AM_drawWalls; AM_drawPlayers;
  IF reveal = 2 THEN AM_drawThings(112,16) END;
  AM_drawCrosshair(96); AM_drawMarks; V_MarkRect(0,0,Width,Height)
END AM_Drawer;
END Automap.
