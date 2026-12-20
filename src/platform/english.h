/* Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
 * SPDX-License-Identifier: GPL-2.0-or-later
 * String data shared by the ports. Keep the pinned English header as
 * the single source of the original spelling, spaces and line breaks. */
#include "d_englsh.h"

char *chat_macros[10] = {
    HUSTR_CHATMACRO0, HUSTR_CHATMACRO1, HUSTR_CHATMACRO2, HUSTR_CHATMACRO3,
    HUSTR_CHATMACRO4, HUSTR_CHATMACRO5, HUSTR_CHATMACRO6, HUSTR_CHATMACRO7,
    HUSTR_CHATMACRO8, HUSTR_CHATMACRO9
};
char *player_names[4] = {HUSTR_PLRGREEN, HUSTR_PLRINDIGO, HUSTR_PLRBROWN, HUSTR_PLRRED};
char *mapnames[45] = {
    HUSTR_E1M1, HUSTR_E1M2, HUSTR_E1M3, HUSTR_E1M4, HUSTR_E1M5, HUSTR_E1M6, HUSTR_E1M7, HUSTR_E1M8, HUSTR_E1M9,
    HUSTR_E2M1, HUSTR_E2M2, HUSTR_E2M3, HUSTR_E2M4, HUSTR_E2M5, HUSTR_E2M6, HUSTR_E2M7, HUSTR_E2M8, HUSTR_E2M9,
    HUSTR_E3M1, HUSTR_E3M2, HUSTR_E3M3, HUSTR_E3M4, HUSTR_E3M5, HUSTR_E3M6, HUSTR_E3M7, HUSTR_E3M8, HUSTR_E3M9,
    HUSTR_E4M1, HUSTR_E4M2, HUSTR_E4M3, HUSTR_E4M4, HUSTR_E4M5, HUSTR_E4M6, HUSTR_E4M7, HUSTR_E4M8, HUSTR_E4M9,
    "NEWLEVEL", "NEWLEVEL", "NEWLEVEL", "NEWLEVEL", "NEWLEVEL", "NEWLEVEL", "NEWLEVEL", "NEWLEVEL", "NEWLEVEL"
};
char *mapnames_commercial[96] = {
    HUSTR_1, HUSTR_2, HUSTR_3, HUSTR_4, HUSTR_5, HUSTR_6, HUSTR_7, HUSTR_8,
    HUSTR_9, HUSTR_10, HUSTR_11, HUSTR_12, HUSTR_13, HUSTR_14, HUSTR_15, HUSTR_16,
    HUSTR_17, HUSTR_18, HUSTR_19, HUSTR_20, HUSTR_21, HUSTR_22, HUSTR_23, HUSTR_24,
    HUSTR_25, HUSTR_26, HUSTR_27, HUSTR_28, HUSTR_29, HUSTR_30, HUSTR_31, HUSTR_32,
    PHUSTR_1, PHUSTR_2, PHUSTR_3, PHUSTR_4, PHUSTR_5, PHUSTR_6, PHUSTR_7, PHUSTR_8,
    PHUSTR_9, PHUSTR_10, PHUSTR_11, PHUSTR_12, PHUSTR_13, PHUSTR_14, PHUSTR_15, PHUSTR_16,
    PHUSTR_17, PHUSTR_18, PHUSTR_19, PHUSTR_20, PHUSTR_21, PHUSTR_22, PHUSTR_23, PHUSTR_24,
    PHUSTR_25, PHUSTR_26, PHUSTR_27, PHUSTR_28, PHUSTR_29, PHUSTR_30, PHUSTR_31, PHUSTR_32,
    THUSTR_1, THUSTR_2, THUSTR_3, THUSTR_4, THUSTR_5, THUSTR_6, THUSTR_7, THUSTR_8,
    THUSTR_9, THUSTR_10, THUSTR_11, THUSTR_12, THUSTR_13, THUSTR_14, THUSTR_15, THUSTR_16,
    THUSTR_17, THUSTR_18, THUSTR_19, THUSTR_20, THUSTR_21, THUSTR_22, THUSTR_23, THUSTR_24,
    THUSTR_25, THUSTR_26, THUSTR_27, THUSTR_28, THUSTR_29, THUSTR_30, THUSTR_31, THUSTR_32
};

