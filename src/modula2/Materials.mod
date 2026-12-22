(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Materials;
FROM Directory IMPORT LumpAt, LumpCount, Entry;
FROM SYSTEM IMPORT ADR, ADDRESS, CAST, ADDADR, BITSET32, size_t;
FROM MapAPI IMPORT R_GetFilterPreference, malloc, free, R_ArtScale, MaterialState, BindMaterials, Ints, Area, Side, SectorAt, SwitchSide,
  Thing, Node, ThinkerHead, ActorAction, W_GetNumForName, W_CheckNumForName,
  W_LumpLength, W_LumpNameHash, W_CacheLumpNum, W_ReleaseLumpNum,
  I_ConsoleStdout, Z_Malloc, Z_Free, Z_ChangeTag2, I_Error, putchar, puts, strncasecmp;

CONST Static = 1; Cache = 8; Unit = 65536;
TYPE
  Texels = POINTER TO ARRAY [0..67108863] OF CARDINAL16;
  Artwork = RECORD pixels: Texels; width, height, id, factor: INTEGER END;
  Picture = POINTER TO Artwork;
  Bytes = POINTER TO ARRAY [0..1073741823] OF CARDINAL8;
  Patch = RECORD x, y: INTEGER16; lump: INTEGER END;
  Texture = POINTER TO RECORD
    name: ARRAY [0..7] OF CARDINAL8;
    width, height: INTEGER16; index: INTEGER;
    next: Texture; count: INTEGER16;
    pieces: ARRAY [0..32767] OF Patch
  END;
  Directory = POINTER TO ARRAY [0..65535] OF Texture;
VAR
  g: MaterialState;
  pictures: ARRAY [0..12287] OF Artwork;
  flatPixels: Texels;
  mmpx: BOOLEAN;
  brightness: ARRAY [0..255] OF CARDINAL16;
  textures, buckets: Directory;
  cache: POINTER TO ARRAY [0..65535] OF ADDRESS;

PROCEDURE Allocate(n: INTEGER): ADDRESS;
BEGIN RETURN Z_Malloc(n, Static, NIL) END Allocate;

PROCEDURE Zeroes(n: INTEGER): ADDRESS;
VAR p: Bytes; i: INTEGER;
BEGIN
  p := Allocate(n);
  FOR i := 0 TO n-1 DO p^[i] := 0 END;
  RETURN p
END Zeroes;

PROCEDURE Read16(p: Bytes; n: INTEGER): INTEGER;
VAR v: INTEGER;
BEGIN
  v := VAL(INTEGER,p^[n]) + 256*VAL(INTEGER,p^[n+1]);
  IF v >= 32768 THEN DEC(v, Unit) END;
  RETURN v
END Read16;

PROCEDURE Read32(p: Bytes; n: INTEGER): INTEGER;
BEGIN RETURN (Read16(p,n) MOD Unit) + Read16(p,n+2)*Unit END Read32;

PROCEDURE Min(a,b: INTEGER): INTEGER;
BEGIN IF a < b THEN RETURN a ELSE RETURN b END END Min;
PROCEDURE Max(a,b: INTEGER): INTEGER;
BEGIN IF a > b THEN RETURN a ELSE RETURN b END END Max;

PROCEDURE ["C"] R_DrawColumnInCache(src, dst: ADDRESS; y, height: INTEGER);
VAR p, out: Bytes; n, pos, first, last, i: INTEGER;
BEGIN
  p := src; out := dst;
  WHILE p^[0] # 255 DO
    pos := y+VAL(INTEGER,p^[0]); n := p^[1];
    first := Max(pos, 0); last := Min(pos+n, height);
    FOR i := first TO last-1 DO out^[i] := p^[3+i-first] END;
    p := ADDADR(p, n+4)
  END
END R_DrawColumnInCache;

PROCEDURE ["C"] R_GenerateLookup(id: INTEGER);
VAR t: Texture; counts, image: Bytes; width, i, x, left, last, start, rc: INTEGER;
BEGIN
  t := textures^[id]; width := t^.width;
  cache^[id] := NIL; g.size^^[id] := 0;
  counts := Zeroes(width);
  FOR i := 0 TO t^.count-1 DO
    WITH t^.pieces[i] DO
      image := W_CacheLumpNum(lump, Cache);
      left := x
    END;
    last := Min(width, left+Read16(image,0));
    FOR x := Max(0,left) TO last-1 DO
      INC(counts^[x]);
      g.lumps^^[id]^[x] := VAL(INTEGER16, t^.pieces[i].lump);
      start := Read32(image, 8+4*(x-left));
      g.offsets^^[id]^[x] := VAL(CARDINAL16, start+3)
    END
  END;
  FOR x := 0 TO width-1 DO
    IF counts^[x] = 0 THEN
      rc := puts("R_GenerateLookup: column without a patch");
      Z_Free(counts); RETURN
    ELSIF counts^[x] > 1 THEN
      g.lumps^^[id]^[x] := -1;
      g.offsets^^[id]^[x] := VAL(CARDINAL16, g.size^^[id]);
      INC(g.size^^[id], t^.height);
      IF g.size^^[id] > Unit THEN I_Error("R_GenerateLookup: texture exceeds 64k") END
    END
  END;
  Z_Free(counts)
END R_GenerateLookup;

PROCEDURE ["C"] R_GenerateComposite(id: INTEGER);
VAR t: Texture; block, image: Bytes; i, x, left, last, pos: INTEGER;
BEGIN
  t := textures^[id];
  block := Z_Malloc(g.size^^[id], Static, ADR(cache^[id]));
  FOR i := 0 TO t^.count-1 DO
    image := W_CacheLumpNum(t^.pieces[i].lump, Cache);
    left := t^.pieces[i].x;
    last := Min(t^.width, left+Read16(image,0));
    FOR x := Max(0,left) TO last-1 DO
      IF g.lumps^^[id]^[x] < 0 THEN
        pos := Read32(image, 8+4*(x-left));
        R_DrawColumnInCache(ADDADR(image, pos), ADDADR(block, g.offsets^^[id]^[x]),
                            t^.pieces[i].y, t^.height)
      END
    END
  END;
  Z_ChangeTag2(block, Cache, "Materials.mod", 0)
END R_GenerateComposite;

PROCEDURE ["C"] R_GetColumn(id, x: INTEGER): ADDRESS;
VAR lump, pos: INTEGER;
BEGIN
  x := CAST(INTEGER, CAST(BITSET32,x) * CAST(BITSET32,g.mask^^[id]));
  lump := g.lumps^^[id]^[x]; pos := g.offsets^^[id]^[x];
  IF lump > 0 THEN RETURN ADDADR(W_CacheLumpNum(lump,Cache),pos) END;
  IF cache^[id] = NIL THEN R_GenerateComposite(id) END;
  RETURN ADDADR(cache^[id],pos)
END R_GetColumn;

PROCEDURE Bucket(name: ADDRESS): INTEGER;
BEGIN RETURN VAL(INTEGER, W_LumpNameHash(name) MOD VAL(CARDINAL, g.textures^)) END Bucket;

PROCEDURE IndexNames;
VAR i, key: INTEGER; t: Texture;
BEGIN
  buckets := Zeroes(g.textures^*VAL(INTEGER,SIZE(ADDRESS)));
  (* Earlier names have precedence. *)
  FOR i := g.textures^-1 TO 0 BY -1 DO
    t := textures^[i];
    key := Bucket(ADR(t^.name));
    t^.index := i; t^.next := buckets^[key];
    buckets^[key] := t
  END
END IndexNames;

PROCEDURE Identity(n: INTEGER): Ints;
VAR p: Ints; i: INTEGER;
BEGIN
  p := Allocate((n+1)*4);
  FOR i := 0 TO n-1 DO p^[i] := i END;
  RETURN p
END Identity;

PROCEDURE PatchNames(VAR n: INTEGER): Ints;
VAR id, i, j: INTEGER; src: Bytes; list: Ints; name: ARRAY [0..8] OF CARDINAL8;
BEGIN
  id := W_GetNumForName("PNAMES");
  src := W_CacheLumpNum(id,Static);
  n := Read32(src,0);
  list := Allocate(n*4);
  name[8] := 0;
  FOR i := 0 TO n-1 DO
    FOR j := 0 TO 7 DO name[j] := src^[4+8*i+j] END;
    list^[i] := W_CheckNumForName(ADR(name))
  END;
  W_ReleaseLumpNum(id);
  RETURN list
END PatchNames;

PROCEDURE Parse(id: INTEGER; src: Bytes; available: INTEGER; list: Ints; count: INTEGER);
VAR n, width, height, j, k, ref, power: INTEGER; t: Texture;
BEGIN
  n := Read16(src,20); width := Read16(src,12); height := Read16(src,14);
  IF (n < 1) OR (n > (available-22) DIV 10) OR (width < 1) OR (height < 1) THEN
    I_Error("R_InitTextures: invalid dimensions or patch count")
  END;
  t := Allocate(VAL(INTEGER,SIZE(t^)-SIZE(t^.pieces))+n*VAL(INTEGER,SIZE(Patch)));
  textures^[id] := t;
  t^.width := VAL(INTEGER16,width); t^.height := VAL(INTEGER16,height);
  t^.count := VAL(INTEGER16,n);
  FOR j := 0 TO 7 DO t^.name[j] := src^[j] END;
  FOR j := 0 TO n-1 DO
    k := 22+10*j; ref := Read16(src,k+4);
    IF (ref < 0) OR (ref >= count) OR (list^[ref] < 0) THEN
      I_Error("R_InitTextures: missing patch in texture")
    END;
    WITH t^.pieces[j] DO
      x := VAL(INTEGER16, Read16(src,k));
      y := VAL(INTEGER16, Read16(src,k+2));
      lump := list^[ref]
    END
  END;
  g.lumps^^[id] := Allocate(width*2);
  g.offsets^^[id] := Allocate(width*2);
  power := 1;
  WHILE power*2 <= width DO power := power*2 END;
  g.mask^^[id] := power-1;
  g.height^^[id] := height*Unit
END Parse;

PROCEDURE ReadDirectory(src: Bytes; limit, first, count: INTEGER; list: Ints; names: INTEGER);
VAR i, pos, rc: INTEGER;
BEGIN
  IF (count < 0) OR (count > (limit-4) DIV 4) THEN I_Error("R_InitTextures: bad directory size") END;
  FOR i := 0 TO count-1 DO
    IF (first+i) MOD 64 = 0 THEN rc := putchar(46) END;
    pos := Read32(src,4+4*i);
    IF (pos < 0) OR (pos > limit-22) THEN I_Error("R_InitTextures: bad directory") END;
    Parse(first+i, ADDADR(src,pos), limit-pos, list, names)
  END
END ReadDirectory;

PROCEDURE ["C"] R_InitTextures;
VAR id, other, names, n, m, total, slots, i, rc: INTEGER;
    first, second: Bytes; list: Ints; name: ARRAY [0..8] OF CHAR;
BEGIN
  list := PatchNames(names);
  id := W_GetNumForName("TEXTURE1"); first := W_CacheLumpNum(id,Static);
  n := Read32(first,0);
  name := "TEXTURE2"; other := W_CheckNumForName(ADR(name));
  m := 0; second := NIL;
  IF other >= 0 THEN second := W_CacheLumpNum(other,Static); m := Read32(second,0) END;
  g.textures^ := n+m;
  textures := Allocate((n+m)*VAL(INTEGER,SIZE(ADDRESS)));
  g.lumps^ := Allocate((n+m)*VAL(INTEGER,SIZE(ADDRESS)));
  g.offsets^ := Allocate((n+m)*VAL(INTEGER,SIZE(ADDRESS)));
  cache := Allocate((n+m)*VAL(INTEGER,SIZE(ADDRESS)));
  g.size^ := Allocate((n+m)*4);
  g.mask^ := Allocate((n+m)*4);
  g.height^ := Allocate((n+m)*4);
  total := W_GetNumForName("S_END") - W_GetNumForName("S_START") - 1;
  IF I_ConsoleStdout() # 0 THEN
    slots := (total+63) DIV 64 + (n+m+63) DIV 64 + 9;
    rc := putchar(91);
    FOR i := 1 TO slots DO rc := putchar(32) END;
    rc := putchar(93);
    FOR i := 0 TO slots DO rc := putchar(8) END
  END;
  ReadDirectory(first, W_LumpLength(id), 0, n, list, names);
  IF other >= 0 THEN ReadDirectory(second, W_LumpLength(other), n, m, list, names) END;
  Z_Free(list);
  W_ReleaseLumpNum(id);
  IF other >= 0 THEN W_ReleaseLumpNum(other) END;
  FOR i := 0 TO g.textures^-1 DO R_GenerateLookup(i) END;
  g.textureIds^ := Identity(g.textures^);
  IndexNames
END R_InitTextures;

(* Sectors and saves carry signed 16-bit slots. Preserve the first range,
   including markers. Later ranges replace the artwork in place. *)
TYPE Slot = RECORD lump, next: INTEGER END;
VAR slots: ARRAY [0..32767] OF Slot;
    heads: ARRAY [0..1023] OF INTEGER;

PROCEDURE ["C"] R_CheckFlatNumForName(name: ADDRESS): INTEGER;
VAR i: INTEGER; e: Entry;
BEGIN
  IF g.flats^ = 0 THEN RETURN -1 END;
  i := heads[W_LumpNameHash(name) MOD 1024];
  WHILE i >= 0 DO
    e := LumpAt(VAL(CARDINAL,slots[i].lump));
    IF strncasecmp(ADR(e^.name),name,8) = 0 THEN RETURN i END;
    i := slots[i].next
  END;
  RETURN -1
END R_CheckFlatNumForName;

PROCEDURE FlatRange(first, last: INTEGER);
VAR i, id: INTEGER; key: CARDINAL; name: ADDRESS; base: BOOLEAN; e: Entry;
BEGIN
  g.first^ := first; g.last^ := last; base := g.flats^ = 0;
  FOR i := first TO last DO
    e := LumpAt(VAL(CARDINAL,i));
    name := ADR(e^.name);
    IF base THEN id := -1 ELSE id := R_CheckFlatNumForName(name) END;
    IF id < 0 THEN
      IF g.flats^ > VAL(INTEGER,HIGH(slots)) THEN I_Error("Too many flats") END;
      id := g.flats^; INC(g.flats^);
      key := W_LumpNameHash(name) MOD 1024;
      slots[id].next := heads[key]; heads[key] := id
    END;
    slots[id].lump := i
  END
END FlatRange;

PROCEDURE Marker(name: ADDRESS; tag: ARRAY OF CHAR): BOOLEAN;
BEGIN RETURN strncasecmp(name,ADR(tag[0]),8) = 0 END Marker;

PROCEDURE ["C"] R_InitFlats;
VAR i, first: INTEGER; file, name: ADDRESS; e: Entry;
BEGIN
  FOR i := 0 TO HIGH(heads) DO heads[i] := -1 END;
  g.flats^ := 0;
  first := -1; file := NIL;
  FOR i := 0 TO VAL(INTEGER,LumpCount())-1 DO
    e := LumpAt(VAL(CARDINAL,i)); name := ADR(e^.name);
    IF e^.file # file THEN first := -1; file := e^.file END;
    IF Marker(name,"F_START") OR Marker(name,"FF_START") THEN
      first := i+1
    ELSIF (first >= 0) AND (Marker(name,"F_END") OR Marker(name,"FF_END")) THEN
      FlatRange(first,i-1);
      first := -1
    END
  END;
  IF g.flats^ = 0 THEN I_Error("No flats found") END;
  g.flatIds^ := Identity(g.flats^)
END R_InitFlats;

PROCEDURE Checked(id: INTEGER): INTEGER;
BEGIN
  IF (id < 0) OR (id >= g.flats^) THEN I_Error("Invalid flat number") END;
  RETURN id
END Checked;

PROCEDURE ArtworkLump(id: INTEGER): INTEGER;
VAR lump: INTEGER; e: Entry;
BEGIN
  lump := slots[id].lump;
  e := LumpAt(VAL(CARDINAL,lump));
  IF e^.length < 4096 THEN I_Error("Incomplete flat %.8s",ADR(e^.name)) END;
  RETURN lump
END ArtworkLump;

PROCEDURE ["C"] R_FlatLump(pic: INTEGER): INTEGER;
BEGIN RETURN ArtworkLump(Checked(g.flatIds^^[Checked(pic)])) END R_FlatLump;

PROCEDURE ["C"] R_InitSpriteLumps;
VAR i, rc: INTEGER; p: Bytes;
BEGIN
  g.start^ := W_GetNumForName("S_START")+1;
  g.stop^ := W_GetNumForName("S_END")-1;
  g.images^ := g.stop^-g.start^+1;
  g.width^ := Allocate(g.images^*4);
  g.left^ := Allocate(g.images^*4);
  g.top^ := Allocate(g.images^*4);
  FOR i := 0 TO g.images^-1 DO
    IF i MOD 64 = 0 THEN rc := putchar(46) END;
    p := W_CacheLumpNum(g.start^+i,Cache);
    g.width^^[i] := Read16(p,0)*Unit;
    g.left^^[i] := Read16(p,4)*Unit;
    g.top^^[i] := Read16(p,6)*Unit
  END
END R_InitSpriteLumps;

PROCEDURE ["C"] R_InitColormaps;
BEGIN g.maps^ := W_CacheLumpNum(W_GetNumForName("COLORMAP"),Static) END R_InitColormaps;

PROCEDURE InitFilter;
VAR id,i: INTEGER; p: Bytes;
BEGIN
  mmpx := R_GetFilterPreference() # 0;
  IF NOT mmpx THEN RETURN END;
  (* Use the base palette before gamma, lighting or damage flashes. *)
  id := W_GetNumForName("PLAYPAL");
  IF W_LumpLength(id) < 768 THEN I_Error("Incomplete PLAYPAL") END;
  p := W_CacheLumpNum(id,Cache);
  FOR i := 0 TO 255 DO
    brightness[i] := VAL(CARDINAL16,p^[3*i]) + VAL(CARDINAL16,p^[3*i+1]) + VAL(CARDINAL16,p^[3*i+2])
  END
END InitFilter;

PROCEDURE ["C"] R_InitData;
VAR rc: INTEGER;
BEGIN
  R_InitTextures; rc := putchar(46);
  R_InitFlats; rc := putchar(46);
  R_InitSpriteLumps; rc := putchar(46);
  R_InitColormaps; InitFilter
END R_InitData;

PROCEDURE ["C"] R_FlatNumForName(name: ADDRESS): INTEGER;
VAR id: INTEGER;
BEGIN
  id := R_CheckFlatNumForName(name);
  IF id < 0 THEN I_Error("Missing flat %.8s",name) END;
  RETURN id
END R_FlatNumForName;

(* Border and finale tiles stay on the named frame. *)
PROCEDURE ["C"] R_CacheFlat(name: ADDRESS): ADDRESS;
BEGIN RETURN W_CacheLumpNum(ArtworkLump(R_FlatNumForName(name)),Cache) END R_CacheFlat;

PROCEDURE ["C"] R_CheckTextureNumForName(name: ADDRESS): INTEGER;
VAR t: Texture; p: Bytes;
BEGIN
  p := name;
  IF p^[0] = 45 THEN RETURN 0 END;
  t := buckets^[Bucket(name)];
  WHILE t # NIL DO
    IF strncasecmp(ADR(t^.name), name, 8) = 0 THEN RETURN t^.index END;
    t := t^.next
  END;
  RETURN -1
END R_CheckTextureNumForName;

PROCEDURE ["C"] R_TextureNumForName(name: ADDRESS): INTEGER;
VAR id: INTEGER;
BEGIN
  id := R_CheckTextureNumForName(name);
  IF id < 0 THEN I_Error("R_TextureNumForName: texture not found") END;
  RETURN id
END R_TextureNumForName;

PROCEDURE Fetch(id: INTEGER): INTEGER;
VAR p: ADDRESS;
BEGIN p := W_CacheLumpNum(id,Cache); RETURN W_LumpLength(id) END Fetch;

(* A slot holds only the requested scale. Check the complete texture or
   lump number because large WADs can map several numbers to one slot. *)
PROCEDURE Resize(img: Picture; w,h: INTEGER);
BEGIN
  IF (w <= 0) OR (h <= 0) OR (w > 32768) OR (h > 32768) OR (w > 67108864 DIV h) THEN
    I_Error("Invalid artwork size")
  END;
  img^.pixels := malloc(VAL(size_t,2*w*h));
  IF img^.pixels = NIL THEN I_Error("Out of memory for artwork") END;
  img^.width := w; img^.height := h
END Resize;

PROCEDURE Lookup(base,id,w,h: INTEGER): Picture;
VAR img: Picture; i: INTEGER;
BEGIN
  img := ADR(pictures[base+id MOD 4096]);
  IF img^.pixels # NIL THEN
    IF (img^.id = id) AND (img^.factor = R_ArtScale()) THEN RETURN img END;
    free(img^.pixels)
  END;
  Resize(img,w,h);
  img^.factor := 1; img^.id := id;
  FOR i := 0 TO w*h-1 DO img^.pixels^[i] := 65535 END;
  RETURN img
END Lookup;

(* Indexed MMPX, adapted from McGuire and Gagiu (2021).
   https://jcgt.org/published/0010/02/04/ *)
PROCEDURE Light(c: CARDINAL16): CARDINAL16;
BEGIN
  IF c = 65535 THEN RETURN c END;
  RETURN brightness[c]
END Light;

PROCEDURE Sample(src: Texels; w,h: INTEGER; tile: BOOLEAN; x,y: INTEGER): CARDINAL16;
BEGIN
  IF (x < 0) OR (x >= w) OR (y < 0) OR (y >= h) THEN
    IF NOT tile THEN RETURN 65535 END;
    x := (x+3*w) MOD w; y := (y+3*h) MOD h
  END;
  RETURN src^[y*w+x]
END Sample;

PROCEDURE Refine(src,dst: Texels; w,h: INTEGER; tile: BOOLEAN);
VAR
  dx,dy,order: ARRAY [0..3] OF INTEGER;
  side,diag,far,quad: ARRAY [0..3] OF CARDINAL16;
  c,ink: CARDINAL16;
  x,y,i,j,k,l,t,pos: INTEGER;
  darker,join,tip: BOOLEAN;
BEGIN
  (* Clockwise from north. Side i connects corners i and j. *)
  dx[0] := 0; dx[1] := 1; dx[2] := 0; dx[3] := -1;
  dy[0] := -1; dy[1] := 0; dy[2] := 1; dy[3] := 0;
  order[0] := 0; order[1] := 2; order[2] := 3; order[3] := 1;
  FOR y := 0 TO h-1 DO
    FOR x := 0 TO w-1 DO
      c := src^[y*w+x];
      FOR i := 0 TO 3 DO
        l := (i+3) MOD 4;
        side[i] := Sample(src,w,h,tile,x+dx[i],y+dy[i]);
        diag[i] := Sample(src,w,h,tile,x+dx[i]+dx[l],y+dy[i]+dy[l]);
        far[i] := Sample(src,w,h,tile,x+2*dx[i],y+2*dy[i]);
        quad[i] := c
      END;
      (* Round corners while preserving single pixels. *)
      FOR i := 0 TO 3 DO
        j := (i+1) MOD 4; k := (i+2) MOD 4; l := (i+3) MOD 4;
        ink := side[i];
        IF (ink # c) AND (ink = side[l]) AND (ink # side[j]) AND (ink # side[k]) THEN
          darker := Light(ink) <= Light(c);
          IF ((c = diag[i]) OR (darker AND ((c = diag[l]) OR (c = diag[j])))) AND
             NOT ((ink = diag[i]) AND darker AND (c = far[l]) AND (c = far[i])) THEN
            quad[i] := ink
          END
        END
      END;
      (* Junctions and pointed tips span two corners. *)
      FOR i := 0 TO 3 DO
        j := (i+1) MOD 4; k := (i+2) MOD 4; l := (i+3) MOD 4;
        ink := side[i];
        IF (ink # c) AND (side[k] = c) AND (far[k] = c) THEN
          join := (diag[i] = c) AND (diag[j] = c) AND (side[l] = ink) AND (side[j] = ink) AND
                  (Sample(src,w,h,tile,x+3*dx[i],y+3*dy[i]) # ink);
          tip := (Light(ink) < Light(c)) AND (diag[k] = c) AND (diag[l] = c) AND
                 (side[l] # c) AND (side[j] # c) AND (diag[i] # c) AND (diag[j] # c);
          IF join OR tip THEN quad[i] := ink; quad[j] := ink END
        END
      END;
      (* Continue shallow slopes vertically before horizontally. *)
      FOR t := 0 TO 3 DO
        i := order[t]; j := (i+1) MOD 4; k := (i+2) MOD 4; l := (i+3) MOD 4;
        ink := side[i];
        IF (ink # c) AND (ink # side[k]) AND (ink # diag[k]) AND (ink # diag[l]) THEN
          IF (diag[i] = ink) AND (side[j] = ink) AND (far[j] = ink) AND (side[l] # ink) AND
             (Sample(src,w,h,tile,x+2*dx[j]-dx[i],y+2*dy[j]-dy[i]) # ink) THEN
            quad[i] := quad[j]
          ELSIF (diag[j] = ink) AND (side[l] = ink) AND (far[l] = ink) AND (side[j] # ink) AND
                (Sample(src,w,h,tile,x+2*dx[l]-dx[i],y+2*dy[l]-dy[i]) # ink) THEN
            quad[j] := quad[i]
          END
        END
      END;
      pos := 4*y*w+2*x;
      dst^[pos] := quad[0]; dst^[pos+1] := quad[1];
      dst^[pos+2*w] := quad[3]; dst^[pos+2*w+1] := quad[2]
    END
  END
END Refine;

(* Scale2x wraps tiles at their edges. The outside of a sprite uses the
   same transparent sentinel as the gaps between its posts. *)
PROCEDURE Scale2x(src,dst: Texels; w,h: INTEGER; tile: BOOLEAN);
VAR x,y,i,j: INTEGER; c,u,d,l,r: CARDINAL16;
BEGIN
  FOR y := 0 TO h-1 DO
    FOR x := 0 TO w-1 DO
      i := y*w+x; c := src^[i];
      IF y > 0 THEN u := src^[i-w] ELSIF tile THEN u := src^[i+w*(h-1)] ELSE u := 65535 END;
      IF y+1 < h THEN d := src^[i+w] ELSIF tile THEN d := src^[x] ELSE d := 65535 END;
      IF x > 0 THEN l := src^[i-1] ELSIF tile THEN l := src^[i+w-1] ELSE l := 65535 END;
      IF x+1 < w THEN r := src^[i+1] ELSIF tile THEN r := src^[i-w+1] ELSE r := 65535 END;
      j := 4*y*w+2*x;
      dst^[j] := c; dst^[j+1] := c; dst^[j+2*w] := c; dst^[j+2*w+1] := c;
      IF (u # d) AND (l # r) THEN
        IF u = l THEN dst^[j] := u END;
        IF u = r THEN dst^[j+1] := u END;
        IF d = l THEN dst^[j+2*w] := d END;
        IF d = r THEN dst^[j+2*w+1] := d END
      END
    END
  END
END Scale2x;

PROCEDURE Enlarge(img: Picture; tile: BOOLEAN);
VAR src, dst: Texels; w,h: INTEGER;
BEGIN
  WHILE img^.factor < R_ArtScale() DO
    w := img^.width; h := img^.height; src := img^.pixels;
    Resize(img,2*w,2*h); dst := img^.pixels;
    IF mmpx THEN Refine(src,dst,w,h,tile)
    ELSE Scale2x(src,dst,w,h,tile) END;
    free(src); img^.factor := 2*img^.factor
  END
END Enlarge;

PROCEDURE Posts(img: Picture; x, origin: INTEGER; src: Bytes);
VAR i,y,n: INTEGER;
BEGIN
  WHILE src^[0] # 255 DO
    n := src^[1];
    FOR i := 0 TO n-1 DO
      y := origin+VAL(INTEGER,src^[0])+i;
      IF (y >= 0) AND (y < img^.height) THEN img^.pixels^[y*img^.width+x] := src^[3+i] END
    END;
    src := ADDADR(src,n+4)
  END
END Posts;

PROCEDURE ["C"] R_WallArt(id: INTEGER): ADDRESS;
VAR img: Picture; t: Texture; i,x,left,last: INTEGER; p: Bytes;
BEGIN
  t := textures^[id]; img := Lookup(0,id,t^.width,t^.height);
  IF img^.factor = 1 THEN
    FOR i := 0 TO t^.count-1 DO
      p := W_CacheLumpNum(t^.pieces[i].lump,Cache);
      left := t^.pieces[i].x; last := Min(t^.width,left+Read16(p,0));
      FOR x := Max(0,left) TO last-1 DO
        Posts(img,x,t^.pieces[i].y,ADDADR(p,Read32(p,8+4*(x-left))))
      END
    END;
    Enlarge(img,TRUE)
  END;
  RETURN img
END R_WallArt;

PROCEDURE ["C"] R_SpriteArt(id: INTEGER; data: ADDRESS): ADDRESS;
VAR img: Picture; x: INTEGER; p: Bytes;
BEGIN
  p := data; img := Lookup(4096,id,Read16(p,0),Read16(p,2));
  IF img^.factor = 1 THEN
    FOR x := 0 TO img^.width-1 DO Posts(img,x,0,ADDADR(p,Read32(p,8+4*x))) END;
    Enlarge(img,FALSE)
  END;
  RETURN img
END R_SpriteArt;

PROCEDURE ["C"] R_SelectFlat(id: INTEGER; data: ADDRESS);
VAR img: Picture; i: INTEGER; p: Bytes;
BEGIN
  img := Lookup(8192,id,64,64); p := data;
  IF img^.factor = 1 THEN
    FOR i := 0 TO 4095 DO img^.pixels^[i] := p^[i] END;
    Enlarge(img,TRUE)
  END;
  flatPixels := img^.pixels
END R_SelectFlat;

PROCEDURE ["C"] R_FlatPixels(): ADDRESS;
BEGIN RETURN flatPixels END R_FlatPixels;

PROCEDURE ["C"] R_ClearArt;
VAR i: INTEGER;
BEGIN
  FOR i := 0 TO HIGH(pictures) DO
    IF pictures[i].pixels # NIL THEN free(pictures[i].pixels); pictures[i].pixels := NIL END
  END;
  flatPixels := NIL
END R_ClearArt;

PROCEDURE ["C"] R_PrecacheLevel;
VAR present: Bytes; i,j,k: INTEGER; room: Area; face: Side; t: Texture;
    head, p: Node; actor: Thing;
BEGIN
  IF g.demo^ # 0 THEN RETURN END;
  present := Zeroes(g.flats^);
  FOR i := 0 TO g.areas^-1 DO
    room := SectorAt(i);
    present^[Checked(room^.floorPic)] := 1; present^[Checked(room^.ceilingPic)] := 1
  END;
  g.flatBytes^ := 0;
  FOR i := 0 TO g.flats^-1 DO
    IF present^[i] # 0 THEN INC(g.flatBytes^, Fetch(slots[i].lump)) END
  END;
  Z_Free(present);

  present := Zeroes(g.textures^);
  FOR i := 0 TO g.sides^-1 DO
    face := SwitchSide(i);
    present^[face^.top] := 1; present^[face^.middle] := 1; present^[face^.bottom] := 1
  END;
  present^[g.sky^] := 1;
  g.textureBytes^ := 0;
  FOR i := 0 TO g.textures^-1 DO
    IF present^[i] # 0 THEN
      t := textures^[i];
      FOR j := 0 TO t^.count-1 DO INC(g.textureBytes^, Fetch(t^.pieces[j].lump)) END
    END
  END;
  Z_Free(present);

  present := Zeroes(g.sprites^);
  head := ThinkerHead(); p := head^.next;
  WHILE p # head DO
    IF p^.action = ActorAction() THEN actor := CAST(ADDRESS,p); present^[actor^.sprite] := 1 END;
    p := p^.next
  END;
  g.spriteBytes^ := 0;
  FOR i := 0 TO g.sprites^-1 DO
    IF present^[i] # 0 THEN
      FOR j := 0 TO g.defs^^[i].count-1 DO
        FOR k := 0 TO 7 DO
          INC(g.spriteBytes^, Fetch(g.start^ + VAL(INTEGER,g.defs^^[i].frames^[j].lumps[k])))
        END
      END
    END
  END;
  Z_Free(present)
END R_PrecacheLevel;

BEGIN BindMaterials(g)
END Materials.
