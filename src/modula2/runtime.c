/* SPDX-License-Identifier: GPL-2.0-or-later
 * Modula-2 qualifies exported data symbols. Provide the C engine's exact
 * names here and let the Modula-2 modules operate on that same storage. */
#include "doomgeneric.h"
#include "m_argv.h"

int rndindex, prndindex;
int *MenuIndex(void) { return &rndindex; }
int *PlayIndex(void) { return &prndindex; }

int skyflatnum, skytexture, skytexturemid;
int *SkyMid(void) { return &skytexturemid; }

pixel_t *DG_ScreenBuffer;
int myargc;
char **myargv;
int ArgumentCount(void) { return myargc; }
void SaveArguments(int argc, char **argv) { myargc = argc; myargv = argv; }
void SetScreenBuffer(pixel_t *p) { DG_ScreenBuffer = p; }

#include "doomdef.h"
#include "doomstat.h"
/* Keep visplane_t and the logical UI at their original size. Only the
 * renderer's column and row tables need room for the largest view. */
#include "r_defs.h"
#include "v_video.h"
#undef SCREENWIDTH
#undef SCREENHEIGHT
#define SCREENWIDTH 1280
#define SCREENHEIGHT 800
#include "r_local.h"
#include "r_state.h"

int viewwidth, scaledviewwidth, viewheight, viewwindowx, viewwindowy;
int dc_x, dc_yl, dc_yh, dc_iscale, dc_texturemid, fuzzpos;
byte *dc_source, *dc_colormap, *dc_translation, *translationtables;
int ds_y, ds_x1, ds_x2, ds_xfrac, ds_yfrac, ds_xstep, ds_ystep;
byte *ds_source, *ds_colormap;

/* Group the renderer's global arguments into records for Modula-2. */
struct column_args {
    int x, first, last, step, mid, center, height, fuzz;
    byte *video, *source, *light, *ramp, *maps;
};
struct span_args {
    int y, first, last, xfrac, yfrac, xstep, ystep;
    byte *video, *source, *light;
};
struct window_args {
    int width, height, x, y, mode;
    byte *video;
};
void GetColumn(struct column_args *c) {
    *c = (struct column_args){dc_x, dc_yl, dc_yh, dc_iscale, dc_texturemid,
        centery, viewheight, fuzzpos, I_VideoBuffer, dc_source, dc_colormap,
        dc_translation, colormaps};
}
void GetSpan(struct span_args *s) {
    *s = (struct span_args){ds_y, ds_x1, ds_x2, ds_xfrac, ds_yfrac,
        ds_xstep, ds_ystep, I_VideoBuffer, ds_source, ds_colormap};
}
void GetWindow(struct window_args *w) {
    *w = (struct window_args){scaledviewwidth, viewheight, viewwindowx,
        viewwindowy, gamemode, I_VideoBuffer};
}
void SetWindow(int x, int y) { viewwindowx = x; viewwindowy = y; }
void SetSpan(int first, int last) { ds_x1 = first; ds_x2 = last; }
void SetFuzz(int first, int last, int pos) { dc_yl = first; dc_yh = last; fuzzpos = pos; }
void SetRamps(byte *p) { translationtables = p; }

#include "p_local.h"
#include "r_state.h"
#include "r_sky.h"

extern fixed_t topslope, bottomslope;
boolean floatok;
fixed_t tmfloorz, tmceilingz, attackrange;
line_t *ceilingline, *spechit[MAXSPECIALCROSS];
int numspechit;
mobj_t *linetarget;

struct map_globals {
    int *map, *time, *org_x, *org_y, *valid, *top, *bottom, *gap, *low;
    int *top_slope, *bottom_slope, *sky, *floor_z, *ceiling_z;
    boolean *float_ok;
    int *count, *reach;
    line_t **limiting_wall, **specials;
    mobj_t **target;
    divline_t *ray;
    const int *sine;
};
void BindMap(struct map_globals *g) {
    *g = (struct map_globals){&gamemap, &leveltime, &bmaporgx, &bmaporgy,
        &validcount, &opentop, &openbottom, &openrange, &lowfloor, &topslope,
        &bottomslope, &skyflatnum, &tmfloorz, &tmceilingz, &floatok,
        &numspechit, &attackrange, &ceilingline, spechit, &linetarget,
        &trace, finesine};
}
int LineIndex(line_t *line) { return (int)(line - lines); }
char *Argument(int i) { return myargv[i]; }

int leveltime;
thinker_t thinkercap;
thinker_t *ThinkerHead(void) { return &thinkercap; }
int *LevelTime(void) { return &leveltime; }
player_t *PlayerAt(int i) { return &players[i]; }
int PlayerInGame(int i) { return playeringame[i]; }
int ConsolePlayer(void) { return consoleplayer; }
int IsPaused(void) { return paused; }
int IsNetGame(void) { return netgame; }
int MenuActive(void) { return menuactive; }
int DemoPlayback(void) { return demoplayback; }
sector_t *SectorAt(int i) { return &sectors[i]; }
int GameVersion(void) { return gameversion; }
actionf_p1 ActorAction(void) { return (actionf_p1)P_MobjThinker; }

