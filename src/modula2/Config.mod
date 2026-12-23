(* Copyright (C) 1993-1996 Id Software, Inc., 1993-2008 Raven Software,
   2005-2014 Simon Howard. SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Config;
FROM SYSTEM IMPORT ADDRESS, ADR, ADDADR;
FROM ConfigIO IMPORT Directory, ConfigDirectory, DoomPreferencesPath, DoomSaveDirectory, strcmp, atof, DoomScanInt,
  M_StringDuplicate, I_Error, malloc, printf, M_MakeDirectory,
  M_CheckParmWithArgs, Argument, DoomJoin, DoomPathSeparator;
TYPE
  Kind = (Number, Text, Key, Float);
  Entry = RECORD
    name: ARRAY [0..31] OF CHAR;
    kind: Kind;
    location: ADDRESS
  END;
  Setting = POINTER TO Entry;
  Codes = ARRAY [0..127] OF INTEGER;
  Prefix = POINTER TO ARRAY [0..1] OF CHAR;
VAR
  settings: ARRAY [0..194] OF Entry;
  used: INTEGER;
  scan: Codes;
  config: Directory;
  mainName, extraName, mainFile, extraFile: ADDRESS;

PROCEDURE Add(kind: Kind; names: ARRAY OF CHAR);
VAR i, j: INTEGER;
BEGIN
  i := 0;
  WHILE (i <= VAL(INTEGER,HIGH(names))) AND (names[i] # 0C) DO
    j := 0;
    WHILE (i <= VAL(INTEGER,HIGH(names))) AND (names[i] # 0C) AND (names[i] # " ") DO
      settings[used].name[j] := names[i]; INC(i); INC(j)
    END;
    settings[used].kind := kind;
    INC(used);
    IF (i > VAL(INTEGER,HIGH(names))) OR (names[i] = 0C) THEN RETURN END;
    INC(i)
  END
END Add;

PROCEDURE Lookup(name: ADDRESS): Setting;
VAR i: INTEGER;
BEGIN
  FOR i := 0 TO used-1 DO
    IF strcmp(ADR(settings[i].name),name) = 0 THEN RETURN ADR(settings[i]) END
  END;
  I_Error("Unknown configuration variable: '%s'",name);
  RETURN NIL
END Lookup;

PROCEDURE ["C"] M_BindVariable(name, location: ADDRESS);
VAR v: Setting;
BEGIN v := Lookup(name); v^.location := location END M_BindVariable;

PROCEDURE ["C"] M_SetVariable(name, value: ADDRESS): INTEGER;
VAR v: Setting; s: Prefix; p: POINTER TO INTEGER; f: POINTER TO SHORTREAL;
    t: POINTER TO ADDRESS; n, rc: INTEGER;
BEGIN
  v := Lookup(name);
  IF v^.location = NIL THEN RETURN 0 END;
  CASE v^.kind OF
    Text: t := v^.location; t^ := M_StringDuplicate(value)
  | Float: f := v^.location; f^ := VAL(SHORTREAL,atof(value))
  | Number, Key:
      p := v^.location; s := value; n := 0;
      IF (s^[0] = "0") AND (s^[1] = "x") THEN rc := DoomScanInt(ADDADR(value,2),"%x",n)
      ELSE rc := DoomScanInt(value,"%i",n) END;
      IF v^.kind = Key THEN
        IF (n >= 0) AND (n < 128) THEN n := scan[n] ELSE n := 0 END
      END;
      p^ := n
  END;
  RETURN 1
END M_SetVariable;

PROCEDURE ["C"] M_GetIntVariable(name: ADDRESS): INTEGER;
VAR v: Setting; p: POINTER TO INTEGER;
BEGIN
  v := Lookup(name);
  IF (v^.kind # Number) OR (v^.location = NIL) THEN RETURN 0 END;
  p := v^.location; RETURN p^
END M_GetIntVariable;

PROCEDURE ["C"] M_GetStrVariable(name: ADDRESS): ADDRESS;
VAR v: Setting; p: POINTER TO ADDRESS;
BEGIN
  v := Lookup(name);
  IF (v^.kind # Text) OR (v^.location = NIL) THEN RETURN NIL END;
  p := v^.location; RETURN p^
END M_GetStrVariable;

PROCEDURE ["C"] M_GetFloatVariable(name: ADDRESS): SHORTREAL;
VAR v: Setting; p: POINTER TO SHORTREAL;
BEGIN
  v := Lookup(name);
  IF (v^.kind # Float) OR (v^.location = NIL) THEN RETURN 0.0 END;
  p := v^.location; RETURN p^
END M_GetFloatVariable;

PROCEDURE ["C"] M_SetConfigFilenames(main, extra: ADDRESS);
BEGIN mainName := main; extraName := extra END M_SetConfigFilenames;

(* The pinned build selects paths but disables config file I/O. *)
PROCEDURE ["C"] M_SaveDefaults;
BEGIN END M_SaveDefaults;
PROCEDURE ["C"] M_SaveDefaultsAlternate(main, extra: ADDRESS);
BEGIN END M_SaveDefaultsAlternate;

PROCEDURE Path(name: ADDRESS): ADDRESS;
VAR parts: ARRAY [0..1] OF ADDRESS;
BEGIN
  parts[0] := config^; parts[1] := name;
  RETURN DoomJoin(ADR(parts),2)
END Path;

PROCEDURE ["C"] M_LoadDefaults;
VAR pos, rc: INTEGER; prefs: ADDRESS;
BEGIN
  prefs := DoomPreferencesPath();
  IF prefs # NIL THEN rc := printf("Preferences in %s%c",prefs,VAL(INTEGER,10)); RETURN END;
  pos := M_CheckParmWithArgs("-config",1);
  IF pos > 0 THEN
    mainFile := Argument(pos+1);
    rc := printf("%cdefault file: %s%c",VAL(INTEGER,9),mainFile,VAL(INTEGER,10))
  ELSE mainFile := Path(mainName) END;
  rc := printf("saving config in %s%c",mainFile,VAL(INTEGER,10));
  pos := M_CheckParmWithArgs("-extraconfig",1);
  IF pos > 0 THEN
    extraFile := Argument(pos+1);
    rc := printf("        extra configuration file: %s%c",extraFile,VAL(INTEGER,10))
  ELSE extraFile := Path(extraName) END
END M_LoadDefaults;

PROCEDURE ["C"] M_SetConfigDir(dir: ADDRESS);
VAR s: Prefix; rc: INTEGER;
BEGIN
  IF dir = NIL THEN
    s := malloc(2); s^[0] := "."; s^[1] := 0C
  ELSE s := dir END;
  config^ := s;
  IF DoomPreferencesPath() # NIL THEN RETURN END;
  IF s^[0] # 0C THEN rc := printf("Using %s for configuration and saves%c",s,VAL(INTEGER,10)) END;
  M_MakeDirectory(s)
END M_SetConfigDir;

PROCEDURE ["C"] M_GetSaveGameDir(iwad: ADDRESS): ADDRESS;
VAR parts: ARRAY [0..2] OF ADDRESS; sep: ARRAY [0..1] OF CHAR;
    name: ARRAY [0..31] OF CHAR; limit: POINTER TO INTEGER; v: Setting;
    tail: ARRAY [0..11] OF CHAR; s: Prefix; path: ADDRESS; rc: INTEGER;
BEGIN
  path := DoomSaveDirectory(iwad);
  IF path # NIL THEN
    name := "vanilla_savegame_limit";
    v := Lookup(ADR(name)); limit := v^.location;
    IF limit # NIL THEN limit^ := M_CheckParmWithArgs("-vanilla-save-limit",0) END;
    RETURN path
  END;
  s := config^;
  IF s^[0] = 0C THEN RETURN M_StringDuplicate(s) END;
  sep[0] := CHR(DoomPathSeparator()); sep[1] := 0C;
  tail := ".savegame/";
  parts[0] := s; parts[1] := ADR(sep); parts[2] := ADR(tail);
  path := DoomJoin(ADR(parts),3);
  M_MakeDirectory(path);
  rc := printf("Using %s for savegames%c",path,VAL(INTEGER,10));
  RETURN path
END M_GetSaveGameDir;

BEGIN
  config := ConfigDirectory();
  scan := Codes{
    0,27,49,50,51,52,53,54,55,56,57,48,45,61,127,9,
    113,119,101,114,116,121,117,105,111,112,91,93,13,09DH,97,115,
    100,102,103,104,106,107,108,59,39,96,0B6H,92,122,120,99,118,
    98,110,109,44,46,47,0B6H,42,0B8H,32,0BAH,0BBH,0BCH,0BDH,0BEH,0BFH,
    0C0H,0C1H,0C2H,0C3H,0C4H,0FFH,0C6H,0C7H,0ADH,0C9H,45,0ACH,53,0AEH,43,0CFH,
    0AFH,0D1H,0D2H,0D3H,0,0,0,0D7H,0D8H,0,0,0,0,0,0,0,
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0D9H,0
  };
  Add(Number,"mouse_sensitivity sfx_volume music_volume show_talk voice_volume show_messages");
  Add(Number,"use_mouse mouseb_fire mouseb_strafe mouseb_forward mouseb_jump use_joystick");
  Add(Number,"joyb_fire joyb_strafe joyb_use joyb_speed joyb_jump screenblocks screensize detaillevel");
  Add(Number,"snd_channels snd_musicdevice snd_sfxdevice snd_sbport snd_sbirq snd_sbdma snd_mport");
  Add(Number,"usegamma messageson comport graphical_startup autoadjust_video_settings fullscreen");
  Add(Number,"aspect_ratio_correct startup_delay screen_width screen_height screen_bpp grabmouse novert");
  Add(Number,"mouse_threshold snd_samplerate snd_cachesize snd_maxslicetime_ms show_endoom png_screenshots");
  Add(Number,"vanilla_savegame_limit vanilla_demo_limit vanilla_keyboard_mapping joystick_index");
  Add(Number,"joystick_x_axis joystick_x_invert joystick_y_axis joystick_y_invert joystick_strafe_axis joystick_strafe_invert");
  Add(Number,"joystick_physical_button0 joystick_physical_button1 joystick_physical_button2 joystick_physical_button3");
  Add(Number,"joystick_physical_button4 joystick_physical_button5 joystick_physical_button6 joystick_physical_button7");
  Add(Number,"joystick_physical_button8 joystick_physical_button9 joyb_strafeleft joyb_straferight joyb_menu_activate");
  Add(Number,"joyb_prevweapon joyb_nextweapon mouseb_strafeleft mouseb_straferight mouseb_use mouseb_backward");
  Add(Number,"mouseb_prevweapon mouseb_nextweapon dclick_use opl_io_port");
  Add(Text,"savedir back_flat nickname chatmacro0 chatmacro1 chatmacro2 chatmacro3 chatmacro4");
  Add(Text,"chatmacro5 chatmacro6 chatmacro7 chatmacro8 chatmacro9 snd_musiccmd video_driver window_position");
  Add(Float,"mouse_acceleration");
  Add(Key,"key_right key_left key_up key_down key_strafeleft key_straferight key_useHealth key_jump");
  Add(Key,"key_flyup key_flydown key_flycenter key_lookup key_lookdown key_lookcenter key_invquery key_mission");
  Add(Key,"key_invPop key_invKey key_invHome key_invEnd key_invleft key_invright key_invLeft key_invRight");
  Add(Key,"key_useartifact key_invUse key_invDrop key_lookUp key_lookDown key_fire key_use key_strafe key_speed");
  Add(Key,"key_pause key_menu_activate key_menu_up key_menu_down key_menu_left key_menu_right key_menu_back");
  Add(Key,"key_menu_forward key_menu_confirm key_menu_abort key_menu_help key_menu_save key_menu_load");
  Add(Key,"key_menu_volume key_menu_detail key_menu_qsave key_menu_endgame key_menu_messages key_menu_qload");
  Add(Key,"key_menu_quit key_menu_gamma key_spy key_menu_incscreen key_menu_decscreen key_menu_screenshot");
  Add(Key,"key_map_toggle key_map_north key_map_south key_map_east key_map_west key_map_zoomin key_map_zoomout");
  Add(Key,"key_map_maxzoom key_map_follow key_map_grid key_map_mark key_map_clearmark");
  Add(Key,"key_weapon1 key_weapon2 key_weapon3 key_weapon4 key_weapon5 key_weapon6 key_weapon7 key_weapon8");
  Add(Key,"key_prevweapon key_nextweapon key_arti_all key_arti_health key_arti_poisonbag key_arti_blastradius");
  Add(Key,"key_arti_teleport key_arti_teleportother key_arti_egg key_arti_invulnerability key_message_refresh");
  Add(Key,"key_demo_quit key_multi_msg key_multi_msgplayer1 key_multi_msgplayer2 key_multi_msgplayer3");
  Add(Key,"key_multi_msgplayer4 key_multi_msgplayer5 key_multi_msgplayer6 key_multi_msgplayer7 key_multi_msgplayer8")
END Config.
