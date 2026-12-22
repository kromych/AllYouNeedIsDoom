(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Sprites;
FROM SYSTEM IMPORT ADR, ADDRESS, ADDADR, CAST, BITSET32, size_t;
FROM MapAPI IMPORT R_RenderScale, R_ArtScale, R_ViewPixels, R_SpriteArt,
  Thing, Area, View, Overlay, Visible, Image, Sprite, SpriteFrame,
  DrawFn, DrawSeg, WallSpan, ViewData, BindView, WallState, BindWalls,
  MaterialState, BindMaterials, SpriteState, BindSprites, BspState, BindBsp,
  FixedMul, FixedDiv, LumpName, LumpAt, W_GetNumForName, W_CacheLumpNum,
  Z_Malloc, I_Error, strncasecmp, R_PointToAngle, R_PointOnSegSide, R_RenderMaskedSegRange;

CONST Unit = 65536; Limit = 128; Shadow = 18;
TYPE
  Texels = POINTER TO ARRAY [0..67108863] OF CARDINAL16;
  Artwork = RECORD pixels: Texels; width, height, id, factor: INTEGER END;
  Picture = POINTER TO Artwork;
  NameList = POINTER TO ARRAY [0..65535] OF ADDRESS;
  Bytes = POINTER TO ARRAY [0..1073741823] OF CARDINAL8;
  Columns = POINTER TO ARRAY [0..65535] OF INTEGER;
  WallList = POINTER TO ARRAY [0..255] OF WallSpan;
VAR
  eye: ViewData; w: WallState; g: MaterialState; s: SpriteState; bsp: BspState;
  staged: ARRAY [0..28] OF SpriteFrame;
  count, used, light: INTEGER;
  clipTop, clipBottom: ARRAY [0..1279] OF INTEGER16;

PROCEDURE Max(a, b: INTEGER): INTEGER;
BEGIN IF a > b THEN RETURN a ELSE RETURN b END END Max;
PROCEDURE Min(a, b: INTEGER): INTEGER;
BEGIN IF a < b THEN RETURN a ELSE RETURN b END END Min;

PROCEDURE ["C"] R_InstallSpriteLump(id: INTEGER; index, rot: CARDINAL; flip: INTEGER);
VAR j: INTEGER; image: INTEGER16;
BEGIN
  IF (index >= 29) OR (rot > 8) THEN I_Error("R_InstallSpriteLump: invalid frame or rotation") END;
  count := Max(count, VAL(INTEGER,index)+1);
  image := VAL(INTEGER16, id-g.start^);
  WITH staged[index] DO
    IF (rotate = 0) OR ((rot = 0) AND (rotate = 1)) THEN
      I_Error("R_InitSprites: conflicting rotations")
    END;
    IF rot = 0 THEN
      rotate := 0;
      FOR j := 0 TO 7 DO lumps[j] := image; flips[j] := VAL(CARDINAL8,flip) END
    ELSE
      rotate := 1;
      IF lumps[rot-1] # -1 THEN I_Error("R_InitSprites: duplicate rotation") END;
      lumps[rot-1] := image;
      flips[rot-1] := VAL(CARDINAL8,flip)
    END
  END
END R_InstallSpriteLump;

PROCEDURE ["C"] R_InitSpriteDefs(names: ADDRESS);
VAR list: NameList; name: LumpName; i, j, k, id: INTEGER;
BEGIN
  list := names;
  g.sprites^ := 0;
  WHILE list^[g.sprites^] # NIL DO INC(g.sprites^) END;
  IF g.sprites^ = 0 THEN RETURN END;
  g.defs^ := Z_Malloc(g.sprites^*VAL(INTEGER,SIZE(Sprite)), 1, NIL);
  FOR i := 0 TO g.sprites^-1 DO
    count := 0;
    FOR j := 0 TO 28 DO
      staged[j].rotate := -1;
      FOR k := 0 TO 7 DO staged[j].lumps[k] := -1; staged[j].flips[k] := 255 END
    END;
    FOR j := g.start^ TO g.stop^ DO
      name := LumpAt(VAL(CARDINAL,j));
      IF strncasecmp(name, list^[i], 4) = 0 THEN
        IF s.modified^ # 0 THEN id := W_GetNumForName(name^) ELSE id := j END;
        R_InstallSpriteLump(id, ORD(name^[4])-65, ORD(name^[5])-48, 0);
        IF name^[6] # CHR(0) THEN
          R_InstallSpriteLump(j, ORD(name^[6])-65, ORD(name^[7])-48, 1)
        END
      END
    END;
    g.defs^^[i].count := count;
    IF count > 0 THEN
      g.defs^^[i].frames := Z_Malloc(count*VAL(INTEGER,SIZE(SpriteFrame)),1,NIL);
      FOR j := 0 TO count-1 DO
        FOR k := 0 TO 7 DO
          IF staged[j].lumps[k] = -1 THEN I_Error("R_InitSprites: missing frame or rotation") END
        END;
        g.defs^^[i].frames^[j] := staged[j]
      END
    END
  END
END R_InitSpriteDefs;

PROCEDURE ["C"] R_InitSprites(names: ADDRESS);
VAR i: INTEGER;
BEGIN
  FOR i := 0 TO 1279 DO w.negOne^[i] := -1 END;
  R_InitSpriteDefs(names)
END R_InitSprites;

PROCEDURE ["C"] R_ClearSprites;
BEGIN used := 0; s.next^ := ADR(s.items^[0]) END R_ClearSprites;

PROCEDURE ["C"] R_NewVisSprite(): Visible;
VAR v: Visible;
BEGIN
  IF used = Limit THEN RETURN s.overflow END;
  v := ADR(s.items^[used]); INC(used);
  s.next^ := ADDADR(v,SIZE(Image));
  RETURN v
END R_NewVisSprite;

PROCEDURE ["C"] R_DrawMaskedColumn(pixels: ADDRESS);
VAR p: Bytes; base, y, last, x: INTEGER; draw: DrawFn;
BEGIN
  p := pixels;
  base := w.mid^; x := w.column^;
  WHILE p^[0] # 255 DO
    y := w.top^ + w.scale^*VAL(INTEGER,p^[0]);
    last := y + w.scale^*VAL(INTEGER,p^[1]);
    w.y1^ := Max((y+Unit-1) DIV Unit, w.above^^[x]+1);
    w.y2^ := Min((last-1) DIV Unit, w.below^^[x]-1);
    IF w.y1^ <= w.y2^ THEN
      w.source^ := ADDADR(p,3);
      w.mid^ := base - VAL(INTEGER,p^[0])*Unit;
      draw := eye.column^; draw()
    END;
    p := ADDADR(p,VAL(INTEGER,p^[1])+4)
  END;
  w.mid^ := base
END R_DrawMaskedColumn;

PROCEDURE DrawArt(v: Visible; data: ADDRESS; skin: INTEGER);
VAR img: Picture; dst, colors, translation: Bytes;
    top, bottom, step, frac, x, y, u, row, a, b: INTEGER; c: CARDINAL16;
BEGIN
  img := R_SpriteArt(g.start^+v^.patch,data);
  dst := R_ViewPixels(); colors := v^.colors; translation := s.translation^;
  step := Unit DIV img^.factor; frac := v^.start;
  top := Max(0,(w.top^+Unit-1) DIV Unit);
  bottom := Min(eye.height^-1,(w.top^+w.scale^*(img^.height DIV img^.factor)-1) DIV Unit);
  FOR x := v^.first TO v^.last DO
    u := frac DIV step; INC(frac,v^.step);
    IF (u >= 0) AND (u < img^.width) THEN
      a := Max(top,w.above^^[x]+1); b := Min(bottom,w.below^^[x]-1);
      FOR y := a TO b DO
        row := (v^.origin+(y-eye.cy^)*w.inverse^) DIV step;
        IF (row >= 0) AND (row < img^.height) THEN
          c := img^.pixels^[row*img^.width+u];
          IF c # 65535 THEN
            IF skin # 0 THEN c := translation^[c] END;
            dst^[y*eye.width^+x] := colors^[c]
          END
        END
      END
    END
  END
END DrawArt;

PROCEDURE ["C"] R_DrawVisSprite(v: Visible; first, last: INTEGER);
VAR data: ADDRESS; columns: Columns; frac, skin: INTEGER;
BEGIN
  data := W_CacheLumpNum(g.start^+v^.patch,8);
  columns := ADDADR(data,8);
  w.light^ := v^.colors;
  skin := VAL(INTEGER, CAST(CARDINAL, v^.flags*BITSET32{26,27}) DIV 4000000H);
  IF v^.colors = NIL THEN eye.column^ := eye.fuzz^
  ELSIF skin # 0 THEN
    eye.column^ := eye.translate^;
    s.translation^ := ADDADR(s.ramps^, (skin-1)*256)
  END;
  w.inverse^ := ABS(v^.step);
  IF eye.detail^ # 0 THEN w.inverse^ := w.inverse^ DIV 2 END;
  w.mid^ := v^.origin; w.scale^ := v^.scale;
  w.top^ := eye.cyFrac^ - FixedMul(v^.origin,v^.scale);
  IF (R_ArtScale() > 1) AND (v^.colors # NIL) THEN
    DrawArt(v,data,skin);
    eye.column^ := eye.base^; RETURN
  END;
  frac := v^.start;
  w.column^ := v^.first;
  WHILE w.column^ <= v^.last DO
    R_DrawMaskedColumn(ADDADR(data,columns^[frac DIV Unit]));
    INC(frac,v^.step); INC(w.column^)
  END;
  eye.column^ := eye.base^
END R_DrawVisSprite;

PROCEDURE SelectLight(room: Area);
BEGIN light := Max(0, Min(15, VAL(INTEGER,room^.light) DIV 16 + eye.extra^)) END SelectLight;

PROCEDURE Palette(hidden: BOOLEAN; frame, level: INTEGER): ADDRESS;
BEGIN
  IF hidden THEN RETURN NIL END;
  IF eye.fixed^ # NIL THEN RETURN eye.fixed^ END;
  IF frame MOD Unit >= 32768 THEN RETURN eye.maps^ END;
  RETURN eye.scale^[light,Min(47,level)]
END Palette;

PROCEDURE Place(v: Visible; first, last, id: INTEGER; flip: BOOLEAN; scale, inverse: INTEGER);
BEGIN
  v^.first := Max(0, first); v^.last := Min(eye.width^-1, last);
  v^.patch := id;
  IF eye.detail^ = 0 THEN v^.scale := scale ELSE v^.scale := scale*2 END;
  IF flip THEN v^.step := -inverse; v^.start := g.width^^[id]-1
  ELSE v^.step := inverse; v^.start := 0 END;
  INC(v^.start, v^.step*(v^.first-first))
END Place;

PROCEDURE ["C"] R_ProjectSprite(m: Thing);
VAR x,y,depth,lateral,scale,id,left,first,last,level: INTEGER;
    angle,rot: CARDINAL; f: SpriteFrame; v: Visible;
BEGIN
  x := m^.x-eye.x^; y := m^.y-eye.y^;
  depth := FixedMul(x,eye.cosine^)+FixedMul(y,eye.sine^);
  IF depth < 4*Unit THEN RETURN END;
  lateral := FixedMul(x,eye.sine^)-FixedMul(y,eye.cosine^);
  IF ABS(lateral) > depth*4 THEN RETURN END;
  scale := FixedDiv(eye.projection^,depth);
  f := g.defs^^[m^.sprite].frames^[m^.frame MOD 32768];
  rot := 0;
  IF f.rotate # 0 THEN
    angle := R_PointToAngle(m^.x,m^.y)-m^.angle+90000000H;
    rot := angle DIV 20000000H
  END;
  id := f.lumps[rot];
  left := lateral-g.left^^[id];
  first := (eye.cxFrac^ + FixedMul(left,scale)) DIV Unit;
  last := (eye.cxFrac^ + FixedMul(left+g.width^^[id],scale)) DIV Unit - 1;
  IF (first > eye.width^) OR (last < 0) THEN RETURN END;
  v := R_NewVisSprite();
  Place(v,first,last,id,f.flips[rot] # 0,scale,FixedDiv(Unit,scale));
  v^.flags := m^.flags;
  v^.x := m^.x; v^.y := m^.y; v^.bottom := m^.z;
  v^.top := m^.z + g.top^^[id];
  v^.origin := v^.top-eye.z^;
  scale := scale DIV R_RenderScale();
  IF eye.detail^ = 0 THEN level := scale DIV 4096 ELSE level := scale DIV 2048 END;
  v^.colors := Palette(Shadow IN m^.flags,m^.frame,level)
END R_ProjectSprite;

PROCEDURE ["C"] R_AddSprites(room: Area);
VAR m: Thing;
BEGIN
  IF room^.valid = eye.valid^ THEN RETURN END;
  room^.valid := eye.valid^;
  SelectLight(room);
  m := room^.things;
  WHILE m # NIL DO R_ProjectSprite(m); m := m^.snext END
END R_AddSprites;

PROCEDURE ["C"] R_DrawPSprite(p: Overlay);
VAR f: SpriteFrame; id, left, first, last, cloak: INTEGER; v: Image;
BEGIN
  f := g.defs^^[p^.state^.sprite].frames^[p^.state^.frame MOD 32768];
  id := f.lumps[0];
  left := p^.x - 160*Unit - g.left^^[id];
  first := (eye.cxFrac^ + FixedMul(left, eye.sprite^)) DIV Unit;
  last := (eye.cxFrac^ + FixedMul(left+g.width^^[id], eye.sprite^)) DIV Unit - 1;
  IF (first > eye.width^) OR (last < 0) THEN RETURN END;
  Place(ADR(v),first,last,id,f.flips[0] # 0,eye.sprite^,eye.inverse^);
  v.flags := BITSET32{};
  v.origin := 100*Unit + Unit DIV 2 - p^.y + g.top^^[id];
  cloak := eye.viewer^^.powers[2];
  v.colors := Palette((cloak > 128) OR (cloak MOD 16 >= 8),p^.state^.frame,47);
  R_DrawVisSprite(ADR(v),v.first,v.last)
END R_DrawPSprite;

PROCEDURE ["C"] R_DrawPlayerSprites;
VAR viewer: View; area: POINTER TO Area; i: INTEGER;
BEGIN
  viewer := eye.viewer^;
  area := viewer^.owner^.subsector;
  SelectLight(area^);
  w.below^ := eye.heights; w.above^ := w.negOne;
  FOR i := 0 TO 1 DO
    IF viewer^.weapons[i].state # NIL THEN R_DrawPSprite(ADR(viewer^.weapons[i])) END
  END
END R_DrawPlayerSprites;

(* Insert each image after all images of equal scale. *)
PROCEDURE ["C"] R_SortVisSprites;
VAR head, v, prev, next: Visible; i: INTEGER;
BEGIN
  head := s.head;
  head^.next := head; head^.prev := head;
  FOR i := 0 TO used-1 DO
    v := ADR(s.items^[i]);
    prev := head^.prev;
    WHILE (prev # head) AND (prev^.scale > v^.scale) DO prev := prev^.prev END;
    next := prev^.next;
    v^.prev := prev; v^.next := next;
    prev^.next := v; next^.prev := v
  END
END R_SortVisSprites;

PROCEDURE WallCount(): INTEGER;
BEGIN
  RETURN VAL(INTEGER, (CAST(size_t,bsp.draw^) - CAST(size_t,bsp.storage))
                      DIV VAL(size_t,SIZE(WallSpan)))
END WallCount;

PROCEDURE ["C"] R_DrawSprite(v: Visible);
VAR walls: WallList; d: DrawSeg; i, x, first, last: INTEGER; below, above: BOOLEAN;
BEGIN
  FOR x := v^.first TO v^.last DO clipBottom[x] := -2; clipTop[x] := -2 END;
  walls := bsp.storage;
  FOR i := WallCount()-1 TO 0 BY -1 DO
    d := ADR(walls^[i]);
    first := Max(d^.first,v^.first); last := Min(d^.last,v^.last);
    IF (first <= last) AND ((d^.mask # BITSET32{}) OR (d^.columns # NIL)) THEN
      IF (Max(d^.scale,d^.finalScale) < v^.scale) OR
          ((Min(d^.scale,d^.finalScale) < v^.scale) AND (R_PointOnSegSide(v^.x,v^.y,d^.line) = 0)) THEN
        IF d^.columns # NIL THEN R_RenderMaskedSegRange(d, first, last) END
      ELSE
        below := (0 IN d^.mask) AND (v^.bottom < d^.bottom);
        above := (1 IN d^.mask) AND (v^.top > d^.top);
        FOR x := first TO last DO
          IF below AND (clipBottom[x] = -2) THEN clipBottom[x] := d^.below^[x] END;
          IF above AND (clipTop[x] = -2) THEN clipTop[x] := d^.above^[x] END
        END
      END
    END
  END;
  FOR x := v^.first TO v^.last DO
    IF clipBottom[x] = -2 THEN clipBottom[x] := VAL(INTEGER16,eye.height^) END;
    IF clipTop[x] = -2 THEN clipTop[x] := -1 END
  END;
  w.below^ := ADR(clipBottom); w.above^ := ADR(clipTop);
  R_DrawVisSprite(v,v^.first,v^.last)
END R_DrawSprite;

PROCEDURE ["C"] R_DrawMasked;
VAR v: Visible; walls: WallList; i: INTEGER; d: DrawSeg;
BEGIN
  R_SortVisSprites;
  v := s.head^.next;
  WHILE v # s.head DO R_DrawSprite(v); v := v^.next END;
  walls := bsp.storage;
  FOR i := WallCount()-1 TO 0 BY -1 DO
    d := ADR(walls^[i]);
    IF d^.columns # NIL THEN R_RenderMaskedSegRange(d,d^.first,d^.last) END
  END;
  IF eye.offset^ = 0 THEN R_DrawPlayerSprites END
END R_DrawMasked;

BEGIN BindView(eye); BindWalls(w); BindMaterials(g); BindSprites(s); BindBsp(bsp)
END Sprites.