const char *const DoomFinaleText[22] = {
    E1TEXT, E2TEXT, E3TEXT, E4TEXT,
    C1TEXT, C2TEXT, C3TEXT, C4TEXT, C5TEXT, C6TEXT,
    T1TEXT, T2TEXT, T3TEXT, T4TEXT, T5TEXT, T6TEXT,
    P1TEXT, P2TEXT, P3TEXT, P4TEXT, P5TEXT, P6TEXT
};
const char *const DoomCastNames[17] = {
    CC_ZOMBIE, CC_SHOTGUN, CC_HEAVY, CC_IMP, CC_DEMON, CC_LOST, CC_CACO, CC_HELL,
    CC_BARON, CC_ARACH, CC_PAIN, CC_REVEN, CC_MANCU, CC_ARCH, CC_SPIDER, CC_CYBER, CC_HERO
};

/* Sprite slots ARM1 through SGN2, followed by the alternate medikit text. */
const char *const DoomPickupText[40] = {
    GOTARMOR, GOTMEGA, 0, 0, 0, GOTHTHBONUS, GOTARMBONUS,
    GOTBLUECARD, GOTREDCARD, GOTYELWCARD, GOTBLUESKUL, GOTREDSKULL, GOTYELWSKUL,
    GOTSTIM, GOTMEDIKIT, GOTSUPER, GOTINVUL, GOTBERSERK, GOTINVIS, GOTMSPHERE,
    GOTSUIT, GOTMAP, GOTVISOR, GOTCLIP, GOTCLIPBOX, GOTROCKET, GOTROCKBOX,
    GOTCELL, GOTCELLBOX, GOTSHELLS, GOTSHELLBOX, GOTBACKPACK, GOTBFG9000,
    GOTCHAINGUN, GOTCHAINSAW, GOTLAUNCHER, GOTPLASMA, GOTSHOTGUN, GOTSHOTGUN2,
    GOTMEDINEED
};

const char *const DoomStatusText[12] = {
    STSTR_DQDON, STSTR_DQDOFF, STSTR_FAADDED, STSTR_KFAADDED,
    STSTR_MUS, STSTR_NOMUS, STSTR_NCON, STSTR_NCOFF,
    STSTR_BEHOLDX, STSTR_BEHOLD, STSTR_CHOPPERS, STSTR_CLEV
};

const char *const DoomMenuText[22] = {
    EMPTYSTRING, LOADNET, SAVEDEAD, QSPROMPT, QLOADNET, QSAVESPOT, QLPROMPT,
    NEWGAME, NIGHTMARE, SWSTRING, MSGOFF, MSGON, NETEND, ENDGAME,
    ("%s\n\n" DOSY), DETAILHI, DETAILLO, GAMMALVL0, GAMMALVL1, GAMMALVL2,
    GAMMALVL3, GAMMALVL4
};

/* Names and messages from d_main.c. DeHackEd is disabled in this build. */
const char *const DoomVersionKeys[10] = {
    "", "1.666", "1.7", "1.8", "1.9", "hacx", "ultimate", "final", "final2", "chex"
};
const char *const DoomVersionLabels[10] = {
    "", "Doom 1.666", "Doom 1.7/1.7a", "Doom 1.8", "Doom 1.9", "Hacx",
    "Ultimate Doom", "Final Doom", "Final Doom (alt)", "Chex Quest"
};
const char *const DoomStartupText[] = {
    " WARNING: You are playing using one of the Doom Classic\n"
    " IWAD files shipped with the Doom 3: BFG Edition. These are\n"
    " known to be incompatible with the regular IWAD files and\n"
    " may cause demos and network games to get out of sync.",
    " WARNING: This WAD includes replacement sprites in an SS_START section.\n"
    " Some sprites may display incorrectly.",
    " Game data from the Freedoom project (https://freedoom.github.io/).",
    ("Game mode indeterminate.  No IWAD file was found.  Try\n"
    "specifying one with the '-iwad' command line parameter.\n"),
    "Z_Init: Init zone memory allocation daemon. ",
    "Development mode ON.",
    "CD-ROM Version: default.cfg from c:\\doomdata",
    "V_Init: allocate screens.",
    "M_LoadDefaults: Load system defaults.",
    "W_Init: Init WADfiles.",
    "BFG Edition: Using workarounds as needed.",
    "I_Init: Setting up machine state.",
    "M_Init: Init miscellaneous info.",
    "R_Init: Init DOOM refresh daemon - ",
    "\nP_Init: Init Playloop state.",
    "S_Init: Setting up sound.",
    "D_CheckNetGame: Checking network game status.",
    "HU_Init: Setting up heads up display.",
    "ST_Init: Init status bar.",
    "External statistics registered.",
    "\nYou cannot -file with the shareware version. Register!",
    "\nThis is not the registered version.",
    "Unknown or invalid IWAD file.",
    "Valid mission packs are:\n\tdoom2\n\ttnt\n\tplutonia",
    "Supported game versions:",
    "Unknown mission pack name: %s",
    "Unknown game version '%s'",
    "Emulating the behavior of the '%s' executable.\n"
};