fixed_t sightzstart, topslope, bottomslope, t2x, t2y;
divline_t strace;
int sightcounts[2];
struct sight_state {
    int *eye, *top, *bottom, *x, *y, *valid, *sectors, *nodes;
    divline_t *path;
    int *counts;
    byte **reject;
};
void BindSight(struct sight_state *g) {
    *g = (struct sight_state){&sightzstart, &topslope, &bottomslope, &t2x, &t2y,
        &validcount, &numsectors, &numnodes, &strace, sightcounts, &rejectmatrix};
}
int SectorIndex(sector_t *s) { return (int)(s - sectors); }
subsector_t *LeafAt(int i) { return &subsectors[i]; }
seg_t *SegmentAt(int i) { return &segs[i]; }
node_t *BranchAt(int i) { return &nodes[i]; }

#include "w_wad.h"
lumpinfo_t *LumpAt(unsigned i) { return &lumpinfo[i]; }
unsigned LumpCount(void) { return numlumps; }

#include "d_items.h"
weaponinfo_t weaponinfo[NUMWEAPONS];
weaponinfo_t *WeaponTable(void) { return weaponinfo; }

ceiling_t *activeceilings[MAXCEILINGS];
plat_t *activeplats[MAXPLATS];
ceiling_t **CeilingTable(void) { return activeceilings; }
plat_t **PlatformTable(void) { return activeplats; }
sector_t *SideSector(int i) { return sides[i].sector; }
int TextureHeight(int i) { return textureheight[i]; }

int cd_Error;
boolean net_client_connected, drone;
int *CdError(void) { return &cd_Error; }
boolean *Connected(void) { return &net_client_connected; }
boolean *Drone(void) { return &drone; }

GameMode_t gamemode;
GameMission_t gamemission;
GameVersion_t gameversion;
char *gamedescription;
boolean modifiedgame;
void InitGameIdentity(GameMode_t mode, GameMission_t mission, GameVersion_t version,
                      char *description, boolean changed) {
    gamemode = mode;
    gamemission = mission;
    gameversion = version;
    gamedescription = description;
    modifiedgame = changed;
}

int vanilla_keyboard_mapping;
int *KeyboardMapping(void) { return &vanilla_keyboard_mapping; }

#include "st_stuff.h"
patch_t *sttminus;
patch_t **MinusPatch(void) { return &sttminus; }
byte *BarBackground(void) { return st_backing_screen; }

boolean onground;
boolean *GroundFlag(void) { return &onground; }
int GameMode(void) { return gamemode; }
state_t *StateAt(int i) { return &states[i]; }

lumpinfo_t *lumpinfo;
unsigned numlumps;
lumpinfo_t *LumpBase(void) { return lumpinfo; }
void SetDirectory(lumpinfo_t *base, unsigned count) {
    lumpinfo = base;
    numlumps = count;
}

struct text_view { int automap, x, y, width, height; };
void GetTextView(struct text_view *v) {
    *v = (struct text_view){automapactive, viewwindowx, viewwindowy, viewwidth, viewheight};
}

#include "tables.h"

int usemouse, usegamma, fb_scaling = 1, mouse_threshold = 10;
float mouse_acceleration = 2.0f;
boolean screensaver_mode, screenvisible;
byte *I_VideoBuffer;
struct display_state {
    byte **input;
    pixel_t *output;
    int *gamma, *scale;
    boolean *visible;
    const byte *ramps;
};
void DisplayState(struct display_state *d) {
    *d = (struct display_state){&I_VideoBuffer, DG_ScreenBuffer, &usegamma,
                                 &fb_scaling, &screenvisible, gammatable[0]};
}

#include "i_sound.h"
int snd_musicdevice, snd_sfxdevice, snd_samplerate, snd_cachesize, snd_maxslicetime_ms;
char *snd_musiccmd;
struct sound_settings { int *music, *effects, *rate, *cache, *slice; char **command; };
void SoundSettings(struct sound_settings *s) {
    *s = (struct sound_settings){&snd_musicdevice, &snd_sfxdevice, &snd_samplerate,
                                  &snd_cachesize, &snd_maxslicetime_ms, &snd_musiccmd};
}

#include "d_loop.h"
int gametic, ticdup, offsetms, lasttime;
boolean singletics;
struct loop_state {
    int *tic, *dup;
    boolean *single;
    int *shift, *last;
    boolean *is_drone, *connected;
};
void LoopState(struct loop_state *s) {
    *s = (struct loop_state){&gametic, &ticdup, &singletics, &offsetms, &lasttime,
                              &drone, &net_client_connected};
}

extern boolean advancedemo;
ticcmd_t *netcmds;
struct game_state {
    GameMode_t *mode;
    GameMission_t *mission;
    GameVersion_t *version;
    int *angle, *console, *deathmatch, *episode, *map;
    skill_t *skill;
    int *loadgame;
    boolean *lowres, *nomonsters, *fast, *respawn;
    int *limit;
    boolean *network, *automatic, *recording, *playback, *advance;
    boolean *in_game;
    ticcmd_t **commands;
};
void GameState(struct game_state *s) {
    *s = (struct game_state){&gamemode, &gamemission, &gameversion, &viewangleoffset,
        &consoleplayer, &deathmatch, &startepisode, &startmap, &startskill, &startloadgame,
        &lowres_turn, &nomonsters, &fastparm, &respawnparm, &timelimit, &netgame, &autostart,
        &demorecording, &demoplayback, &advancedemo, playeringame, &netcmds};
}
char **PlayerMessage(int id) { return &players[id].message; }

