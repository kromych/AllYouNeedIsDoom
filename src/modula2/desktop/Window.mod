(* SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Window;
FROM SYSTEM IMPORT ADDRESS, ADR, REAL64;
FROM Raylib IMPORT R_ConfigureView, R_CycleScale, R_PresentView,
  Display, DisplayState, Texture, Image, Rect, Event, Delta,
  doomgeneric_Create, doomgeneric_Tick, I_Quit, I_AtExit, D_GrabMouseCallback,
  D_PostEvent, M_CheckParm, strdup, free, exit, GetWorkingDirectory,
  GetApplicationDirectory, D_SetGameDirectory, ChangeDirectory, SetConfigFlags,
  InitWindow, IsWindowReady, SetExitKey,
  CloseWindow, WindowShouldClose, IsWindowFocused, GetScreenWidth, GetScreenHeight,
  GetRenderWidth, GetRenderHeight, GetTime, WaitTime, BeginDrawing, EndDrawing,
  rlClearToBlack, rlLoadImageTexture, rlRefreshTexture, rlDrawImageTexture,
  rlGetMouseWheelMove, rlReleaseTexture, rlDrawRenderBatchActive, rlReadScreenPixels, rlImageColors,
  UnloadImageColors, SaveFileData, IsKeyDown, IsMouseButtonDown, rlGetMouseDelta, PendingTurn,
  DisableCursor, EnableCursor, M_MenuPreference, I_UpdateSound, ST_GodMode,
  R_GetRenderPreference, R_GetArtPreference, R_GetFilterPreference,
  DoomPreferencesPath, DoomTempPath, DoomReplaceFile, fopen, fread, fwrite,
  fclose, remove, strlen, DoomFormatInt;

VAR
  display: Display;
  source: Image;
  texture: Texture;
  rgba: ARRAY [0..1023999] OF CARDINAL;
  scroll, turn: SHORTREAL;
  posted: INTEGER;
  held: ARRAY [0..346] OF BOOLEAN;
  sent: ARRAY [0..346] OF CARDINAL8;
  testing, timed, captured, polling, finished, cycleTest: BOOLEAN;
  clock: LONGCARD;
  frames, changes: INTEGER;
  labels: ARRAY [0..17] OF ARRAY [0..23] OF CHAR;
  prefs: ARRAY [0..17] OF INTEGER;
  config: ADDRESS;
  letter: INTEGER;
  sources: ARRAY [0..255] OF INTEGER;
  helpTest, cheatTest: BOOLEAN;

PROCEDURE ["C"] DesktopInputText(): INTEGER;
BEGIN RETURN letter END DesktopInputText;

PROCEDURE ["C"] DesktopPreference(i, fallback: INTEGER): INTEGER;
BEGIN
  IF (i >= 0) AND (i < 18) THEN RETURN prefs[i] END;
  RETURN fallback
END DesktopPreference;

PROCEDURE Valid(i, n: INTEGER): BOOLEAN;
BEGIN
  CASE i OF
    0,1: RETURN (n = 1) OR (n = 2) OR (n = 4) OR ((i = 1) AND (n = 8))
  | 2,7,8,17: RETURN n <= 1
  | 3,4: RETURN n <= 15
  | 5: RETURN n <= 9
  | 6: RETURN (n >= 3) AND (n <= 11)
  | 9: RETURN n <= 4
  ELSE RETURN ((n >= 32) AND (n <= 96)) OR ((n >= 340) AND (n <= 346))
  END
END Valid;

PROCEDURE Parse(VAR data: ARRAY OF CHAR; start, stop: INTEGER);
VAR i, j, n, value: INTEGER;
BEGIN
  IF (stop > start) AND (data[stop-1] = CHR(13)) THEN DEC(stop) END;
  FOR i := 0 TO 17 DO
    n := VAL(INTEGER,strlen(ADR(labels[i])));
    IF (stop > start+n) AND (stop <= start+n+3) THEN
      j := start;
      WHILE (j < start+n) AND (data[j] = labels[i][j-start]) DO INC(j) END;
      IF j = start+n THEN
        value := 0;
        WHILE j < stop DO
          IF (data[j] < "0") OR (data[j] > "9") THEN RETURN END;
          value := value*10+VAL(INTEGER,ORD(data[j]))-48; INC(j)
        END;
        IF Valid(i,value) THEN prefs[i] := value END;
        RETURN
      END
    END
  END
END Parse;

(* Shared desktop settings. Bindings contain raylib keyboard codes. *)
PROCEDURE Restore;
VAR data: ARRAY [0..4095] OF CHAR;
    setting: POINTER TO INTEGER;
    f: ADDRESS; n, status, start, i: INTEGER;
BEGIN
  letter := -1;
  labels[0] := "render_scale="; labels[1] := "art_scale="; labels[2] := "mmpx=";
  labels[3] := "music_volume="; labels[4] := "sfx_volume="; labels[5] := "mouse_sensitivity=";
  labels[6] := "screenblocks="; labels[7] := "detaillevel=";
  labels[8] := "show_messages="; labels[9] := "usegamma=";
  labels[10] := "key_forward="; labels[11] := "key_backward="; labels[12] := "key_left=";
  labels[13] := "key_right="; labels[14] := "key_use="; labels[15] := "key_fire=";
  labels[16] := "key_run="; labels[17] := "always_run=";
  prefs[0] := 4; prefs[1] := 8; prefs[2] := 0;
  prefs[3] := 8; prefs[4] := 8; prefs[5] := 5; prefs[6] := 10;
  prefs[7] := 0; prefs[8] := 1; prefs[9] := 0;
  prefs[10] := 87; prefs[11] := 83; prefs[12] := 65; prefs[13] := 68;
  prefs[14] := 69; prefs[15] := 341; prefs[16] := 340; prefs[17] := 0;
  IF (testing OR timed) AND (M_CheckParm("-test-prefs") = 0) THEN RETURN END;
  config := DoomPreferencesPath();
  IF config = NIL THEN RETURN END;
  f := fopen(config,"rb"); IF f = NIL THEN RETURN END;
  n := VAL(INTEGER,fread(ADR(data),1,4096,f)); status := fclose(f);
  IF n = 4096 THEN config := NIL; RETURN END;
  start := 0;
  FOR i := 0 TO n DO
    IF (i = n) OR (data[i] = CHR(10)) THEN
      Parse(data,start,i); start := i+1
    END
  END;
  FOR i := 3 TO 9 DO setting := M_MenuPreference(i); setting^ := prefs[i] END
END Restore;

PROCEDURE ["C"] DesktopRemember;
VAR number: ARRAY [0..15] OF CHAR;
    setting: POINTER TO INTEGER;
    tmp, f: ADDRESS; i, status: INTEGER; n, size: LONGCARD; ok: BOOLEAN;
BEGIN
  IF config = NIL THEN RETURN END;
  IF R_GetRenderPreference() # 0 THEN
    prefs[0] := R_GetRenderPreference();
    prefs[1] := R_GetArtPreference();
    prefs[2] := R_GetFilterPreference()
  END;
  FOR i := 3 TO 9 DO setting := M_MenuPreference(i); prefs[i] := setting^ END;
  tmp := DoomTempPath(config); IF tmp = NIL THEN RETURN END;
  f := fopen(tmp,"wb");
  IF f # NIL THEN
    ok := TRUE;
    FOR i := 0 TO 17 DO
      DoomFormatInt(ADR(number),16,"%i",prefs[i]);
      n := strlen(ADR(number)); number[n] := CHR(10); INC(n);
      size := strlen(ADR(labels[i]));
      IF (fwrite(ADR(labels[i]),1,size,f) # size) OR (fwrite(ADR(number),1,n,f) # n) THEN
        ok := FALSE
      END
    END;
    status := fclose(f);
    IF ok AND (status = 0) THEN status := DoomReplaceFile(tmp,config) END;
    IF (NOT ok) OR (status # 0) THEN status := remove(tmp) END
  END;
  free(tmp)
END DesktopRemember;

PROCEDURE Simulated(i: INTEGER): BOOLEAN;
VAR t: INTEGER;
BEGIN
  IF helpTest THEN RETURN (i = 290) AND (frames >= 55) AND (frames < 60) END;
  IF cheatTest THEN
    t := frames-55;
    IF (t < 0) OR (t >= 30) OR (t MOD 6 >= 2) THEN RETURN FALSE END;
    CASE t DIV 6 OF
      0: RETURN i = 73 | 3: RETURN i = 81
    ELSE RETURN i = 68 END
  END;
  RETURN ((i = 87) AND (frames >= 55) AND (frames < 73)) OR
         ((i = 341) AND (frames >= 65) AND (frames < 101)) OR
         (cycleTest AND (((i = 300) AND (frames >= 75) AND (frames < 80)) OR
         ((i = 301) AND (((frames >= 85) AND (frames < 90)) OR
                         ((frames >= 95) AND (frames < 100))))))
END Simulated;



PROCEDURE ["C"] DesktopSmoke(): INTEGER;
BEGIN RETURN ORD(testing) END DesktopSmoke;

PROCEDURE ["C"] DG_Init;
VAR cwd: ADDRESS; i, status: INTEGER;
BEGIN
  D_SetGameDirectory(GetApplicationDirectory());
  DisplayState(display);
  FOR i := 0 TO 255999 DO display.output^[i] := 0 END;
  source.data := ADR(rgba); source.width := 640; source.height := 400;
  testing := M_CheckParm("-smoke") # 0;
  timed := M_CheckParm("-window-test") # 0;
  helpTest := testing AND (M_CheckParm("-test-help") # 0);
  cheatTest := testing AND (M_CheckParm("-test-cheats") # 0);
  Restore;
  IF R_ConfigureView() # 0 THEN source.width := 1280; source.height := 800 END;
  source.levels := 1; source.format := 7;
  clock := 35000;
  cycleTest := testing AND (M_CheckParm("-cycle-scales") # 0);
  IF testing THEN RETURN END;
  cwd := strdup(GetWorkingDirectory());
  IF timed THEN SetConfigFlags(2084H) ELSE SetConfigFlags(2004H) END;
  InitWindow(960, 720, "All You Need Is Doom");
  status := ChangeDirectory(cwd); free(cwd);
  IF NOT IsWindowReady() THEN exit(1) END;
  SetExitKey(0);
  rlLoadImageTexture(texture,source);
  IF texture.id = 0 THEN exit(1) END
END DG_Init;

(* Leave the application title in place when the engine identifies the IWAD. *)
PROCEDURE ["C"] DG_SetWindowTitle(name: ADDRESS);
BEGIN END DG_SetWindowTitle;

PROCEDURE ["C"] DG_GetTicksMs(): CARDINAL;
BEGIN
  IF testing THEN RETURN VAL(CARDINAL,(clock+34) DIV 35) END;
  RETURN 1000 + VAL(CARDINAL,TRUNC(GetTime()*1000.0))
END DG_GetTicksMs;

PROCEDURE ["C"] DG_SleepMs(ms: CARDINAL);
BEGIN
  IF testing THEN INC(clock,VAL(LONGCARD,ms)*35)
  ELSE WaitTime(VAL(REAL64,ms)/1000.0) END
END DG_SleepMs;

PROCEDURE Mouse;
VAR active: BOOLEAN; e: Event; d: Delta;
BEGIN
  active := IsWindowFocused() AND (D_GrabMouseCallback() # 0);
  IF active # captured THEN
    IF active THEN DisableCursor ELSE EnableCursor END;
    captured := active; scroll := 0.0; turn := 0.0; posted := 0;
    e := Event{2,0,0,0,0}; D_PostEvent(e)
  ELSIF active THEN
    rlGetMouseDelta(d); turn := turn+d.x;
    rlGetMouseWheelMove(d); scroll := scroll+d.y
  END
END Mouse;

(* The game keeps the last movement it was sent and clears it on use.
   Send the unused movement again, or an event without any would erase it.
   An open menu would take the buttons for a choice. *)
PROCEDURE PostMouse;
VAR e, pulse: Event;
BEGIN
  IF NOT captured OR (D_GrabMouseCallback() = 0) THEN RETURN END;
  e := Event{2,0,0,0,0};
  IF IsMouseButtonDown(0) THEN INC(e.buttons) END;
  IF IsMouseButtonDown(1) THEN INC(e.buttons,2) END;
  IF (scroll >= 1.0) OR (scroll <= -1.0) THEN
    pulse := e;
    IF scroll > 0.0 THEN INC(pulse.buttons,8) ELSE INC(pulse.buttons,16) END;
    D_PostEvent(pulse); scroll := 0.0
  END;
  IF PendingTurn() = 0 THEN turn := turn-VAL(SHORTREAL,posted) END;
  posted := VAL(INTEGER,TRUNC(turn)); e.dx := posted;
  D_PostEvent(e)
END PostMouse;

(* The melt draws frames without asking for input. *)
PROCEDURE ["C"] DG_DropMouse;
BEGIN turn := 0.0; posted := 0; scroll := 0.0 END DG_DropMouse;

PROCEDURE Capture(p: ADDRESS; count: INTEGER; name: ARRAY OF CHAR);
BEGIN
  IF NOT SaveFileData(name,p,count) THEN exit(2) END;
  UnloadImageColors(p)
END Capture;

PROCEDURE ["C"] DG_DrawFrame;
VAR i, rw, rh: INTEGER; p: CARDINAL; src, dst: Rect; w, h, unit: SHORTREAL;
BEGIN
  INC(frames);
  IF testing THEN INC(clock,1000); IF frames # 120 THEN RETURN END END;
  IF source.width = 1280 THEN R_PresentView(ADR(rgba))
  ELSE
    FOR i := 0 TO 255999 DO
      p := display.output^[i];
      rgba[i] := 0FF000000H + (p MOD 256)*65536 + (p DIV 256 MOD 256)*256 + p DIV 65536 MOD 256
    END
  END;
  IF testing THEN Capture(rlImageColors(source),source.width*source.height*4,"video.rgba"); RETURN END;
  rlRefreshTexture(texture,ADR(rgba));
  w := VAL(SHORTREAL,GetScreenWidth()); h := VAL(SHORTREAL,GetScreenHeight());
  IF w*3.0 < h*4.0 THEN unit := w/4.0 ELSE unit := h/3.0 END;
  src.x := 0.0; src.y := 0.0; src.w := VAL(SHORTREAL,source.width); src.h := VAL(SHORTREAL,source.height);
  dst.w := 4.0*unit; dst.h := 3.0*unit;
  dst.x := (w-dst.w)/2.0; dst.y := (h-dst.h)/2.0;
  BeginDrawing; rlClearToBlack; rlDrawImageTexture(texture,src,dst);
  IF timed AND (frames = 120) THEN
    rlDrawRenderBatchActive;
    rw := GetRenderWidth(); rh := GetRenderHeight();
    Capture(rlReadScreenPixels(rw,rh),rw*rh*4,"window.rgba")
  END;
  EndDrawing; I_UpdateSound; IF NOT timed THEN Mouse END
END DG_DrawFrame;

PROCEDURE KeyCode(k: INTEGER): INTEGER;
BEGIN
  IF testing OR (D_GrabMouseCallback() # 0) THEN
    IF k = prefs[10] THEN RETURN 173 ELSIF k = prefs[11] THEN RETURN 175
    ELSIF k = prefs[12] THEN RETURN 160 ELSIF k = prefs[13] THEN RETURN 161
    ELSIF k = prefs[14] THEN RETURN 162 ELSIF k = prefs[15] THEN RETURN 163
    ELSIF k = prefs[16] THEN RETURN 182 ELSIF k = 32 THEN RETURN 162 END
  END;
  CASE k OF
    256: RETURN 27 | 257: RETURN 13 | 258: RETURN 9 | 259: RETURN 127
  | 262: RETURN 174 | 263: RETURN 172 | 264: RETURN 175 | 265: RETURN 173
  | 284: RETURN 255 | 290..299: RETURN k-103 | 300,301: RETURN k-85
  | 340,344: RETURN 182 | 341,345: RETURN 163 | 342,346: RETURN 184
  ELSE END;
  IF (k >= 65) AND (k <= 90) THEN RETURN k + 32 END;
  IF k < 128 THEN RETURN k END;
  RETURN 0
END KeyCode;

PROCEDURE ["C"] DG_GetKey(VAR pressed: INTEGER; VAR key: CARDINAL8): INTEGER;
VAR i, code: INTEGER; active: BOOLEAN;
BEGIN
  (* The mouse goes first, as a key can open the menu. A release ends the poll. *)
  IF NOT polling THEN PostMouse END;
  polling := FALSE;
  FOR i := 32 TO 346 DO
    IF testing THEN active := Simulated(i)
    ELSE active := IsWindowFocused() AND IsKeyDown(i) END;
    IF active # held[i] THEN
      held[i] := active;
      IF i = 268 THEN
        IF active AND (D_GrabMouseCallback() # 0) THEN prefs[17] := 1-prefs[17] END
      ELSIF (source.width = 1280) AND ((i = 300) OR (i = 301)) THEN
        IF active THEN R_CycleScale(i) END
      ELSIF active THEN sent[i] := VAL(CARDINAL8,KeyCode(i)) END;
      IF sent[i] # 0 THEN
        code := sent[i];
        IF active THEN INC(sources[code]) ELSE DEC(sources[code]) END;
        IF sources[code] = VAL(INTEGER,ORD(active)) THEN
          IF (i >= 65) AND (i <= 90) THEN letter := i+32 ELSE letter := -1 END;
          pressed := ORD(active); key := sent[i]; INC(changes); polling := active; RETURN 1
        END
      END
    END
  END;
  RETURN 0
END DG_GetKey;

PROCEDURE Finish;
BEGIN finished := TRUE END Finish;

PROCEDURE ["C"] main(argc: INTEGER; argv: ADDRESS): INTEGER;
BEGIN
  doomgeneric_Create(argc,argv);
  I_AtExit(Finish,0); I_AtExit(DesktopRemember,0);
  LOOP
    IF finished THEN EXIT END;
    IF testing THEN
      IF frames >= 120 THEN
        DesktopRemember;
        IF cheatTest AND (ST_GodMode() = 0) THEN RETURN 4 END;
        IF helpTest THEN RETURN 3*ORD(changes # 2) END;
        IF cheatTest THEN RETURN 3*ORD(changes # 10) END;
        IF changes = 4 THEN RETURN 0 ELSE RETURN 3 END
      END
    ELSIF WindowShouldClose() OR (timed AND (frames >= 120)) THEN
      I_Quit; EXIT
    END;
    doomgeneric_Tick
  END;
  IF NOT testing THEN rlReleaseTexture(texture); CloseWindow END;
  RETURN 0
END main;
END Window.
