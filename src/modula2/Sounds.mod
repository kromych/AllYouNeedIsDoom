(* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
   SPDX-License-Identifier: GPL-2.0-or-later *)
IMPLEMENTATION MODULE Sounds;
FROM SYSTEM IMPORT ADR;
FROM SoundTable IMPORT Music, Effects, MusicTable, EffectTable;
CONST Pistol = 1; Chaingun = 86;
TYPE Name = ARRAY [0..6] OF CHAR;
VAR songs: Music; sounds: Effects;
    names: ARRAY [1..67] OF Name;
    track, effect, episode, map: INTEGER;

PROCEDURE Song(title: ARRAY OF CHAR);
VAR i: INTEGER;
BEGIN
  i := 0;
  WHILE (i <= VAL(INTEGER, HIGH(title))) AND (title[i] # 0C) DO
    names[track][i] := title[i];
    INC(i)
  END;
  songs^[track].name := ADR(names[track]);
  INC(track)
END Song;

PROCEDURE Sound(name: ARRAY OF CHAR; priority: INTEGER);
VAR i: INTEGER;
BEGIN
  i := 0;
  WHILE (i <= VAL(INTEGER, HIGH(name))) AND (name[i] # 0C) DO
    sounds^[effect].name[i] := name[i];
    INC(i)
  END;
  sounds^[effect].priority := priority;
  sounds^[effect].pitch := -1;
  sounds^[effect].volume := -1;
  sounds^[effect].channels := -1;
  INC(effect)
END Sound;

BEGIN
  songs := MusicTable();
  sounds := EffectTable();
  track := 1;
  FOR episode := 1 TO 3 DO
    FOR map := 1 TO 9 DO
      Song("e1m1");
      names[track-1][1] := CHR(48+episode);
      names[track-1][3] := CHR(48+map)
    END
  END;
  Song("inter"); Song("intro"); Song("bunny"); Song("victor"); Song("introa");
  Song("runnin"); Song("stalks"); Song("countd"); Song("betwee"); Song("doom");
  Song("the_da"); Song("shawn"); Song("ddtblu"); Song("in_cit"); Song("dead");
  Song("stlks2"); Song("theda2"); Song("doom2"); Song("ddtbl2"); Song("runni2");
  Song("dead2"); Song("stlks3"); Song("romero"); Song("shawn2"); Song("messag");
  Song("count2"); Song("ddtbl3"); Song("ampie"); Song("theda3"); Song("adrian");
  Song("messg2"); Song("romer2"); Song("tense"); Song("shawn3"); Song("openin");
  Song("evil"); Song("ultima"); Song("read_m"); Song("dm2ttl"); Song("dm2int");

  effect := 0;
  Sound("none", 0); Sound("pistol", 64); Sound("shotgn", 64); Sound("sgcock", 64);
  Sound("dshtgn", 64); Sound("dbopn", 64); Sound("dbcls", 64); Sound("dbload", 64);
  Sound("plasma", 64); Sound("bfg", 64); Sound("sawup", 64); Sound("sawidl", 118);
  Sound("sawful", 64); Sound("sawhit", 64); Sound("rlaunc", 64); Sound("rxplod", 70);
  Sound("firsht", 70); Sound("firxpl", 70); Sound("pstart", 100); Sound("pstop", 100);
  Sound("doropn", 100); Sound("dorcls", 100); Sound("stnmov", 119); Sound("swtchn", 78);
  Sound("swtchx", 78); Sound("plpain", 96); Sound("dmpain", 96); Sound("popain", 96);
  Sound("vipain", 96); Sound("mnpain", 96); Sound("pepain", 96); Sound("slop", 78);
  Sound("itemup", 78); Sound("wpnup", 78); Sound("oof", 96); Sound("telept", 32);
  Sound("posit1", 98); Sound("posit2", 98); Sound("posit3", 98); Sound("bgsit1", 98);
  Sound("bgsit2", 98); Sound("sgtsit", 98); Sound("cacsit", 98); Sound("brssit", 94);
  Sound("cybsit", 92); Sound("spisit", 90); Sound("bspsit", 90); Sound("kntsit", 90);
  Sound("vilsit", 90); Sound("mansit", 90); Sound("pesit", 90); Sound("sklatk", 70);
  Sound("sgtatk", 70); Sound("skepch", 70); Sound("vilatk", 70); Sound("claw", 70);
  Sound("skeswg", 70); Sound("pldeth", 32); Sound("pdiehi", 32); Sound("podth1", 70);
  Sound("podth2", 70); Sound("podth3", 70); Sound("bgdth1", 70); Sound("bgdth2", 70);
  Sound("sgtdth", 70); Sound("cacdth", 70); Sound("skldth", 70); Sound("brsdth", 32);
  Sound("cybdth", 32); Sound("spidth", 32); Sound("bspdth", 32); Sound("vildth", 32);
  Sound("kntdth", 32); Sound("pedth", 32); Sound("skedth", 32); Sound("posact", 120);
  Sound("bgact", 120); Sound("dmact", 120); Sound("bspact", 100); Sound("bspwlk", 100);
  Sound("vilact", 100); Sound("noway", 78); Sound("barexp", 60); Sound("punch", 64);
  Sound("hoof", 70); Sound("metal", 70); Sound("chgun", 64); Sound("tink", 60);
  Sound("bdopn", 100); Sound("bdcls", 100); Sound("itmbk", 100); Sound("flame", 32);
  Sound("flamst", 32); Sound("getpow", 60); Sound("bospit", 70); Sound("boscub", 70);
  Sound("bossit", 70); Sound("bospn", 70); Sound("bosdth", 70); Sound("manatk", 70);
  Sound("mandth", 70); Sound("sssit", 70); Sound("ssdth", 70); Sound("keenpn", 70);
  Sound("keendt", 70); Sound("skeact", 70); Sound("skesit", 70); Sound("skeatk", 70);
  Sound("radio", 60);

  sounds^[Chaingun].link := ADR(sounds^[Pistol]);
  sounds^[Chaingun].pitch := 150;
  sounds^[Chaingun].volume := 0
END Sounds.