int switchlist[MAXSWITCHES * 2], numswitches;
button_t buttonlist[MAXBUTTONS];
struct switch_state { int *textures, *count; button_t *buttons; };
void SwitchState(struct switch_state *s) {
    *s = (struct switch_state){switchlist, &numswitches, buttonlist};
}
side_t *SwitchSide(int number) { return &sides[number]; }

#include "dstrings.h"
char *doom1_endmsg[NUM_QUITMESSAGES], *doom2_endmsg[NUM_QUITMESSAGES];
void SetQuitMessage(int game, int index, char *text) {
    (game == 1 ? doom1_endmsg : doom2_endmsg)[index] = text;
}

#include "sounds.h"
musicinfo_t S_music[NUMMUSIC];
sfxinfo_t S_sfx[NUMSFX];
musicinfo_t *MusicTable(void) { return S_music; }
sfxinfo_t *EffectTable(void) { return S_sfx; }

fixed_t opentop, openbottom, openrange, lowfloor;
divline_t trace;
int ptflags;
boolean earlyout;
intercept_t intercepts[MAXINTERCEPTS], *intercept_p;
extern fixed_t bulletslope;
struct grid_data {
    int *width, *height;
    short **map, **lump;
    mobj_t ***links;
    intercept_t *hits, **next;
    divline_t *path;
    boolean *early;
    int *slope;
    mapthing_t *starts;
};
void BindGrid(struct grid_data *g) {
    *g = (struct grid_data){&bmapwidth, &bmapheight, &blockmap, &blockmaplump,
        &blocklinks, intercepts, &intercept_p, &trace, &earlyout, &bulletslope, playerstarts};
}
line_t *WallAt(int i) { return &lines[i]; }

seg_t *curline;
side_t *sidedef;
line_t *linedef;
sector_t *frontsector, *backsector;
drawseg_t drawsegs[MAXDRAWSEGS], *ds_p;
struct span { int first, last; };
struct span solidsegs[642], *newend;

struct bsp_state {
    int *x, *y, *z, *width, *sky, *leaves;
    angle_t *angle, *clip;
    int *wall_angle, *screen;
    seg_t **current;
    sector_t **front, **back;
    visplane_t **floor, **ceiling;
    drawseg_t **draw, *storage;
    struct span *ranges, **limit;
};
void BindBsp(struct bsp_state *s) {
    *s = (struct bsp_state){&viewx, &viewy, &viewz, &viewwidth, &skyflatnum,
        &sscount, &viewangle, &clipangle, &rw_angle1, viewangletox, &curline,
        &frontsector, &backsector, &floorplane, &ceilingplane, &ds_p,
        drawsegs, solidsegs, &newend};
}

visplane_t visplanes[512], *lastvisplane, *floorplane, *ceilingplane;
short openings[SCREENWIDTH * 64], *lastopening, floorclip[SCREENWIDTH], ceilingclip[SCREENWIDTH];
fixed_t planeheight, yslope[SCREENHEIGHT], distscale[SCREENWIDTH];
struct plane_state {
    int *width, *height, *x, *y, *z, *center, *detail, *scale;
    int *sky, *texture, *middle, *extra, *distance;
    angle_t *angle, *columns;
    const int *sine;
    const int **cosine;
    lighttable_t **fixed, **maps, **lights;
    visplane_t *planes, **next;
    short *openings, **last, *floorclip, *ceilingclip;
    int *slopes, *distances, *row, *left, *right, *sx, *sy, *dx, *dy;
    byte **span_light, **span_source;
    int *column, *top, *bottom, *step, *mid;
    byte **column_light, **column_source;
    void (**span)(void), (**sky_column)(void);
};
void BindPlanes(struct plane_state *s) {
    *s = (struct plane_state){&viewwidth, &viewheight, &viewx, &viewy, &viewz,
        &centerxfrac, &detailshift, &pspriteiscale, &skyflatnum, &skytexture,
        &skytexturemid, &extralight, &planeheight, &viewangle,
        xtoviewangle, finesine, &finecosine, &fixedcolormap,
        &colormaps, zlight[0], visplanes, &lastvisplane, openings, &lastopening,
        floorclip, ceilingclip, yslope, distscale, &ds_y, &ds_x1, &ds_x2,
        &ds_xfrac, &ds_yfrac, &ds_xstep, &ds_ystep, &ds_colormap, &ds_source,
        &dc_x, &dc_yl, &dc_yh, &dc_iscale, &dc_texturemid, &dc_colormap,
        &dc_source, &spanfunc, &colfunc};
}

#include "m_menu.h"
int viewangleoffset, validcount = 1, framecount, sscount, linecount, loopcount;
int centerx, centery, centerxfrac, centeryfrac, projection;
fixed_t viewx, viewy, viewz, viewcos, viewsin;
angle_t viewangle, clipangle, xtoviewangle[SCREENWIDTH+1];
player_t *viewplayer;
int detailshift, extralight, viewangletox[4096];
lighttable_t *fixedcolormap, *scalelight[16][48], *scalelightfixed[48], *zlight[16][128];
extern lighttable_t **walllights;
typedef void (*draw_fn)(void);
draw_fn colfunc, basecolfunc, transcolfunc, fuzzcolfunc, spanfunc;
boolean setsizeneeded;
int setblocks, setdetail;

