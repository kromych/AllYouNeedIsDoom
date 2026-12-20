(* Copyright (C) 1993-1996 Id Software, Inc., 1993-2008 Raven Software,
   2005-2014 Simon Howard. SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Controls;
FROM SYSTEM IMPORT ADR;
FROM ControlIO IMPORT Keys, DoomDesktop, ControlAddresses, M_BindVariable;
CONST
  Up = 0ADH; Down = 0AFH; Left = 0ACH; Right = 0AEH;
  Enter = 13; Backspace = 127; PageUp = 0C9H; PageDown = 0D1H;
  Insert = 0D2H; Delete = 0D3H; Home = 0C7H; End = 0CFH;
VAR k: Keys;

PROCEDURE ["C"] M_ApplyPlatformDefaults;
BEGIN
  IF DoomDesktop() # 0 THEN k^.mousePrev^ := 3; k^.mouseNext^ := 4 END
END M_ApplyPlatformDefaults;

PROCEDURE ["C"] M_BindBaseControls;
BEGIN
  M_BindVariable("key_right",k^.right);
  M_BindVariable("key_left",k^.left);
  M_BindVariable("key_up",k^.up);
  M_BindVariable("key_down",k^.down);
  M_BindVariable("key_strafeleft",k^.strafeLeft);
  M_BindVariable("key_straferight",k^.strafeRight);
  M_BindVariable("key_fire",k^.fire);
  M_BindVariable("key_use",k^.use);
  M_BindVariable("key_strafe",k^.strafe);
  M_BindVariable("key_speed",k^.speed);
  M_BindVariable("mouseb_fire",k^.mouseFire);
  M_BindVariable("mouseb_strafe",k^.mouseStrafe);
  M_BindVariable("mouseb_forward",k^.mouseForward);
  M_BindVariable("joyb_fire",k^.joyFire);
  M_BindVariable("joyb_strafe",k^.joyStrafe);
  M_BindVariable("joyb_use",k^.joyUse);
  M_BindVariable("joyb_speed",k^.joySpeed);
  M_BindVariable("joyb_menu_activate",k^.joyMenu);
  M_BindVariable("joyb_strafeleft",k^.joyLeft);
  M_BindVariable("joyb_straferight",k^.joyRight);
  M_BindVariable("mouseb_strafeleft",k^.mouseLeft);
  M_BindVariable("mouseb_straferight",k^.mouseRight);
  M_BindVariable("mouseb_use",k^.mouseUse);
  M_BindVariable("mouseb_backward",k^.mouseBack);
  M_BindVariable("dclick_use",k^.doubleClick);
  M_BindVariable("key_pause",k^.pause);
  M_BindVariable("key_message_refresh",k^.refresh)
END M_BindBaseControls;

PROCEDURE ["C"] M_BindHereticControls;
BEGIN
  M_BindVariable("key_flyup",k^.flyUp);
  M_BindVariable("key_flydown",k^.flyDown);
  M_BindVariable("key_flycenter",k^.flyCenter);
  M_BindVariable("key_lookup",k^.lookUp);
  M_BindVariable("key_lookdown",k^.lookDown);
  M_BindVariable("key_lookcenter",k^.lookCenter);
  M_BindVariable("key_invleft",k^.invLeft);
  M_BindVariable("key_invright",k^.invRight);
  M_BindVariable("key_useartifact",k^.artifact)
END M_BindHereticControls;

PROCEDURE ["C"] M_BindHexenControls;
BEGIN
  M_BindVariable("key_jump",k^.jump);
  M_BindVariable("mouseb_jump",k^.mouseJump);
  M_BindVariable("joyb_jump",k^.joyJump);
  M_BindVariable("key_arti_all",k^.all);
  M_BindVariable("key_arti_health",k^.health);
  M_BindVariable("key_arti_poisonbag",k^.poison);
  M_BindVariable("key_arti_blastradius",k^.blast);
  M_BindVariable("key_arti_teleport",k^.teleport);
  M_BindVariable("key_arti_teleportother",k^.other);
  M_BindVariable("key_arti_egg",k^.egg);
  M_BindVariable("key_arti_invulnerability",k^.protection)
END M_BindHexenControls;

PROCEDURE ["C"] M_BindStrifeControls;
BEGIN
  k^.refresh^ := ORD("/"); k^.jump^ := ORD("a");
  k^.lookUp^ := PageUp; k^.lookDown^ := PageDown;
  k^.invLeft^ := Insert; k^.invRight^ := Delete;
  M_BindVariable("key_jump",k^.jump);
  M_BindVariable("key_lookUp",k^.lookUp);
  M_BindVariable("key_lookDown",k^.lookDown);
  M_BindVariable("key_invLeft",k^.invLeft);
  M_BindVariable("key_invRight",k^.invRight);
  M_BindVariable("key_useHealth",k^.useHealth);
  M_BindVariable("key_invquery",k^.query);
  M_BindVariable("key_mission",k^.mission);
  M_BindVariable("key_invPop",k^.pop);
  M_BindVariable("key_invKey",k^.invKey);
  M_BindVariable("key_invHome",k^.home);
  M_BindVariable("key_invEnd",k^.last);
  M_BindVariable("key_invUse",k^.invUse);
  M_BindVariable("key_invDrop",k^.drop);
  M_BindVariable("mouseb_jump",k^.mouseJump);
  M_BindVariable("joyb_jump",k^.joyJump)
END M_BindStrifeControls;

PROCEDURE ["C"] M_BindWeaponControls;
VAR i: INTEGER; name: ARRAY [0..15] OF CHAR;
BEGIN
  name := "key_weapon1";
  FOR i := 1 TO 8 DO
    name[10] := CHR(48+i);
    M_BindVariable(name,k^.weapons[i])
  END;
  M_BindVariable("key_prevweapon",k^.prevWeapon);
  M_BindVariable("key_nextweapon",k^.nextWeapon);
  M_BindVariable("joyb_prevweapon",k^.joyPrev);
  M_BindVariable("joyb_nextweapon",k^.joyNext);
  M_BindVariable("mouseb_prevweapon",k^.mousePrev);
  M_BindVariable("mouseb_nextweapon",k^.mouseNext)
END M_BindWeaponControls;

PROCEDURE ["C"] M_BindMapControls;
BEGIN
  M_BindVariable("key_map_north",k^.north);
  M_BindVariable("key_map_south",k^.south);
  M_BindVariable("key_map_east",k^.east);
  M_BindVariable("key_map_west",k^.west);
  M_BindVariable("key_map_zoomin",k^.zoomIn);
  M_BindVariable("key_map_zoomout",k^.zoomOut);
  M_BindVariable("key_map_toggle",k^.map);
  M_BindVariable("key_map_maxzoom",k^.maxZoom);
  M_BindVariable("key_map_follow",k^.follow);
  M_BindVariable("key_map_grid",k^.grid);
  M_BindVariable("key_map_mark",k^.mark);
  M_BindVariable("key_map_clearmark",k^.clear)
END M_BindMapControls;

PROCEDURE ["C"] M_BindMenuControls;
BEGIN
  M_BindVariable("key_menu_activate",k^.activate);
  M_BindVariable("key_menu_up",k^.menuUp);
  M_BindVariable("key_menu_down",k^.menuDown);
  M_BindVariable("key_menu_left",k^.menuLeft);
  M_BindVariable("key_menu_right",k^.menuRight);
  M_BindVariable("key_menu_back",k^.back);
  M_BindVariable("key_menu_forward",k^.forward);
  M_BindVariable("key_menu_confirm",k^.confirm);
  M_BindVariable("key_menu_abort",k^.cancel);
  M_BindVariable("key_menu_help",k^.help);
  M_BindVariable("key_menu_save",k^.save);
  M_BindVariable("key_menu_load",k^.load);
  M_BindVariable("key_menu_volume",k^.volume);
  M_BindVariable("key_menu_detail",k^.detail);
  M_BindVariable("key_menu_qsave",k^.quickSave);
  M_BindVariable("key_menu_endgame",k^.endGame);
  M_BindVariable("key_menu_messages",k^.messages);
  M_BindVariable("key_menu_qload",k^.quickLoad);
  M_BindVariable("key_menu_quit",k^.quit);
  M_BindVariable("key_menu_gamma",k^.gamma);
  M_BindVariable("key_menu_incscreen",k^.increase);
  M_BindVariable("key_menu_decscreen",k^.decrease);
  M_BindVariable("key_menu_screenshot",k^.screenshot);
  M_BindVariable("key_demo_quit",k^.demoQuit);
  M_BindVariable("key_spy",k^.spy)
END M_BindMenuControls;

PROCEDURE ["C"] M_BindChatControls(players: CARDINAL);
VAR name: ARRAY [0..31] OF CHAR; i: CARDINAL;
BEGIN
  M_BindVariable("key_multi_msg",k^.chat);
  IF players > 8 THEN players := 8 END;
  name := "key_multi_msgplayer1";
  FOR i := 1 TO players DO
    name[19] := CHR(ORD("0")+i);
    M_BindVariable(name,ADR(k^.player^[i]))
  END
END M_BindChatControls;

PROCEDURE Defaults;
VAR i: INTEGER;
BEGIN
  k^.right^ := Right; k^.left^ := Left; k^.up^ := Up; k^.down^ := Down;
  k^.strafeLeft^ := 0A0H; k^.strafeRight^ := 0A1H;
  k^.fire^ := 0A3H; k^.use^ := 0A2H; k^.strafe^ := 0B8H; k^.speed^ := 0B6H;
  k^.pause^ := 0FFH; k^.refresh^ := Enter; k^.doubleClick^ := 1;
  k^.mouseFire^ := 0; k^.mouseStrafe^ := 1; k^.mouseForward^ := 2;
  k^.mouseJump^ := -1; k^.mouseLeft^ := -1; k^.mouseRight^ := -1;
  k^.mouseBack^ := -1; k^.mouseUse^ := -1; k^.mousePrev^ := -1; k^.mouseNext^ := -1;
  k^.joyFire^ := 0; k^.joyStrafe^ := 1; k^.joyUse^ := 3; k^.joySpeed^ := 2;
  k^.joyLeft^ := -1; k^.joyRight^ := -1; k^.joyJump^ := -1;
  k^.joyPrev^ := -1; k^.joyNext^ := -1; k^.joyMenu^ := -1;
  k^.flyUp^ := PageUp; k^.flyDown^ := Insert; k^.flyCenter^ := Home;
  k^.lookUp^ := PageDown; k^.lookDown^ := Delete; k^.lookCenter^ := End;
  k^.invLeft^ := ORD("["); k^.invRight^ := ORD("]"); k^.artifact^ := Enter;
  k^.jump^ := ORD("/"); k^.all^ := Backspace; k^.health^ := 92;
  k^.poison^ := ORD("0"); k^.blast^ := ORD("9"); k^.teleport^ := ORD("8");
  k^.other^ := ORD("7"); k^.egg^ := ORD("6"); k^.protection^ := ORD("5");
  k^.useHealth^ := ORD("h"); k^.query^ := ORD("q"); k^.mission^ := ORD("w");
  k^.pop^ := ORD("z"); k^.invKey^ := ORD("k"); k^.home^ := Home;
  k^.last^ := End; k^.invUse^ := Enter; k^.drop^ := Backspace;
  FOR i := 1 TO 8 DO k^.weapons[i]^ := 48+i END;
  k^.north^ := Up; k^.south^ := Down; k^.east^ := Right; k^.west^ := Left;
  k^.zoomIn^ := ORD("="); k^.zoomOut^ := ORD("-"); k^.map^ := 9;
  k^.maxZoom^ := ORD("0"); k^.follow^ := ORD("f"); k^.grid^ := ORD("g");
  k^.mark^ := ORD("m"); k^.clear^ := ORD("c");
  k^.activate^ := 27; k^.menuUp^ := Up; k^.menuDown^ := Down;
  k^.menuLeft^ := Left; k^.menuRight^ := Right;
  k^.back^ := Backspace; k^.forward^ := Enter;
  k^.confirm^ := ORD("y"); k^.cancel^ := ORD("n");
  k^.help^ := 0BBH; k^.save^ := 0BCH; k^.load^ := 0BDH; k^.volume^ := 0BEH;
  k^.detail^ := 0BFH; k^.quickSave^ := 0C0H; k^.endGame^ := 0C1H;
  k^.messages^ := 0C2H; k^.quickLoad^ := 0C3H; k^.quit^ := 0C4H;
  k^.gamma^ := 0D7H; k^.increase^ := ORD("="); k^.decrease^ := ORD("-");
  k^.demoQuit^ := ORD("q"); k^.spy^ := 0D8H; k^.chat^ := ORD("t")
END Defaults;

BEGIN
  k := ControlAddresses();
  Defaults
END Controls.
