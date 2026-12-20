// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::sounds;

struct Song
{
    char* name;
    int lump;
    void* data;
    void* handle;
}
struct Effect
{
    char* tag;
    char[9] name;
    int priority;
    Effect* link;
    int pitch, volume, usefulness, lump, channels;
    void* driver;
}

Song[68] music @export("S_music");
Effect[109] sounds @export("S_sfx");

fn void sound(int i, char* name, int priority)
{
    Effect* fx = &sounds[i];
    for (int j = 0; name[j]; j++) fx.name[j] = name[j];
    fx.priority = priority;
    fx.pitch = -1;
    fx.volume = -1;
    fx.channels = -1;
}

fn void init_music() @init
{
    // Index zero stops playback.
    music[1].name = "e1m1"; music[2].name = "e1m2"; music[3].name = "e1m3";
    music[4].name = "e1m4"; music[5].name = "e1m5"; music[6].name = "e1m6";
    music[7].name = "e1m7"; music[8].name = "e1m8"; music[9].name = "e1m9";
    music[10].name = "e2m1"; music[11].name = "e2m2"; music[12].name = "e2m3";
    music[13].name = "e2m4"; music[14].name = "e2m5"; music[15].name = "e2m6";
    music[16].name = "e2m7"; music[17].name = "e2m8"; music[18].name = "e2m9";
    music[19].name = "e3m1"; music[20].name = "e3m2"; music[21].name = "e3m3";
    music[22].name = "e3m4"; music[23].name = "e3m5"; music[24].name = "e3m6";
    music[25].name = "e3m7"; music[26].name = "e3m8"; music[27].name = "e3m9";
    music[28].name = "inter"; music[29].name = "intro"; music[30].name = "bunny";
    music[31].name = "victor"; music[32].name = "introa";
    music[33].name = "runnin"; music[34].name = "stalks"; music[35].name = "countd";
    music[36].name = "betwee"; music[37].name = "doom"; music[38].name = "the_da";
    music[39].name = "shawn"; music[40].name = "ddtblu"; music[41].name = "in_cit";
    music[42].name = "dead"; music[43].name = "stlks2"; music[44].name = "theda2";
    music[45].name = "doom2"; music[46].name = "ddtbl2"; music[47].name = "runni2";
    music[48].name = "dead2"; music[49].name = "stlks3"; music[50].name = "romero";
    music[51].name = "shawn2"; music[52].name = "messag"; music[53].name = "count2";
    music[54].name = "ddtbl3"; music[55].name = "ampie"; music[56].name = "theda3";
    music[57].name = "adrian"; music[58].name = "messg2"; music[59].name = "romer2";
    music[60].name = "tense"; music[61].name = "shawn3"; music[62].name = "openin";
    music[63].name = "evil"; music[64].name = "ultima"; music[65].name = "read_m";
    music[66].name = "dm2ttl"; music[67].name = "dm2int";
}

fn void init_effects() @init
{
    sound(0, "none", 0); sound(1, "pistol", 64); sound(2, "shotgn", 64);
    sound(3, "sgcock", 64); sound(4, "dshtgn", 64); sound(5, "dbopn", 64);
    sound(6, "dbcls", 64); sound(7, "dbload", 64); sound(8, "plasma", 64);
    sound(9, "bfg", 64); sound(10, "sawup", 64); sound(11, "sawidl", 118);
    sound(12, "sawful", 64); sound(13, "sawhit", 64); sound(14, "rlaunc", 64);
    sound(15, "rxplod", 70); sound(16, "firsht", 70); sound(17, "firxpl", 70);
    sound(18, "pstart", 100); sound(19, "pstop", 100); sound(20, "doropn", 100);
    sound(21, "dorcls", 100); sound(22, "stnmov", 119); sound(23, "swtchn", 78);
    sound(24, "swtchx", 78); sound(25, "plpain", 96); sound(26, "dmpain", 96);
    sound(27, "popain", 96); sound(28, "vipain", 96); sound(29, "mnpain", 96);
    sound(30, "pepain", 96); sound(31, "slop", 78); sound(32, "itemup", 78);
    sound(33, "wpnup", 78); sound(34, "oof", 96); sound(35, "telept", 32);
    sound(36, "posit1", 98); sound(37, "posit2", 98); sound(38, "posit3", 98);
    sound(39, "bgsit1", 98); sound(40, "bgsit2", 98); sound(41, "sgtsit", 98);
    sound(42, "cacsit", 98); sound(43, "brssit", 94); sound(44, "cybsit", 92);
    sound(45, "spisit", 90); sound(46, "bspsit", 90); sound(47, "kntsit", 90);
    sound(48, "vilsit", 90); sound(49, "mansit", 90); sound(50, "pesit", 90);
    sound(51, "sklatk", 70); sound(52, "sgtatk", 70); sound(53, "skepch", 70);
    sound(54, "vilatk", 70); sound(55, "claw", 70); sound(56, "skeswg", 70);
    sound(57, "pldeth", 32); sound(58, "pdiehi", 32); sound(59, "podth1", 70);
    sound(60, "podth2", 70); sound(61, "podth3", 70); sound(62, "bgdth1", 70);
    sound(63, "bgdth2", 70); sound(64, "sgtdth", 70); sound(65, "cacdth", 70);
    sound(66, "skldth", 70); sound(67, "brsdth", 32); sound(68, "cybdth", 32);
    sound(69, "spidth", 32); sound(70, "bspdth", 32); sound(71, "vildth", 32);
    sound(72, "kntdth", 32); sound(73, "pedth", 32); sound(74, "skedth", 32);
    sound(75, "posact", 120); sound(76, "bgact", 120); sound(77, "dmact", 120);
    sound(78, "bspact", 100); sound(79, "bspwlk", 100); sound(80, "vilact", 100);
    sound(81, "noway", 78); sound(82, "barexp", 60); sound(83, "punch", 64);
    sound(84, "hoof", 70); sound(85, "metal", 70); sound(86, "chgun", 64);
    sounds[86].link = &sounds[1];
    sounds[86].pitch = 150;
    sounds[86].volume = 0;
    sound(87, "tink", 60); sound(88, "bdopn", 100); sound(89, "bdcls", 100);
    sound(90, "itmbk", 100); sound(91, "flame", 32); sound(92, "flamst", 32);
    sound(93, "getpow", 60); sound(94, "bospit", 70); sound(95, "boscub", 70);
    sound(96, "bossit", 70); sound(97, "bospn", 70); sound(98, "bosdth", 70);
    sound(99, "manatk", 70); sound(100, "mandth", 70); sound(101, "sssit", 70);
    sound(102, "ssdth", 70); sound(103, "keenpn", 70); sound(104, "keendt", 70);
    sound(105, "skeact", 70); sound(106, "skesit", 70); sound(107, "skeatk", 70);
    sound(108, "radio", 60);
}