struct view_data {
    int *x, *y, *z, *cosine, *sine, *offset, *valid, *frames, *leaves, *nodes;
    angle_t *angle, *clip, *columns;
    player_t **viewer;
    int *cx, *cy, *cxfrac, *cyfrac, *projection, *detail, *extra, *screen;
    int *width, *scaled, *height, *blocks, *resolution, *sprite, *inverse;
    int *distances, *slopes, *distance;
    angle_t *normal;
    short *heights;
    const int *sin_table, **cos_table, *tangent;
    const angle_t *angles;
    lighttable_t **fixed, **maps, **scale, **bright, **depth, ***walls;
    draw_fn *column, *base, *fuzz, *translate, *span;
    boolean *pending;
    int *set_blocks, *set_detail;
    draw_fn normal_draw[4], low_draw[4];
};
void BindView(struct view_data *s) {
    *s = (struct view_data){&viewx, &viewy, &viewz, &viewcos, &viewsin,
        &viewangleoffset, &validcount, &framecount, &sscount, &numnodes,
        &viewangle, &clipangle, xtoviewangle, &viewplayer,
        &centerx, &centery, &centerxfrac, &centeryfrac, &projection, &detailshift,
        &extralight, viewangletox, &viewwidth, &scaledviewwidth, &viewheight,
        &screenblocks, &detailLevel, &pspritescale, &pspriteiscale,
        distscale, yslope, &rw_distance, &rw_normalangle, screenheightarray,
        finesine, &finecosine, finetangent, tantoangle, &fixedcolormap, &colormaps,
        scalelight[0], scalelightfixed, zlight[0], &walllights, &colfunc,
        &basecolfunc, &fuzzcolfunc, &transcolfunc, &spanfunc,
        &setsizeneeded, &setblocks, &setdetail,
        {R_DrawColumn, R_DrawFuzzColumn, R_DrawTranslatedColumn, R_DrawSpan},
        {R_DrawColumnLow, R_DrawFuzzColumnLow, R_DrawTranslatedColumnLow, R_DrawSpanLow}};
}

angle_t rw_normalangle;
int rw_angle1, rw_distance, rw_x, rw_stopx;
lighttable_t **walllights;
boolean segtextured, markfloor, markceiling;
struct wall_state {
    int *x, *stop;
    boolean *textured, *floor, *ceiling;
    side_t **side;
    line_t **line;
    short **free, *floorclip, *ceilingclip, *negone;
    int **translation, **heights;
    short **below, **above;
    int *scale, *top, *mid, *column, *y1, *y2, *inverse;
    byte **source, **light;
};
void BindWalls(struct wall_state *s) {
    *s = (struct wall_state){&rw_x, &rw_stopx, &segtextured, &markfloor, &markceiling,
        &sidedef, &linedef, &lastopening, floorclip, ceilingclip, negonearray,
        &texturetranslation, &textureheight, &mfloorclip, &mceilingclip,
        &spryscale, &sprtopscreen, &dc_texturemid, &dc_x, &dc_yl, &dc_yh,
        &dc_iscale, &dc_source, &dc_colormap};
}

int firstflat, lastflat, numflats, firstspritelump, lastspritelump, numspritelumps, numtextures;
int *texturewidthmask, *textureheight, *texturecompositesize;
short **texturecolumnlump;
unsigned short **texturecolumnofs;
int *flattranslation, *texturetranslation, *spritewidth, *spriteoffset, *spritetopoffset;
lighttable_t *colormaps;
int flatmemory, texturememory, spritememory;
struct material_state {
    int *first, *last, *flats, *start, *end, *images, *textures;
    int **mask, **height, **size;
    short ***lumps;
    unsigned short ***offsets;
    int **flat_ids, **texture_ids, **width, **left, **top;
    lighttable_t **maps;
    int *flat_bytes, *texture_bytes, *sprite_bytes;
    boolean *demo;
    int *sky, *areas, *sides, *sprites;
    spritedef_t **defs;
};
void BindMaterials(struct material_state *s) {
    *s = (struct material_state){&firstflat, &lastflat, &numflats,
        &firstspritelump, &lastspritelump, &numspritelumps, &numtextures,
        &texturewidthmask, &textureheight, &texturecompositesize,
        &texturecolumnlump, &texturecolumnofs, &flattranslation, &texturetranslation,
        &spritewidth, &spriteoffset, &spritetopoffset, &colormaps,
        &flatmemory, &texturememory, &spritememory, &demoplayback,
        &skytexture, &numsectors, &numsides, &numsprites, &sprites};
}

int pspritescale, pspriteiscale, numsprites, spryscale, sprtopscreen;
short negonearray[SCREENWIDTH], screenheightarray[SCREENWIDTH], *mfloorclip, *mceilingclip;
spritedef_t *sprites;
vissprite_t vissprites[MAXVISSPRITES], *vissprite_p, vsprsortedhead, overflowsprite;
struct sprite_state {
    boolean *modified;
    vissprite_t *items, **next, *head, *overflow;
    byte **translation, **ramps;
};
void BindSprites(struct sprite_state *s) {
    *s = (struct sprite_state){&modifiedgame, vissprites, &vissprite_p,
        &vsprsortedhead, &overflowsprite, &dc_translation, &translationtables};
}

byte *tinttable, *xlatab;
int dirtybox[4];
struct canvas_state {
    byte **video, **tint, **xla;
    int *dirty, *mouse, *threshold;
    float *acceleration;
};
void BindCanvas(struct canvas_state *s) {
    *s = (struct canvas_state){&I_VideoBuffer, &tinttable, &xlatab,
        dirtybox, &usemouse, &mouse_threshold, &mouse_acceleration};
}

#undef SCREENWIDTH
#undef SCREENHEIGHT
#define SCREENWIDTH 320
#define SCREENHEIGHT 200
#include "i_video.h"
#include "i_scale.h"
screen_mode_t mode_scale_1x, mode_scale_2x, mode_scale_3x, mode_scale_4x, mode_scale_5x;
screen_mode_t mode_stretch_1x, mode_stretch_2x, mode_stretch_3x, mode_stretch_4x, mode_stretch_5x;
screen_mode_t mode_squash_1x, mode_squash_2x, mode_squash_3x, mode_squash_4x, mode_squash_5x;

screen_mode_t *ScreenMode(int index) {
    static screen_mode_t *const modes[] = {
        &mode_scale_1x, &mode_scale_2x, &mode_scale_3x, &mode_scale_4x, &mode_scale_5x,
        &mode_stretch_1x, &mode_stretch_2x, &mode_stretch_3x, &mode_stretch_4x, &mode_stretch_5x,
        &mode_squash_1x, &mode_squash_2x, &mode_squash_3x, &mode_squash_4x, &mode_squash_5x
    };
    return modes[index];
}

int sfxVolume = 8, musicVolume = 8, snd_channels = 8;
struct mixer_state {
    int *count, *device, *episode, *map;
    const fixed_t *sine;
};
void BindMixer(struct mixer_state *s) {
    *s = (struct mixer_state){&snd_channels, &snd_musicdevice, &gameepisode, &gamemap, finesine};
}

#include "m_controls.h"
/* One address for each exported control. The order matches the Keys
 * record in ControlIO.def. The Controls module supplies all defaults. */
#define CONTROL_FIELDS(F) \
    F(key_right) F(key_left) F(key_up) F(key_down) F(key_strafeleft) F(key_straferight) \
    F(key_fire) F(key_use) F(key_strafe) F(key_speed) F(key_pause) F(key_message_refresh) \
    F(mousebfire) F(mousebstrafe) F(mousebforward) F(mousebjump) F(mousebstrafeleft) \
    F(mousebstraferight) F(mousebbackward) F(mousebuse) F(mousebprevweapon) F(mousebnextweapon) \
    F(joybfire) F(joybstrafe) F(joybuse) F(joybspeed) F(joybstrafeleft) F(joybstraferight) \
    F(joybjump) F(joybprevweapon) F(joybnextweapon) F(joybmenu) F(dclick_use) \
    F(key_flyup) F(key_flydown) F(key_flycenter) F(key_lookup) F(key_lookdown) F(key_lookcenter) \
    F(key_invleft) F(key_invright) F(key_useartifact) F(key_jump) F(key_arti_all) F(key_arti_health) \
    F(key_arti_poisonbag) F(key_arti_blastradius) F(key_arti_teleport) F(key_arti_teleportother) \
    F(key_arti_egg) F(key_arti_invulnerability) F(key_usehealth) F(key_invquery) F(key_mission) \
    F(key_invpop) F(key_invkey) F(key_invhome) F(key_invend) F(key_invuse) F(key_invdrop) \
    F(key_weapon1) F(key_weapon2) F(key_weapon3) F(key_weapon4) F(key_weapon5) F(key_weapon6) \
    F(key_weapon7) F(key_weapon8) F(key_prevweapon) F(key_nextweapon) F(key_map_north) \
    F(key_map_south) F(key_map_east) F(key_map_west) F(key_map_zoomin) F(key_map_zoomout) \
    F(key_map_toggle) F(key_map_maxzoom) F(key_map_follow) F(key_map_grid) F(key_map_mark) \
    F(key_map_clearmark) F(key_menu_activate) F(key_menu_up) F(key_menu_down) F(key_menu_left) \
    F(key_menu_right) F(key_menu_back) F(key_menu_forward) F(key_menu_confirm) F(key_menu_abort) \
    F(key_menu_help) F(key_menu_save) F(key_menu_load) F(key_menu_volume) F(key_menu_detail) \
    F(key_menu_qsave) F(key_menu_endgame) F(key_menu_messages) F(key_menu_qload) F(key_menu_quit) \
    F(key_menu_gamma) F(key_menu_incscreen) F(key_menu_decscreen) F(key_menu_screenshot) \
    F(key_demo_quit) F(key_spy) F(key_multi_msg)

#define DECLARE_KEY(name) int name;
CONTROL_FIELDS(DECLARE_KEY)
int key_multi_msgplayer[8];
#define KEY_ADDRESS(name) &name,
int **ControlAddresses(void) {
    static int *const keys[] = { CONTROL_FIELDS(KEY_ADDRESS) key_multi_msgplayer };
    return (int **)keys;
}
#undef KEY_ADDRESS
#undef DECLARE_KEY
#undef CONTROL_FIELDS

char *configdir;
char **ConfigDirectory(void) { return &configdir; }

/* Heads-up display and input. The language module owns the text widgets. */
extern int showMessages;
extern char *chat_macros[], *player_names[], *mapnames[], *mapnames_commercial[];
patch_t *hu_font[63];
char chat_char;
boolean chat_on, message_dontfuckwithme;
struct hud_bindings {
    patch_t **font;
    boolean *chat, *urgent; int *visible; boolean *automap; int *episode, *map;
    GameMission_t *mission; int *refresh, *broadcast, *direct;
    char **macros, **names, **titles, **commercial;
};
void GetHud(struct hud_bindings *h)
{
    *h = (struct hud_bindings){hu_font, &chat_on, &message_dontfuckwithme, &showMessages,
        &automapactive, &gameepisode, &gamemap, &gamemission, &key_message_refresh, &key_multi_msg,
        key_multi_msgplayer, chat_macros, player_names, mapnames, mapnames_commercial};
}
byte *PlayerChat(int i) { return &players[i].cmd.chatchar; }

extern const char *const DoomFinaleText[22], *const DoomCastNames[17];
extern gameaction_t gameaction;
int finalestage, castnum, casttics, castframes, castonmelee;
unsigned finalecount;
boolean castdeath, castattacking;
state_t *caststate;
char *finaletext, *finaleflat;
struct finale_bindings {
    gameaction_t *action;
    gamestate_t *state, *wipe;
    boolean *view, *map;
    GameMission_t *mission;
    int *episode, *level, *stage;
    unsigned *count;
    char **text, **flat;
    const char *const *stories, *const *names;
    int *actor, *tics, *frames, *melee;
    boolean *death, *attacking;
    state_t **current;
    mobjinfo_t *actors;
    spritedef_t **sprites;
    int *first;
    patch_t **font;
    byte **video;
};
void BindFinale(struct finale_bindings *f)
{
    *f = (struct finale_bindings){&gameaction, &gamestate, &wipegamestate, &viewactive,
        &automapactive, &gamemission, &gameepisode, &gamemap, &finalestage, &finalecount,
        &finaletext, &finaleflat, DoomFinaleText, DoomCastNames, &castnum, &casttics,
        &castframes, &castonmelee, &castdeath, &castattacking, &caststate, mobjinfo,
        &sprites, &firstspritelump, hu_font, &I_VideoBuffer};
}
int PlayerButtons(int i) { return players[i].cmd.buttons; }

fixed_t swingx, swingy, bulletslope;
fixed_t *SwingX(void) { return &swingx; }
fixed_t *SwingY(void) { return &swingy; }
fixed_t *BulletSlope(void) { return &bulletslope; }

extern const char *const DoomPickupText[40];
int maxammo[NUMAMMO], clipammo[NUMAMMO];
int *AmmoLimits(void) { return maxammo; }
int *AmmoClips(void) { return clipammo; }
const char *const *PickupText(void) { return DoomPickupText; }
int GameSkill(void) { return gameskill; }
int DeathMatch(void) { return deathmatch; }
int AutomapActive(void) { return automapactive; }

mapthing_t itemrespawnque[ITEMQUESIZE];
int itemrespawntime[ITEMQUESIZE], iquehead, iquetail;

struct actor_data {
    mapthing_t *queue;
    int *times, *head, *tail;
    mapthing_t **next, *death_starts, *players;
    boolean *no_monsters, *respawn;
    int *kills, *items;
};
void BindActors(struct actor_data *a)
{
    *a = (struct actor_data){itemrespawnque, itemrespawntime, &iquehead, &iquetail,
        &deathmatch_p, deathmatchstarts, playerstarts, &nomonsters, &respawnmonsters,
        &totalkills, &totalitems};
}
mobjinfo_t *ActorInfo(int i) { return &mobjinfo[i]; }

int numvertexes, numsegs, numsectors, numsubsectors, numnodes, numlines, numsides;
vertex_t *vertexes;
seg_t *segs;
sector_t *sectors;
subsector_t *subsectors;
node_t *nodes;
line_t *lines;
side_t *sides;
int bmapwidth, bmapheight, bmaporgx, bmaporgy;
short *blockmap, *blockmaplump;
mobj_t **blocklinks;
byte *rejectmatrix;
mapthing_t deathmatchstarts[MAX_DM_STARTS], *deathmatch_p, playerstarts[MAXPLAYERS];

struct level_data {
    int *vertices, *segments, *areas, *leaves, *nodes, *lines, *sides;
    vertex_t **vertex_base;
    seg_t **segment_base;
    sector_t **sector_base;
    subsector_t **leaf_base;
    node_t **node_base;
    line_t **line_base;
    side_t **side_base;
    byte **reject;
    int *bodies, *secrets, *frags, *par;
    boolean *precache;
    char **names;
};
void BindLevel(struct level_data *g)
{
    *g = (struct level_data){&numvertexes, &numsegs, &numsectors, &numsubsectors,
        &numnodes, &numlines, &numsides, &vertexes, &segs, &sectors, &subsectors,
        &nodes, &lines, &sides, &rejectmatrix, &bodyqueslot, &totalsecret,
        &wminfo.maxfrags, &wminfo.partime, &precache, sprnames};
}
vertex_t *VertexAt(int i) { return &vertexes[i]; }

#include "p_saveg.h"
FILE *save_stream;
boolean savegame_error;
struct save_data {
    FILE **stream;
    char **directory;
    boolean *error;
    skill_t *skill;
    int *episode, *map, *time, *areas, *lines;
    boolean *active;
    actionf_p1 actions[7];
};
void BindSave(struct save_data *s)
{
    *s = (struct save_data){&save_stream, &savegamedir, &savegame_error,
        &gameskill, &gameepisode, &gamemap, &leveltime, &numsectors, &numlines,
        playeringame, {(actionf_p1)T_MoveCeiling, (actionf_p1)T_VerticalDoor,
        (actionf_p1)T_MoveFloor, (actionf_p1)T_PlatRaise, (actionf_p1)T_LightFlash,
        (actionf_p1)T_StrobeFlash, (actionf_p1)T_Glow}};
}

boolean levelTimer;
int levelTimeCount;
short numlinespecials;
line_t *linespeciallist[64];
struct special_data {
    boolean *timer;
    int *remaining, *limit, *time, *secrets, *areas, *lines, *flats;
    short *count;
    line_t **scrolling;
    int **textures, **pictures;
};
void BindSpecials(struct special_data *s)
{
    *s = (struct special_data){&levelTimer, &levelTimeCount, &timelimit, &leveltime,
        &totalsecret, &numsectors, &numlines, &numflats, &numlinespecials,
        linespeciallist, &texturetranslation, &flattranslation};
}
actionf_p1 FloorAction(void) { return (actionf_p1)T_MoveFloor; }
int GameTick(void) { return gametic; }
int Episode(void) { return gameepisode; }
int FastMonsters(void) { return fastparm; }

#include "am_map.h"
boolean automapactive;
cheatseq_t cheat_amap = CHEAT("iddt", 0);
struct automap_data {
    boolean *active, *view, *demo;
    byte **video;
    cheatseq_t *code;
    int *east, *west, *north, *south, *zoom_in, *zoom_out, *toggle, *max_zoom;
    int *follow, *grid, *mark, *clear;
};
void BindAutomap(struct automap_data *a)
{
    *a = (struct automap_data){&automapactive, &viewactive, &singledemo, &I_VideoBuffer,
        &cheat_amap, &key_map_east, &key_map_west, &key_map_north, &key_map_south,
        &key_map_zoomin, &key_map_zoomout, &key_map_toggle, &key_map_maxzoom,
        &key_map_follow, &key_map_grid, &key_map_mark, &key_map_clearmark};
}

byte *st_backing_screen;
cheatseq_t cheat_mus = CHEAT("idmus", 2), cheat_god = CHEAT("iddqd", 0);
cheatseq_t cheat_ammo = CHEAT("idkfa", 0), cheat_ammonokey = CHEAT("idfa", 0);
cheatseq_t cheat_noclip = CHEAT("idspispopd", 0), cheat_commercial_noclip = CHEAT("idclip", 0);
cheatseq_t cheat_powerup[7] = {
    CHEAT("idbeholdv", 0), CHEAT("idbeholds", 0), CHEAT("idbeholdi", 0),
    CHEAT("idbeholdr", 0), CHEAT("idbeholda", 0), CHEAT("idbeholdl", 0),
    CHEAT("idbehold", 0)
};
cheatseq_t cheat_choppers = CHEAT("idchoppers", 0), cheat_clev = CHEAT("idclev", 2);
cheatseq_t cheat_mypos = CHEAT("idmypos", 0);
extern const char *const DoomStatusText[12];
struct bar_data {
    byte **screen;
    const char *const *text;
    GameMission_t *mission;
    cheatseq_t *god, *ammo, *keys, *music, *clip, *clip2, *powers[7], *saw, *pos, *warp;
};
void BindStatus(struct bar_data *s)
{
    *s = (struct bar_data){&st_backing_screen, DoomStatusText, &gamemission,
        &cheat_god, &cheat_ammonokey, &cheat_ammo, &cheat_mus, &cheat_noclip,
        &cheat_commercial_noclip, {cheat_powerup, cheat_powerup+1, cheat_powerup+2,
        cheat_powerup+3, cheat_powerup+4, cheat_powerup+5, cheat_powerup+6},
        &cheat_choppers, &cheat_mypos, &cheat_clev};
}

/* Menu state shared with input, rendering, configuration and the HUD. */
int showMessages = 1, mouseSensitivity = 5, detailLevel, screenblocks = 10, quickSaveSlot;
boolean menuactive, inhelpscreens;
short skullAnimCounter, whichSkull;
extern const char *const DoomMenuText[22];
struct menu_data {
    int *messages, *sensitivity, *detail, *blocks, *quick;
    boolean *active, *help;
    short *timer, *skull;
    boolean *chat, *urgent;
    int *vanilla, *gamma, *sfx, *music;
    boolean *demo, *testing, *dev, *user;
    gamestate_t *state;
    GameMission_t *mission;
    const char *const *text;
    char **quit1, **quit2;
    patch_t **font;
};
void BindMenus(struct menu_data *m)
{
    *m = (struct menu_data){&showMessages, &mouseSensitivity, &detailLevel, &screenblocks,
        &quickSaveSlot, &menuactive, &inhelpscreens, &skullAnimCounter, &whichSkull,
        &chat_on, &message_dontfuckwithme, &vanilla_keyboard_mapping, &usegamma, &sfxVolume,
        &musicVolume, &demoplayback, &testcontrols, &devparm, &usergame, &gamestate,
        &gamemission, DoomMenuText, doom1_endmsg, doom2_endmsg, hu_font};
}

/* Public storage used by the game, renderer, menus and network loop. */
gamestate_t gamestate;
gameaction_t gameaction;
skill_t gameskill;
int gameepisode, gamemap, timelimit, deathmatch;
boolean respawnmonsters, paused, sendpause, sendsave, usergame, timingdemo, nodrawers;
boolean viewactive, netgame, playeringame[MAXPLAYERS];
player_t players[MAXPLAYERS];
int consoleplayer, displayplayer, levelstarttic, totalkills, totalitems, totalsecret;
boolean demorecording, longtics, lowres_turn, demoplayback, netdemo, singledemo;
byte *demobuffer, *demo_p, *demoend;
boolean precache = true, testcontrols;
int testcontrols_mousespeed;
wbstartstruct_t wminfo;
fixed_t forwardmove[2] = {25,50}, sidemove[2] = {24,40}, angleturn[3] = {640,1280,320};
int mousex, mousey, bodyqueslot;
int PendingTurn(void) { return mousex; }
int vanilla_savegame_limit = 1, vanilla_demo_limit = 1;

struct game_bindings {
    gameaction_t *action;
    gamestate_t *state, *wipe;
    skill_t *skill;
    int *episode, *map;
    boolean *respawn, *paused, *send_pause, *send_save, *user, *timing, *no_draw, *view;
    int *dm;
    boolean *net, *active;
    int *local, *display, *start, *kills, *items, *secrets;
    boolean *recording, *long_tics, *low, *playback, *net_demo, *single;
    byte **buffer, **cursor, **end;
    boolean *cache, *test;
    int *speed;
    wbstartstruct_t *results;
    int *forward, *side, *turn, *dx, *dy, *bodies, *save_limit, *demo_limit;
    GameMission_t *mission;
    boolean *automap, *respawn_flag, *fast, *no_monsters, *single_tics;
    int *time, *tic, *dup;
    ticcmd_t **commands;
    int *sensitivity, *sky_flat, *sky, *random;
    boolean *resize;
    const fixed_t *sine, *tangent;
    char **names;
};
void BindGame(struct game_bindings *g)
{
    *g = (struct game_bindings){
        &gameaction, &gamestate, &wipegamestate, &gameskill, &gameepisode, &gamemap,
        &respawnmonsters, &paused, &sendpause, &sendsave, &usergame, &timingdemo,
        &nodrawers, &viewactive, &deathmatch, &netgame, playeringame, &consoleplayer,
        &displayplayer, &levelstarttic, &totalkills, &totalitems, &totalsecret,
        &demorecording, &longtics, &lowres_turn, &demoplayback, &netdemo, &singledemo,
        &demobuffer, &demo_p, &demoend, &precache, &testcontrols, &testcontrols_mousespeed,
        &wminfo, forwardmove, sidemove, angleturn, &mousex, &mousey, &bodyqueslot,
        &vanilla_savegame_limit, &vanilla_demo_limit, &gamemission, &automapactive,
        &respawnparm, &fastparm, &nomonsters, &singletics, &leveltime, &gametic, &ticdup,
        &netcmds, &mouseSensitivity, &skyflatnum, &skytexture, &rndindex, &setsizeneeded,
        finesine, finetangent, player_names};
}

/* Public startup variables and addresses of settings shared across modules. */
char *savegamedir, *iwadfile, *pagename;
char wadfile[1024], mapdir[1024], title[128];
boolean devparm, nomonsters, respawnparm, fastparm, autostart;
boolean advancedemo, storedemo, bfgedition, main_loop_started;
skill_t startskill;
int startepisode, startmap, startloadgame, demosequence, pagetic, show_endoom = 1;
gamestate_t wipegamestate = GS_DEMOSCREEN;
extern const char *const DoomStartupText[], *const DoomVersionKeys[], *const DoomVersionLabels[];
struct startup_data {
    char **savedir, **iwad, **page, **description, **config;
    boolean *dev, *auto_start, *advance, *store, *bfg, *started;
    skill_t *skill;
    int *episode, *map, *load, *sequence, *ticks, *endoom;
    GameMode_t *mode;
    GameVersion_t *version;
    boolean *modified, *help, *menu, *visible, *saver, *drone;
    int *height, *width, *x, *y, *sfx, *music, *messages, *blocks, *detail;
    int *channels, *limit, *keys;
    char **macros;
    unsigned *count;
    const char *const *text, *const *versions, *const *labels;
};
void BindStartup(struct startup_data *d)
{
    *d = (struct startup_data){
        &savegamedir, &iwadfile, &pagename, &gamedescription, &configdir,
        &devparm, &autostart, &advancedemo, &storedemo, &bfgedition, &main_loop_started,
        &startskill, &startepisode, &startmap, &startloadgame, &demosequence,
        &pagetic, &show_endoom, &gamemode, &gameversion, &modifiedgame,
        &inhelpscreens, &menuactive, &screenvisible, &screensaver_mode, &drone,
        &viewheight, &scaledviewwidth, &viewwindowx, &viewwindowy, &sfxVolume,
        &musicVolume, &showMessages, &screenblocks, &detailLevel, &snd_channels,
        &timelimit, key_multi_msgplayer, chat_macros, &numlumps,
        DoomStartupText, DoomVersionKeys, DoomVersionLabels};
}


/* Writable state that the weapon, enemy and rendering modules all share. */
state_t states[NUMSTATES];
mobjinfo_t mobjinfo[NUMMOBJTYPES];
char *sprnames[NUMSPRITES+1];
char **SpriteNames(void) { return sprnames; }
