/* Link once with the C game and once with each set of ported objects.
 * Use the real game headers to catch layout, linkage and calling convention
 * errors. Keep the transcript independent of addresses and wall time. */
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <stddef.h>
#include <string.h>
#include "doomgeneric.h"
#include "doomdef.h"
#include "doomstat.h"
#include "d_event.h"
#include "d_main.h"
#include "d_loop.h"
#include "d_mode.h"
#include "d_items.h"
#include "d_iwad.h"
#include "dstrings.h"
#include "f_wipe.h"
#include "f_finale.h"
#include "hu_lib.h"
#include "hu_stuff.h"
#include "v_video.h"
#include "m_argv.h"
#include "m_bbox.h"
#include "m_cheat.h"
#include "am_map.h"
#include "m_fixed.h"
#include "m_misc.h"
#include "tables.h"
#include "m_random.h"
#include "memio.h"
#include "i_timer.h"
#include "i_system.h"
#include "r_local.h"
#include "r_state.h"
#include "r_sky.h"
#include "z_zone.h"
#include "p_local.h"
#include "p_setup.h"
#include "w_file.h"
#include "w_wad.h"
#include "sha1.h"
#include "w_checksum.h"
#include "sounds.h"
#include "s_sound.h"
#include "st_lib.h"
#include "st_stuff.h"
#include "wi_stuff.h"
#include "statdump.h"
#include "w_main.h"
#include "i_video.h"
#include "i_scale.h"
#include "doomkeys.h"
#include "m_config.h"
#include "m_controls.h"
#include "m_menu.h"
#include "g_game.h"
#include "i_cdmus.h"
#include "i_endoom.h"
#include "i_joystick.h"
#include "i_sound.h"
#include "p_saveg.h"
#include "save_control.h"
#include "definitions.h"

#if UINTPTR_MAX == 0xffffffff
/* The expected sizes and offsets describe records with 64-bit pointers. */
#define _Static_assert(...) _Static_assert(sizeof(void *) == 4, "pointer size")
#endif
_Static_assert(sizeof(player_t) == 328 && offsetof(player_t, viewz) == 28, "player ABI");
_Static_assert(sizeof(line_t) == 88 && offsetof(line_t, frontsector) == 56, "line ABI");
_Static_assert(offsetof(mobj_t, player) == 192 && offsetof(mobj_t, flags) == 160, "actor ABI");
_Static_assert(sizeof(wad_file_t) == 24 && sizeof(thinker_t) == 24, "pointer ABI");
_Static_assert(MT_BLOOD == 38 && S_GIBS == 895 && sfx_noway == 81, "map constants");
_Static_assert(sizeof(sector_t) == 128 && offsetof(sector_t, lines) == 120, "sector ABI");
_Static_assert(MT_TFOG == 39 && MT_TELEPORTMAN == 41 && sfx_telept == 35 && exe_final == 7,
               "teleport constants");
_Static_assert(PU_LEVSPEC == 6 && GLOWSPEED == 8 && STROBEBRIGHT == 5 && SLOWDARK == 35,
               "lighting constants");
_Static_assert(sizeof(fireflicker_t) == 48 && sizeof(lightflash_t) == 56 &&
               sizeof(strobe_t) == 56 && sizeof(glow_t) == 48, "light thinkers");
_Static_assert(sizeof(node_t) == 52 && sizeof(subsector_t) == 16 &&
               sizeof(seg_t) == 56 && offsetof(mobj_t, subsector) == 88, "sight ABI");
_Static_assert(sizeof(lumpinfo_t) == 40 && sizeof(sha1_context_t) == 92, "directory ABI");
_Static_assert(sizeof(plat_t) == 72 && sizeof(ceiling_t) == 72 && sizeof(side_t) == 24,
               "platform and ceiling ABI");
_Static_assert(MAXPLATS == 30 && MAXCEILINGS == 30 && sfx_stnmov == 22 &&
               sfx_pstart == 18 && sfx_pstop == 19 && TICRATE * PLATWAIT == 105,
               "platform and ceiling constants");

static uint32_t ticks;
static unsigned frames_presented;
static int desktop;
int DoomDesktop(void) { return desktop; }
static int reject_save;
int DoomCheckFile(FILE *f) { (void)f; return !reject_save; }
void DG_Init(void) {}
void DG_DrawFrame(void) { ++frames_presented; }
void DG_SleepMs(uint32_t ms) { ticks += ms; }
uint32_t DG_GetTicksMs(void) { return ticks; }
static struct { int down; unsigned char code; } keys[32];
static int queued, next_key;
int DG_GetKey(int *pressed, unsigned char *key)
{
    if (next_key == queued) return 0;
    *pressed = keys[next_key].down;
    *key = keys[next_key++].code;
    return 1;
}

extern void I_GetEvent(void);
extern void I_InitInput(void);
static void key(int down, int code)
{
    keys[queued].down = down;
    keys[queued++].code = code;
}
static void poll_keys(void)
{
    I_GetEvent();
    event_t *e;
    while ((e = D_PopEvent()) != NULL)
        printf("key %d %d %d %d\n", next_key, e->type, e->data1, e->data2);
    if (next_key == queued) queued = next_key = 0;
}
static void keyboard(void)
{
    printf("identity %d %d %d %d %d %d\n", gamemode, gamemission, gameversion,
           gamedescription == NULL, modifiedgame, vanilla_keyboard_mapping);
    I_InitInput();
    key(1, KEY_RSHIFT);
    poll_keys();
    for (int c = 0; c < 256; c++) {
        key(1, c);
        if (queued == 16) poll_keys();
    }
    key(0, KEY_RSHIFT);
    key(1, 'a');
    key(0, KEY_RSHIFT);
    key(1, 'b');
    key(0, 0);
    key(1, 0xff);
    for (int i = 0; i < 4; ++i) poll_keys();
}

void DG_SetWindowTitle(const char *title) { (void)title; }

static void fixed(void)
{
    /* Avoid abs(INT_MIN), which has no defined C result. */
    int values[] = {INT_MIN + 1, -65537, -65536, -16384, -16383, -3, -1, 0,
                    1, 3, 16383, 16384, 65536, 65537, INT_MAX};
    for (int i = 0; i < 15; i++)
        for (int j = 0; j < 15; j++) {
            int a = values[i], b = values[j];
            printf("fixed %d %d %d %d\n", a, b, FixedMul(a,b), FixedDiv(a,b));
        }
    int box[4];
    M_ClearBox(box);
    for (int i = 0; i < 15; i++) {
        M_AddToBox(box, values[i], values[14-i]);
        printf("bounds %d %d %d %d\n", box[0], box[1], box[2], box[3]);
    }
}

static void input(void)
{
    for (int round = 0; round < 8; round++) {
        for (int i = 0; i < 63; i++) {
            event_t ev = {ev_joystick, round, i, 100-i, -i};
            D_PostEvent(&ev);
        }
        event_t *ev;
        while ((ev = D_PopEvent()) != NULL)
            printf("event %d %d %d %d %d\n", ev->type, ev->data1, ev->data2,
                   ev->data3, ev->data4);
    }
    cheatseq_t code = CHEAT("idclev", 2);
    for (const char *p = "idcidclev21idclev34"; *p; p++) {
        if (cht_CheckCheat(&code, *p)) {
            char out[3] = {0};
            cht_GetParam(&code, out);
            printf("cheat %s\n", out);
        }
    }
    M_ClearRandom();
    for (int i = 0; i < 600; i++) {
        int p = P_Random();
        int m = i % 2 ? M_Random() : -1;
        printf("rng %d %d\n", p, m);
    }
    M_ClearRandom();
    printf("reset %d\n", P_Random());
    ticks = UINT32_MAX - 1;
    I_InitTimer();
    I_WaitVBL(1);
    printf("start %d\n", I_GetTimeMS());
    for (int i = 0; i < 100; i++) {
        I_Sleep(29);
        printf("clock %d %d\n", I_GetTime(), I_GetTimeMS());
    }
}

static void modes(void)
{
    for (int m = -1; m <= none; m++) {
        printf("mission %d %s %d\n", m, D_GameMissionString(m), D_IsEpisodeMap(m));
        for (int v = -1; v <= exe_strife_1_31 + 1; v++)
            printf("version %d %d %d\n", m, v, D_ValidGameVersion(m, v));
        for (int mode = 0; mode <= indetermined; mode++) {
            printf("mode %d %d %d %d\n", m, mode, D_ValidGameMode(m, mode),
                   D_GetNumEpisodes(m, mode));
            for (int ep = 0; ep <= 7; ep++) {
                unsigned long long mask = 0;
                for (int map = 0; map <= 61; map++)
                    if (D_ValidEpisodeMap(m, mode, ep, map)) mask |= 1ULL << map;
                printf("episode %d %d %d %llx\n", m, mode, ep, mask);
            }
        }
    }
}

static byte screen[SCREENWIDTH * SCREENHEIGHT];
static byte maps[32*256], flat[4096], light[256];

static void frame(const char *stage)
{
    unsigned h = 0;
    for (size_t i = 0; i < sizeof(screen); i++) h = 33*h + screen[i];
    printf("%s %08x %d %d %d %d\n", stage, h, dc_yl, dc_yh, ds_x1, ds_x2);
}

static void render(void)
{
    I_VideoBuffer = screen;
    colormaps = maps;
    for (size_t i = 0; i < sizeof(screen); i++) screen[i] = i * 71 + i / 17;
    for (size_t i = 0; i < sizeof(maps); i++) maps[i] = i * 31;
    for (size_t i = 0; i < sizeof(flat); i++) flat[i] = i * 19 + i / 11;
    for (int i = 0; i < 256; i++) light[i] = 255-i;

    viewheight = 128;
    centery = 64;
    scaledviewwidth = 256;
    R_InitBuffer(scaledviewwidth, viewheight);
    R_InitSkyMap();
    printf("window %d %d %d\n", viewwindowx, viewwindowy, skytexturemid);
    R_InitTranslationTables();
    dc_source = ds_source = flat;
    dc_colormap = ds_colormap = light;
    dc_translation = translationtables + 256;
    dc_x = 19;
    dc_yl = 0;
    dc_yh = 127;
    dc_iscale = 65536;
    dc_texturemid = 64 * 65536;
    R_DrawColumnLow();
    frame("wall");
    dc_x++;
    R_DrawTranslatedColumnLow();
    frame("player");
    dc_x++;
    R_DrawFuzzColumnLow();
    frame("fuzz");
    dc_yl = 20;
    dc_yh = 19;
    R_DrawColumn();
    frame("empty");
    ds_y = 33;
    ds_x1 = 3;
    ds_x2 = 97;
    ds_xfrac = 0x12345678;
    ds_yfrac = -12345;
    ds_xstep = -456789;
    ds_ystep = 654321;
    R_DrawSpanLow();
    frame("span");
}

static int calls;
static thinker_t extra;
extern void P_RunThinkers(void);

static void count_tick(void *self) { (void)self; calls++; }
static void append_tick(void *self)
{
    calls += 10;
    P_RemoveThinker(self);
    extra.function.acp1 = count_tick;
    P_AddThinker(&extra);
}

static void ticker(void)
{
    P_InitThinkers();
    thinker_t *first = Z_Malloc(sizeof(*first), PU_STATIC, NULL);
    first->function.acp1 = append_tick;
    P_AddThinker(first);
    for (int i = 0; i < 3; i++) {
        P_RunThinkers();
        printf("think %d %d %d\n", i, calls, thinkercap.next == &extra);
    }
}

static void wad_io(char *path)
{
    wad_file_t *file = W_OpenFile(path);
    if (!file) exit(2);
    unsigned char bytes[8] = {0};
    size_t n = W_Read(file, 0, bytes, 4);
    printf("wad %u %d %zu %s\n", file->length, file->mapped == NULL, n, bytes);
    n = W_Read(file, file->length - 3, bytes, sizeof(bytes));
    printf("short %zu %u %u %u\n", n, bytes[0], bytes[1], bytes[2]);
    W_CloseFile(file);
}

static void memory_io(void)
{
    unsigned char pattern[3099], dst[16] = {0};
    for (size_t i = 0; i < sizeof(pattern); i++) pattern[i] = i * 17 + 5;
    MEMFILE *out = mem_fopen_write();
    size_t items = mem_fwrite(pattern, 3, 1033, out);
    printf("grow %zu %ld\n", items, mem_ftell(out));
    int rc = mem_fseek(out, -2, MEM_SEEK_END);
    mem_fwrite(pattern, 1, 2, out);
    void *buf;
    size_t n;
    mem_get_buf(out, &buf, &n);
    MEMFILE *in = mem_fopen_read(buf, n);
    printf("rewrite %d %zu %d\n", rc, n, memcmp(pattern, buf, n - 2) == 0);
    mem_fseek(in, 3080, MEM_SEEK_SET);
    mem_fseek(in, 8, MEM_SEEK_CUR);
    items = mem_fread(dst, 2, 8, in);
    printf("read %zu %ld %u %u %u\n", items, mem_ftell(in), dst[0], dst[8], dst[9]);
    rc = mem_fseek(in, 0, MEM_SEEK_END);
    printf("eof %d %ld\n", rc, mem_ftell(in));
    mem_fclose(in);
    mem_fclose(out);
}

static void transitions(void)
{
    V_UseBuffer(screen);
    for (int kind = wipe_ColorXForm; kind <= wipe_Melt; kind++) {
        wipe_StartScreen(0, 0, SCREENWIDTH, SCREENHEIGHT);
        for (size_t i = 0; i < sizeof(screen); i++) screen[i] ^= 0xff;
        wipe_EndScreen(0, 0, SCREENWIDTH, SCREENHEIGHT);
        int done = 0;
        for (int i = 0; !done && i < 64; i++) {
            done = wipe_ScreenWipe(kind, 0, 0, SCREENWIDTH, SCREENHEIGHT,
                                   kind == wipe_Melt ? 3 : 29);
            frame(kind == wipe_Melt ? "melt" : "fade");
        }
        if (!done) exit(3);
    }
    V_RestoreBuffer();
}

extern boolean P_TraverseIntercepts(traverser_t, fixed_t);
extern boolean PIT_AddLineIntercepts(line_t *);
extern boolean earlyout;
static int hits_seen, stop_at;

static boolean visit_hit(intercept_t *hit)
{
    int index = hit->isaline ? (int)(hit->d.line-lines) : hit->d.thing->health;
    printf("hit %d %d %d %d\n", hits_seen, hit->frac, hit->isaline, index);
    return ++hits_seen != stop_at;
}

static void paths(void)
{
    _Static_assert(sizeof(intercept_t) == 16 && MAXINTERCEPTS == 189
                   && offsetof(sector_t, thinglist) == 96 && offsetof(mobj_t, radius) == 104,
                   "blockmap ABI");
    const int u = FRACUNIT;
    vertex_t vertices[] = {{0,0}, {0,128*u}, {128*u,128*u}, {128*u,0}, {0,0}};
    line_t walls[6] = {0};
    sector_t rooms[2] = {{.floorheight=3*u, .ceilingheight=112*u},
                         {.floorheight=-4*u, .ceilingheight=98*u}};
    subsector_t leaf = {.sector=rooms};
    mobj_t *heads[4] = {0};
    short lists[] = {4,7,10,13, 0,1,-1, 1,2,-1, 3,0,-1, 2,3,-1};
    subsectors = &leaf;
    lines = walls;
    blockmap = blockmaplump = lists;
    blocklinks = heads;
    bmapwidth = bmapheight = 2;
    bmaporgx = bmaporgy = 0;
    int bounds[4] = {80*u, 30*u, -u, 52*u};
    for (int i = 0; i < 6; ++i) {
        line_t *w = &walls[i];
        w->v1 = &vertices[i < 4 ? i : i-4];
        w->v2 = &vertices[i < 4 ? i+1 : i-2];
        w->dx = w->v2->x - w->v1->x;
        w->dy = w->v2->y - w->v1->y;
        w->slopetype = i < 4 ? (i%2 ? ST_HORIZONTAL : ST_VERTICAL)
                              : (i == 4 ? ST_POSITIVE : ST_NEGATIVE);
        w->frontsector = &rooms[i%2];
        w->backsector = &rooms[1-i%2];
        if (i == 3) { w->sidenum[1] = -1; w->backsector = NULL; }
        P_LineOpening(w);
        printf("opening %d %d %d %d %d %d\n", i, opentop, openbottom, openrange,
               lowfloor, P_BoxOnLineSide(bounds, w));
        divline_t d;
        P_MakeDivline(w, &d);
        for (int j = -3; j <= 5; ++j) {
            int x = j*32*u, y = j*j*7*u-1;
            divline_t ray = {x,y, (4-j)*19*u, (1+j)*23*u};
            printf("side %d %d %d %d %d %d\n", i, j, P_PointOnLineSide(x,y,w),
                   P_PointOnDivlineSide(x,y,&d), P_AproxDistance(x,y), P_InterceptVector(&ray,&d));
        }
    }
    mobj_t a[4] = {0};
    for (int i = 0; i < 4; ++i) {
        a[i].x = (i < 2 ? 64 : 160)*u;
        a[i].y = 64*u;
        a[i].radius = 10*u;
        a[i].health = 10+i;
        a[i].flags = i == 2 ? MF_NOSECTOR : i == 3 ? MF_NOBLOCKMAP : 0;
        P_SetThingPosition(a+i);
    }
    printf("links %d %d %d %d %d\n", heads[0] == a+1, a[0].bprev == a+1,
           rooms[0].thinglist == a+3, a[2].subsector == &leaf, a[3].snext == a+1);
    for (int trial = 0; trial < 8; ++trial) {
        int x = trial == 1 ? 217 : trial == 7 ? 120 : 0;
        int y = trial == 2 ? 224 : trial == 3 ? 0 : 64;
        int endx = trial == 1 ? 1 : trial == 7 ? 132 : 224;
        int endy = trial == 4 ? 208 : 64;
        hits_seen = 0;
        stop_at = trial == 5 ? 2 : 0;
        walls[2].backsector = trial == 6 ? NULL : &rooms[1];
        int flags = PT_ADDLINES | PT_ADDTHINGS | (trial == 6 ? PT_EARLYOUT : 0);
        int ok = P_PathTraverse(x*u, y*u, endx*u, endy*u, flags, visit_hit);
        printf("path %d %d %d %d %d %d\n", trial, ok, hits_seen,
               (int)(intercept_p-intercepts), trace.x, trace.y);
    }
    P_UnsetThingPosition(a+1);
    printf("unlink %d %d %d\n", heads[0] == a, !a[0].bprev, a[3].snext == a);
    P_UnsetThingPosition(a+3);
    P_UnsetThingPosition(a+2);
    P_UnsetThingPosition(a);
    printf("empty-grid %d %d %d\n", !rooms[0].thinglist, !heads[0], !heads[1]);

    // Equal fractions keep insertion order, then stop at the range limit.
    intercepts[0] = (intercept_t){.frac=300, .isaline=true, .d.line=walls};
    intercepts[1] = (intercept_t){.frac=100, .isaline=true, .d.line=walls+1};
    intercepts[2] = (intercept_t){.frac=100, .isaline=true, .d.line=walls+2};
    intercept_p = intercepts+3;
    hits_seen = stop_at = 0;
    P_TraverseIntercepts(visit_hit, 150);
    printf("limited %d %d %d %d\n", hits_seen, intercepts[0].frac, intercepts[1].frac, intercepts[2].frac);

    // The original 128-entry table spilled into the opening variables.
    trace = (divline_t){8*u,64*u,200*u,0};
    earlyout = false;
    intercept_p = intercepts;
    for (int i = 0; i < 132; ++i) PIT_AddLineIntercepts(&walls[2]);
    printf("legacy-hit %d %d %d %d %d\n", (int)(intercept_p-intercepts), lowfloor,
           openbottom, opentop == (int)(uintptr_t)&walls[2], openrange);
    intercept_p = intercepts;
    subsectors = NULL;
    lines = NULL;
    blockmap = blockmaplump = NULL;
    blocklinks = NULL;
    bmapwidth = bmapheight = 0;
}

static void teleports(void)
{
    // Two sectors with the same tag, but only the second has a destination.
    sector_t areas[2] = {0};
    subsector_t sub = {0};
    line_t line = {0};
    mobj_t *block = NULL;
    subsectors = &sub;
    sub.sector = &areas[1];
    numsectors = 2;
    sectors = areas;
    areas[0].tag = areas[1].tag = line.tag = 37;
    areas[1].floorheight = 7 * FRACUNIT;
    areas[1].ceilingheight = 100 * FRACUNIT;
    bmapwidth = bmapheight = 1;
    blocklinks = &block;
    for (int trial = 0; trial < 6; trial++) {
        P_InitThinkers();
        gameversion = trial == 4 ? exe_final : exe_final2;
        mobj_t m = {0}, other = {0};
        areas[1].thinglist = NULL;
        block = NULL;
        m.x = -FRACUNIT;
        m.z = 27 * FRACUNIT;
        m.radius = 16 * FRACUNIT;
        m.momx = m.momy = m.momz = 13;
        m.flags = trial == 0 ? MF_MISSILE : 0;
        players[0].mo = &m;
        players[0].viewheight = 41 * FRACUNIT;
        players[0].viewz = 0;
        if (trial != 2 && trial != 5) m.player = players;
        P_SetThingPosition(&m);
        mobj_t *dest = P_SpawnMobj(64 * FRACUNIT, 48 * FRACUNIT, 0, MT_TELEPORTMAN);
        dest->angle = ANG270;
        if (trial == 2) {
            other.x = dest->x;
            other.y = dest->y;
            other.flags = MF_SHOOTABLE;
            block = &other;
        }
        int ok = EV_Teleport(&line, trial == 1, &m);
        printf("teleport %d %d %d %d %d %u %d %d %d %d %d\n", trial, ok,
               m.x, m.y, m.z, m.angle, m.momx, m.momy, m.momz, m.reactiontime, players[0].viewz);
        for (thinker_t *t = dest->thinker.next; t != &thinkercap; t = t->next) {
            mobj_t *fog = (mobj_t *)t;
            printf("fog %d %d %d %d\n", fog->type, fog->x, fog->y, fog->z);
        }
    }
    P_InitThinkers();
    players[0].mo = NULL;
    blocklinks = NULL;
    sectors = NULL;
    subsectors = NULL;
    numsectors = bmapwidth = bmapheight = 0;
}

static void lighting(void)
{
    sector_t room[8] = {0};
    line_t trigger = {0}, walls[6] = {0};
    line_t *links[6];
    P_InitThinkers();
    M_ClearRandom();
    sectors = room;
    numsectors = 8;
    room[6].lightlevel = 32;
    room[7].lightlevel = 80;
    for (int i = 0; i < 6; i++) {
        room[i].lightlevel = 160 + 8*i;
        room[i].special = 1;
        room[i].linecount = 1;
        walls[i].flags = ML_TWOSIDED;
        walls[i].frontsector = &room[i];
        walls[i].backsector = &room[6 + i%2];
        links[i] = &walls[i];
        room[i].lines = &links[i];
    }
    room[4].tag = room[5].tag = trigger.tag = 3;
    EV_TurnTagLightsOff(&trigger);
    printf("lights off %d %d\n", room[4].lightlevel, room[5].lightlevel);
    EV_LightTurnOn(&trigger, 0);
    printf("lights on %d %d\n", room[4].lightlevel, room[5].lightlevel);
    EV_LightTurnOn(&trigger, 192);
    room[5].specialdata = &trigger;
    EV_StartLightStrobing(&trigger);
    P_SpawnFireFlicker(&room[0]);
    P_SpawnLightFlash(&room[1]);
    walls[2].flags = 0;
    P_SpawnStrobeFlash(&room[2], FASTDARK, 1);
    P_SpawnGlowingLight(&room[3]);
    for (int i = 0; i < 192; i++) {
        P_RunThinkers();
        printf("lights %d", i);
        for (int j = 0; j < 6; j++)
            printf(" %d/%d", room[j].lightlevel, room[j].special);
        printf("\n");
    }
    P_InitThinkers();
    sectors = NULL;
    numsectors = 0;
}

extern int P_DivlineSide(fixed_t x, fixed_t y, divline_t *line);
extern int sightcounts[2], topslope, bottomslope;

static void visibility(void)
{
    divline_t horizontal = {0, 12, FRACUNIT, 0};
    divline_t diagonal = {1001, -756, -4 * FRACUNIT, 3 * FRACUNIT};
    for (int i = -4; i <= 4; i++) {
        printf("side %d %d %d\n", i, P_DivlineSide(i+12, i+20, &horizontal),
               P_DivlineSide(i*FRACUNIT-1, (3-i)*FRACUNIT+1, &diagonal));
    }
    sector_t rooms[2] = {0};
    subsector_t leaves[2] = {0};
    seg_t seg = {0};
    node_t root = {0};
    mobj_t a = {0}, b = {0};
    line_t wall = {0};
    vertex_t v1 = {0, -64*FRACUNIT}, v2 = {0, 64*FRACUNIT};
    byte mask = 0;
    sectors = rooms;
    subsectors = leaves;
    segs = &seg;
    nodes = &root;
    numsectors = 2;
    numsubsectors = 2;
    rejectmatrix = &mask;
    a.x = -64 * FRACUNIT;
    b.x = 64 * FRACUNIT;
    a.y = b.y = 5 * FRACUNIT;
    a.height = b.height = 56 * FRACUNIT;
    a.subsector = &leaves[0];
    b.subsector = &leaves[1];
    root.dy = FRACUNIT;
    root.children[0] = NF_SUBSECTOR | 1;
    root.children[1] = NF_SUBSECTOR;
    seg.linedef = &wall;
    seg.frontsector = wall.frontsector = leaves[0].sector = &rooms[0];
    seg.backsector = leaves[1].sector = &rooms[1];
    wall.v1 = &v1;
    wall.v2 = &v2;
    rooms[0].ceilingheight = 128 * FRACUNIT;
    for (int i = 0; i < 9; i++) {
        numnodes = i != 0;
        leaves[1].numlines = 1;
        mask = i == 1 ? 2 : 0;
        wall.flags = i == 2 ? 0 : ML_TWOSIDED;
        wall.backsector = i == 3 ? NULL : &rooms[1];
        rooms[1].floorheight = (i == 6 ? 60 : 16) * FRACUNIT;
        rooms[1].ceilingheight = (i == 4 ? 16 : i == 5 ? 20 : 48) * FRACUNIT;
        if (i == 8) b.x = -8 * FRACUNIT;
        int clear = P_CheckSight(&a, &b);
        printf("sight %d %d %d %d %d %d\n", i, clear, sightcounts[0], sightcounts[1],
               topslope, bottomslope);
    }
    sectors = NULL;
    subsectors = NULL;
    segs = NULL;
    nodes = NULL;
    rejectmatrix = NULL;
    numsectors = numsubsectors = numnodes = 0;
}

static void arguments(void)
{
    int saved_count = myargc;
    char **saved_args = myargv;
    char *sample[] = {"games" DIR_SEPARATOR_S "doom", "-IWAD", "foo", "@args", "-file", "-iwad", NULL};
    myargc = 6;
    myargv = sample;
    M_FindResponseFile();
    printf("args %d %s %s %d %d %d %d %d\n", myargc, M_GetExecutableName(), myargv[3],
           M_CheckParm("-iwad"), M_CheckParmWithArgs("-File", 1),
           M_CheckParmWithArgs("-file", 2), M_ParmExists("foo"), M_ParmExists("-none"));
    sample[0] = "local";
    printf("bare %s\n", M_GetExecutableName());
    myargc = saved_count;
    myargv = saved_args;
}

static void digests(void)
{
    static const int lengths[] = {0, 1, 3, 55, 56, 57, 63, 64, 65, 119, 120, 127, 128, 193};
    byte input[193];
    for (size_t j = 0; j < sizeof(input); ++j) input[j] = 'a' + j%26;
    for (size_t i = 0; i < sizeof(lengths)/sizeof(*lengths); ++i) {
        int length = lengths[i];
        for (int step = 1; step <= 256; step *= 4) {
            sha1_context_t ctx;
            sha1_digest_t result;
            SHA1_Init(&ctx);
            for (int j = 0; j < length; j += step) {
                int remaining = length - j;
                SHA1_Update(&ctx, input + j, remaining < step ? remaining : step);
            }
            SHA1_Update(&ctx, NULL, 0);
            SHA1_Final(result, &ctx);
            printf("digest %d %d %u %d ", length, step, ctx.nblocks, ctx.count);
            for (size_t j = 0; j < sizeof(result); ++j) printf("%02x", result[j]);
            printf("\n");
        }
    }
}

static void directory(void)
{
    wad_file_t files[3] = {0};
    lumpinfo_t entries[5] = {
        {.name = "E1M1", .wad_file = &files[2], .position = 12},
        {.name = {'A','B','C','D','E','F','G','H'}, .wad_file = &files[1], .position = 12, .size = 257},
        {.name = "LUMP", .wad_file = &files[2], .position = 42, .size = 95},
        {.name = "TEST", .wad_file = &files[0], .position = 12345, .size = 1},
        {.name = "END", .wad_file = &files[1], .position = 100000, .size = 0}
    };
    lumpinfo = entries;
    for (int count = 0; count <= 5; count++) {
        numlumps = count;
        sha1_digest_t digest;
        W_Checksum(digest);
        printf("directory %d ", count);
        for (size_t i = 0; i < sizeof(digest); i++) printf("%02x", digest[i]);
        printf("\n");
    }
    numlumps = 0;
    lumpinfo = NULL;
}

static void movers(void)
{
    sector_t room[13] = {0};
    line_t walls[11][2] = {0}, trigger[11] = {0};
    line_t *links[11][2];
    side_t side = {0};
    mobj_t listener = {0};
    P_InitThinkers();
    M_ClearRandom();
    players[0].mo = &listener;
    sectors = room;
    numsectors = 13;
    room[11].ceilingheight = 24 * FRACUNIT;
    room[12].ceilingheight = 40 * FRACUNIT;
    room[12].floorheight = 16 * FRACUNIT;
    room[12].floorpic = 35;
    sides = &side;
    side.sector = &room[12];
    for (int i = 0; i < 11; i++) {
        room[i].tag = trigger[i].tag = i + 1;
        room[i].floorheight = 8 * FRACUNIT;
        room[i].ceilingheight = 32 * FRACUNIT;
        room[i].special = 5;
        room[i].linecount = 2;
        room[i].lines = links[i];
        for (int j = 0; j < 2; j++) {
            links[i][j] = &walls[i][j];
            walls[i][j].flags = ML_TWOSIDED;
            walls[i][j].frontsector = &room[i];
            walls[i][j].backsector = &room[11 + j];
        }
        int ok = i < 6 ? EV_DoCeiling(&trigger[i], i) : EV_DoPlat(&trigger[i], i - 6, 4);
        printf("started %d %d %d %d\n", i, ok, room[i].special, room[i].floorpic);
    }
    for (int t = 0; t < 240; t++) {
        leveltime = t;
        if (t == 3) {
            int first = EV_CeilingCrushStop(&trigger[3]);
            int second = EV_CeilingCrushStop(&trigger[3]);
            EV_StopPlat(&trigger[6]);
            printf("stop %d %d\n", first, second);
        }
        if (t == 8) {
            int again = EV_DoCeiling(&trigger[3], crushAndRaise);
            int lift = EV_DoPlat(&trigger[6], perpetualRaise, 0);
            printf("resume %d %d\n", again, lift);
        }
        P_RunThinkers();
        printf("movement %d", t);
        for (int i = 0; i < 11; i++) {
            int height = i < 6 ? room[i].ceilingheight : room[i].floorheight;
            printf(" %d/%d", height, room[i].specialdata != NULL);
        }
        printf("\n");
    }
    P_InitThinkers();
    memset(activeceilings, 0, sizeof(activeceilings));
    memset(activeplats, 0, sizeof(activeplats));
    players[0].mo = NULL;
    sectors = NULL;
    sides = NULL;
    numsectors = 0;
}

_Static_assert(sizeof(floormove_t) == 64 && offsetof(floormove_t, floordestheight) == 52,
               "moving floor ABI");
static void floors(void)
{
    sector_t room[15] = {0};
    line_t walls[13][2] = {0}, trigger[13] = {0};
    line_t *links[13][2];
    side_t faces[4] = {0};
    fixed_t textures[] = {7 * FRACUNIT, 14 * FRACUNIT};
    mobj_t listener = {0};
    players[0].mo = &listener;
    numsectors = 15;
    sectors = room;
    sides = faces;
    textureheight = textures;
    P_InitThinkers();
    room[13].floorheight = -16 * FRACUNIT;
    room[13].floorpic = 42;
    room[13].special = 3;
    room[13].ceilingheight = 44 * FRACUNIT;
    room[14].floorheight = 24 * FRACUNIT;
    room[14].floorpic = 51;
    room[14].special = 7;
    room[14].ceilingheight = 80 * FRACUNIT;
    for (int i = 0; i < 13; i++) {
        if (i == donutRaise) continue;
        room[i].tag = trigger[i].tag = 30 + i;
        room[i].floorheight = (i < 3 ? 48 : 0) * FRACUNIT;
        room[i].ceilingheight = 64 * FRACUNIT;
        room[i].linecount = 2;
        room[i].lines = links[i];
        trigger[i].frontsector = &room[14];
        for (int j = 0; j < 2; j++) {
            links[i][j] = &walls[i][j];
            walls[i][j].flags = ML_TWOSIDED;
            walls[i][j].frontsector = &room[i];
            walls[i][j].backsector = &room[13 + j];
            for (int k = 0; k < 2; k++) {
                int n = 2*j + k;
                walls[i][j].sidenum[k] = n;
                faces[n].sector = k ? &room[13+j] : &room[i];
                faces[n].bottomtexture = k ? j : -1;
            }
        }
        int ok = EV_DoFloor(&trigger[i], i);
        floormove_t *f = room[i].specialdata;
        if (!f || f->thinker.function.acp1 != (actionf_p1)T_MoveFloor) exit(5);
        printf("floor %d %d %d %d %d %d\n", i, ok, f->floordestheight, f->speed,
               f->direction, f->crush);
    }
    for (int t = 0; t < 514; t++) {
        leveltime = t;
        P_RunThinkers();
        if (t % 8 == 0 || t == 513) {
            printf("floors %d", t);
            for (int j = 0; j < 13; j++)
                printf(" %d/%d/%d/%d", room[j].floorheight, room[j].floorpic, room[j].special,
                       room[j].specialdata != NULL);
            printf("\n");
        }
    }
    for (int fast = 0; fast <= 1; fast++) {
        P_InitThinkers();
        memset(room, 0, sizeof(room));
        room[0].tag = trigger[0].tag = 42;
        for (int i = 0; i < 3; i++) {
            room[i].linecount = 1;
            room[i].lines = links[i];
            walls[i][0].backsector = &room[i+1];
        }
        room[3].floorpic = 39;
        int ok = EV_BuildStairs(&trigger[0], fast);
        for (int t = 0; t < 100; t++) {
            P_RunThinkers();
            if (t % 5 == 0 || t == 99)
                printf("stairs %d %d %d %d %d %d %d\n", fast, ok, t,
                       room[0].floorheight, room[1].floorheight,
                       room[2].floorheight, room[3].floorheight);
        }
    }
    P_InitThinkers();
    players[0].mo = NULL;
    sectors = NULL;
    sides = NULL;
    textureheight = NULL;
    numsectors = 0;
}

extern void Z_ChangeUser(void *ptr, void **user);
extern unsigned Z_ZoneSize(void);
static void allocator(void)
{
    int initial = Z_FreeMemory();
    void *owner = NULL, *moved = NULL;
    byte *a = Z_Malloc(1, PU_LEVEL, NULL);
    byte *b = Z_Malloc(23, PU_STATIC, &owner);
    byte *c = Z_Malloc(72, PU_LEVSPEC, NULL);
    Z_CheckHeap();
    printf("zone %u %d %ld %ld %d %d\n", Z_ZoneSize(), initial, (long)(b-a), (long)(c-b),
           initial-Z_FreeMemory(), owner == b);
    Z_ChangeUser(b, &moved);
    Z_ChangeTag(b, PU_CACHE);
    printf("retag %d %d\n", initial-Z_FreeMemory(), moved == b);
    Z_FreeTags(PU_LEVEL, PU_LEVSPEC);
    Z_CheckHeap();
    printf("tags %d %d\n", initial-Z_FreeMemory(), moved == b);
    Z_Free(b);
    Z_CheckHeap();
    printf("merge %d %d\n", Z_FreeMemory() == initial, moved == NULL);

    void *cache = NULL;
    byte *old = Z_Malloc(4096, PU_CACHE, &cache);
    byte *guard = Z_Malloc(128, PU_STATIC, NULL);
    guard[127] = 81;
    void *large = Z_Malloc(initial - 8000, PU_STATIC, NULL);
    void *reuse = Z_Malloc(4000, PU_STATIC, NULL);
    printf("purge %d %d %d %d\n", cache == NULL, reuse == old, guard[127], Z_FreeMemory());
    Z_CheckHeap();
    FILE *stream = tmpfile();
    if (!stream) exit(6);
    Z_FileDumpHeap(stream);
    rewind(stream);
    char line[256];
    int blocks = 0, errors = 0;
    while (fgets(line, sizeof(line), stream)) {
        if (!strncmp(line, "block:", 6)) blocks++;
        if (!strncmp(line, "ERROR:", 6)) errors++;
    }
    fclose(stream);
    Z_Free(guard);
    Z_Free(reuse);
    Z_Free(large);
    Z_CheckHeap();
    printf("heap %d %d %d\n", blocks, errors, initial == Z_FreeMemory());
}

extern boolean drone, net_client_connected;
extern void I_InitTimidityConfig(void);
static void devices(void)
{
    const char *keys[] = {"use_joystick", "joystick_index", "joystick_x_axis",
        "joystick_y_axis", "joystick_strafe_axis", "joystick_x_invert",
        "joystick_y_invert", "joystick_strafe_invert"};
    I_BindJoystickVariables();
    I_InitJoystick();
    I_UpdateJoystick();
    I_ShutdownJoystick();
    for (int i = 0; i < 8; i++)
        printf("joystick %s %d\n", keys[i], M_GetIntVariable((char *)keys[i]));
    for (int i = 0; i < NUM_VIRTUAL_BUTTONS; i++) {
        char key[32];
        snprintf(key, sizeof(key), "joystick_physical_button%d", i);
        printf("button %d %d\n", i, M_GetIntVariable(key));
    }
    int ok = M_SetVariable("joystick_x_invert", "1");
    printf("invert %d %d\n", ok, M_GetIntVariable("joystick_x_invert"));
    I_InitTimidityConfig();
    I_Endoom(screen);
    cd_Error = 7;
    int init = I_CDMusInit();
    I_CDMusPrintStartup();
    printf("cd %d %d %d %d %d %d %d %d\n", init, I_CDMusFirstTrack(), I_CDMusLastTrack(),
           I_CDMusTrackLength(1), I_CDMusPlay(1), I_CDMusResume(), I_CDMusStop(), cd_Error);
    int volume = I_CDMusSetVolume(4);
    printf("devices %d %d %d %d\n", volume, cd_Error, drone, net_client_connected);
}

_Static_assert(sizeof(hu_textline_t) == 112 && sizeof(hu_stext_t) == 472 &&
               sizeof(hu_itext_t) == 136 && offsetof(hu_textline_t, len) == 104, "HUD text ABI");

static void hud_text(void)
{
    patch_t *font[HU_FONTSIZE];
    for (int i = 0; i < HU_FONTSIZE; i++) {
        char name[9];
        snprintf(name, sizeof(name), "STCFN%03d", i + HU_FONTSTART);
        font[i] = W_CacheLumpName(name, PU_STATIC);
    }
    boolean on = true;
    hu_itext_t input = {0};
    hu_stext_t history = {0};
    HUlib_init();
    HUlib_initIText(&input, 3, 58, font, HU_FONTSTART, &on);
    HUlib_addPrefixToIText(&input, "P1: ");
    const unsigned char keys[] = {KEY_BACKSPACE, 'h', 'i', '!', 1, KEY_ENTER, KEY_BACKSPACE, ' '};
    for (size_t i = 0; i < sizeof(keys); i++) {
        int consumed = HUlib_keyInIText(&input, keys[i]);
        printf("chat %d %d %d %d [%s]\n", keys[i], consumed, input.lm, input.l.len, input.l.l);
    }
    HUlib_eraseLineFromIText(&input);
    HUlib_delCharFromIText(&input);
    printf("prefix %d %d [%s]\n", input.lm, input.l.len, input.l.l);
    HUlib_resetIText(&input);
    int empty = HUlib_delCharFromTextLine(&input.l);
    for (int i = 0; i < HU_MAXLINELENGTH; i++) HUlib_addCharToTextLine(&input.l, 'a' + i%26);
    int full = HUlib_addCharToTextLine(&input.l, '!');
    printf("text-limit %d %d %d %d %d [%s]\n", empty, full, input.lm, input.l.len,
           input.l.l[HU_MAXLINELENGTH], input.l.l);

    HUlib_initSText(&history, 2, 41, 4, font, HU_FONTSTART, &on);
    for (int i = 0; i < 7; i++) {
        char message[] = "round 0";
        message[6] += i;
        HUlib_addMessageToSText(&history, i%2 ? NULL : "A: ", message);
        hu_textline_t *row = &history.l[history.cl];
        printf("scroll %d %d %d %d [%s]\n", history.cl, row->y, row->len, row->needsupdate, row->l);
    }
    viewwidth = scaledviewwidth = 256;
    viewheight = 128;
    R_InitBuffer(viewwidth, viewheight);
    R_FillBackScreen();
    memset(screen, 42, sizeof(screen));
    V_UseBuffer(screen);
    HUlib_drawIText(&input);
    HUlib_drawSText(&history);
    frame("text-clipped");
    HUlib_resetIText(&input);
    HUlib_keyInIText(&input, 'z');
    HUlib_drawIText(&input);
    frame("text-cursor");
    on = false;
    for (int i = 0; i < 6; i++) {
        automapactive = i == 0;
        HUlib_eraseIText(&input);
        HUlib_eraseSText(&history);
        printf("refresh %d %d %d %d\n", input.laston, input.l.needsupdate, history.laston,
               history.l[history.cl].needsupdate);
        frame("text-border");
    }
    scaledviewwidth = SCREENWIDTH;
    R_FillBackScreen();
    V_RestoreBuffer();
}

static void headless_audio(void)
{
    static char *names[] = {
        "snd_musicdevice", "snd_sfxdevice", "snd_sbport", "snd_sbirq", "snd_sbdma",
        "snd_mport", "snd_maxslicetime_ms", "snd_samplerate", "snd_cachesize"
    };
    I_BindSoundVariables();
    printf("musiccmd [%s]\n", M_GetStrVariable("snd_musiccmd"));
    for (size_t i = 0; i < sizeof(names)/sizeof(*names); i++) {
        int original = M_GetIntVariable(names[i]);
        int ok = M_SetVariable(names[i], "67");
        printf("sound %s %d %d %d\n", names[i], original, ok, M_GetIntVariable(names[i]));
        char setting[32];
        snprintf(setting, sizeof(setting), "%d", original);
        M_SetVariable(names[i], setting);
    }
    M_SetVariable("snd_musiccmd", "demo-player");
    printf("musiccmd [%s] %d %d\n", snd_musiccmd, snd_samplerate, snd_cachesize);
    I_InitSound(true);
    I_InitMusic();
    I_PrecacheSounds(S_sfx, NUMSFX);
    int channel = I_StartSound(&S_sfx[sfx_pistol], 3, -32, 512);
    I_UpdateSoundParams(channel, 130, -1);
    I_UpdateSound();
    void *handle = I_RegisterSong(NULL, 0);
    I_SetMusicVolume(99);
    I_PlaySong(handle, true);
    I_PauseSong();
    I_ResumeSong();
    printf("silent %d %d %d %d %d\n", I_GetSfxLumpNum(&S_sfx[sfx_pistol]), channel,
           I_SoundIsPlaying(channel), handle == NULL, I_MusicIsPlaying());
    I_StopSong();
    I_UnRegisterSong(handle);
    I_StopSound(channel);
    I_ShutdownMusic();
    I_ShutdownSound();
}

static void status_bar(char *wad)
{
    int saved_count = myargc;
    char **saved_args = myargv;
    char *options[] = {"test", "-FILE", wad, wad, "-other", "ignore.wad", NULL};
    myargv = options;
    // Missing -file arguments now fail at startup, covered by wadcheck.py.
    myargc = 6;
    options[1] = "-other";
    printf("no-files %d\n", W_ParseCommandLine());
    options[1] = "-FILE";
    int modified = W_ParseCommandLine();
    printf("files %d %u\n", modified, numlumps);
    myargc = saved_count;
    myargv = saved_args;

    static byte background[ST_HEIGHT * SCREENWIDTH];
    for (size_t i = 0; i < sizeof(background); i++) background[i] = i ^ (i >> 3);
    st_backing_screen = background;
    memset(screen, 47, sizeof(screen));
    V_UseBuffer(screen);
    STlib_init();
    patch_t *digits[10];
    for (int i = 0; i < 10; i++) {
        char name[] = "STTNUM0";
        name[6] += i;
        digits[i] = W_CacheLumpName(name, PU_STATIC);
    }
    st_number_t n = {.data = 93};
    st_percent_t p = {0};
    st_multicon_t icon = {.data = 94};
    st_binicon_t flag = {.data = 95};
    boolean on = true, active = false;
    int count, index;
    STlib_initNum(&n, 66, 174, digits, &count, &on, 2);
    STlib_initPercent(&p, 142, 174, digits, &count, &on, W_CacheLumpName("STTPRCNT", PU_STATIC));
    STlib_initMultIcon(&icon, 205, 174, digits, &index, &on);
    STlib_initBinIcon(&flag, 245, 174, digits[7], &active, &on);
    int values[] = {0, 345, -127, -7, 1994, 22, 23, 23};
    for (int i = 0; i < 8; i++) {
        int refresh = (i % 3) == 0;
        on = i != 5;
        active = i % 2;
        count = values[i];
        index = i == 3 ? -1 : i / 2;
        STlib_updateNum(&n, refresh);
        STlib_updatePercent(&p, refresh);
        STlib_updateMultIcon(&icon, refresh);
        STlib_updateBinIcon(&flag, refresh);
        printf("widgets %d %d %d %d %d %d %d\n", n.oldnum, p.n.oldnum, icon.oldinum,
               flag.oldval, n.data, icon.data, flag.data);
        frame("bar");
    }
    V_RestoreBuffer();
}

_Static_assert(S_PLAY == 149 && S_PLAY_RUN1 == 150 && sizeof(state_t) == 40,
               "player running states");
_Static_assert(offsetof(player_t, powers) == 56 && offsetof(player_t, readyweapon) == 124
               && offsetof(player_t, cheats) == 208 && offsetof(player_t, fixedcolormap) == 260,
               "player command ABI");
extern boolean onground;
static void player_commands(void)
{
    sector_t sector = {0};
    subsector_t leaf = {.sector = &sector};
    mobj_t actor = {.subsector = &leaf, .state = &states[S_PLAY],
                    .ceilingz = 60 * FRACUNIT, .flags = MF_SHADOW};
    player_t player = {.mo = &actor, .viewheight = VIEWHEIGHT,
                       .readyweapon = wp_pistol, .damagecount = 20, .bonuscount = 12};
    actor.player = &player;
    for (int i = 0; i < NUMWEAPONS; ++i) player.weaponowned[i] = true;
    player.powers[pw_invisibility] = 6;
    player.powers[pw_strength] = 1;
    player.powers[pw_invulnerability] = 17;
    player.powers[pw_infrared] = 149;
    player.powers[pw_ironfeet] = 21;
    for (int t = 0; t < 75; t++) {
        leveltime = t + 971;
        gamemode = t < 20 ? shareware : commercial;
        actor.z = (t % 5 == 0) ? 23 * FRACUNIT : 0;
        if (t == 4) actor.flags |= MF_JUSTATTACKED;
        if (t == 9) actor.reactiontime = 3;
        if (t == 13) player.deltaviewheight = -6 * FRACUNIT;
        if (t == 26) player.readyweapon = wp_chainsaw;
        if (t == 57) player.readyweapon = wp_supershotgun;
        player.cheats = (t / 7) & 5;
        player.pendingweapon = wp_nochange;
        player.cmd.forwardmove = (t % 3 - 1) * 50;
        player.cmd.sidemove = (t % 4 - 2) * 20;
        player.cmd.angleturn = (t - 30) * 701;
        player.cmd.buttons = t % 11 ? BT_CHANGE | (t % 8) << BT_WEAPONSHIFT : BT_SPECIAL | BT_CHANGE;
        P_PlayerThink(&player);
        printf("player %d %u %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d\n",
               t, actor.angle, actor.momx, actor.momy, actor.flags, actor.reactiontime,
               actor.state == &states[S_PLAY_RUN1], onground, player.bob, player.viewz,
               player.viewheight, player.deltaviewheight, player.cmd.buttons, player.pendingweapon,
               player.powers[0], player.powers[1], player.powers[2], player.powers[3],
               player.powers[5], player.fixedcolormap, player.damagecount, player.bonuscount,
               player.cmd.forwardmove);
    }
    player.playerstate = PST_DEAD;
    player.damagecount = 27;
    mobj_t enemy = {.x = FRACUNIT, .y = 2 * FRACUNIT};
    player.attacker = &enemy;
    for (int t = 0; t < 70; t++) {
        if (t == 28) enemy.y = -FRACUNIT;
        if (t == 58) player.attacker = NULL;
        player.cmd.buttons = t == 69 ? BT_USE : 0;
        P_PlayerThink(&player);
        printf("death %d %u %d %d %d %d\n", t, actor.angle, player.viewheight,
               player.viewz, player.damagecount, player.playerstate);
    }
}

_Static_assert(sizeof(vldoor_t) == 64 && offsetof(vldoor_t, direction) == 48 &&
               offsetof(plat_t, wait) == 44 && offsetof(player_t, message) == 232,
               "door and platform ABI");
_Static_assert(sfx_doropn == 20 && sfx_dorcls == 21 && sfx_bdopn == 88 && sfx_bdcls == 89 &&
               sfx_oof == 34 && VDOORWAIT == 150 && VDOORSPEED == 2*FRACUNIT, "door constants");

static void doors(void)
{
    S_Init(0, 0);
    sector_t rooms[2] = {0};
    line_t boundary = {.flags = ML_TWOSIDED, .frontsector = &rooms[0], .backsector = &rooms[1]};
    line_t *link = &boundary;
    side_t side = {.sector = rooms};
    line_t w = {.tag = 1};
    player_t player = {0};
    mobj_t m = {.player = &player};
    players[0].mo = &m;
    sectors = rooms;
    numsectors = 2;
    sides = &side;
    sector_t *s = &rooms[0];
    s->lines = &link;
    s->linecount = 1;
    s->tag = 1;
    rooms[1].ceilingheight = 40*FRACUNIT;
    int locks[] = {99,133,134,135,136,137,26,27,28,32,33,34};
    for (int i = 0; i < 12; ++i) {
        player.message = NULL;
        w.special = locks[i];
        if (i < 6) EV_DoLockedDoor(&w, vld_blazeOpen, &m);
        else EV_VerticalDoor(&w, &m);
        printf("lock %d %s\n", locks[i], player.message ? player.message : "missing");
    }
    for (int i = 3; i < 6; ++i) player.cards[i] = true;
    for (int kind = 0; kind < 14; ++kind) {
        P_InitThinkers();
        s->specialdata = NULL;
        s->special = 9;
        s->ceilingheight = 18*FRACUNIT;
        w.special = 0;
        if (kind == 4) P_SpawnDoorRaiseIn5Mins(s, 0);
        else if (kind < 8) EV_DoDoor(&w, kind);
        else if (kind == 8) P_SpawnDoorCloseIn30(s);
        else if (kind == 9) {
            w.special = 135;
            EV_DoLockedDoor(&w, vld_blazeOpen, &m);
        } else {
            w.special = kind == 10 ? 26 : kind == 11 ? 34 : kind == 12 ? 117 : 118;
            EV_VerticalDoor(&w, &m);
        }
        vldoor_t *door = s->specialdata;
        if (!door) exit(8);
        printf("door %d %d %d %d %d %d %d\n", kind, w.special, s->special, door->type,
               door->direction, door->speed, door->direction > 0 && door->direction != 2
               ? door->topheight : door->direction == -1 ? 0 : door->topcountdown);
        if (kind == 4 || kind == 8) door->topcountdown = 2;
        for (int t = 0; t < 1100; t++) {
            if ((kind == 10 || kind == 12) && (t == 1 || t == 2)) EV_VerticalDoor(&w, &m);
            P_RunThinkers();
            if (!s->specialdata) {
                printf("closed %d %d %d\n", kind, t, s->ceilingheight);
                P_RunThinkers();
                break;
            }
            if (t < 6 || t % 100 == 0)
                printf("door-tic %d %d %d %d %d\n", kind, t, door->type, door->direction, s->ceilingheight);
        }
    }
    plat_t plat = {0};
    plat.thinker.function.acp1 = (actionf_p1)T_PlatRaise;
    plat.wait = 105;
    w.special = 1;
    s->specialdata = &plat;
    EV_VerticalDoor(&w, &m);
    printf("door-plat %d %d\n", plat.wait, plat.count);
    P_InitThinkers();
    sectors = NULL;
    numsectors = 0;
    sides = NULL;
    players[0].mo = NULL;
}

extern int W_NumLumps(void);
static void catalog(char *wad)
{
    int first = W_GetNumForName("PLAYPAL");
    byte *cached = W_CacheLumpNum(first, PU_STATIC);
    byte raw[16384];
    W_ReadLump(first, raw);
    printf("palette %d %d %d %d\n", first, W_LumpLength(first), W_NumLumps(),
           memcmp(cached, raw, W_LumpLength(first)) == 0);
    W_CheckCorrectIWAD(doom);
    const char *names[] = {"playpal","STTMINUS","sttminus_more","MAP99","E1M1","ENDOOM","ABCDEFGH",""};
    for (int pass = 0; pass < 3; ++pass) {
        if (pass) W_GenerateHashTable();
        for (int i = 0; i < 8; ++i)
            printf("lookup %d %s %u %d\n", pass, names[i], W_LumpNameHash(names[i]),
                   W_CheckNumForName((char *)names[i]));
    }
    // Growing a hashed directory must repair cache owners and chain pointers.
    W_AddFile(wad);
    int newest = W_GetNumForName("playpal");
    W_GenerateHashTable();
    printf("extend %d %d %d %d %d\n", newest, W_NumLumps(), W_GetNumForName("PLAYPAL"),
           cached == lumpinfo[first].cache, W_CacheLumpNum(first, PU_STATIC) == cached);
    W_ReleaseLumpNum(first);
    byte *last = W_CacheLumpName("PLAYPAL", PU_STATIC);
    W_ReleaseLumpName("PLAYPAL");
    Z_FreeTags(PU_CACHE, PU_CACHE);
    printf("purged %d %d %d\n", lumpinfo[first].cache == NULL,
           lumpinfo[newest].cache == NULL, last != cached);
    Z_CheckHeap();

    // A plain file is one lump named after the filename without its extension.
    wad_file_t *plain = W_AddFile("sample.lmp");
    int entry = W_GetNumForName("SAMPLE");
    W_GenerateHashTable();
    printf("plain %d %d %d %d\n", entry, W_GetNumForName("sample"),
           (unsigned) W_LumpLength(entry) == plain->length, lumpinfo[entry].position);
    printf("missing %d\n", W_AddFile("./build/absent-test-file.lmp") == NULL);
}

extern void R_InitTextures(void);
extern int numswitches, switchlist[];
extern void P_StartButton(line_t *, bwhere_e, int, int);

static void switches(void)
{
    _Static_assert(sizeof(button_t) == 32 && offsetof(button_t, soundorg) == 24
                   && offsetof(sector_t, soundorg) == 48 && sfx_swtchn == 23
                   && sfx_swtchx == 24 && BUTTONTIME == 35, "button layout");
    GameMode_t oldmode = gamemode;
    R_InitTextures();
    GameMode_t modes[] = { shareware, registered, retail, commercial };
    for (int mode = 0; mode < 4; ++mode) {
        gamemode = modes[mode];
        P_InitSwitchList();
        unsigned h = 0;
        for (int i = 0; i < 2*numswitches; ++i) h = h*33 + switchlist[i];
        printf("switches %d %d %u %d\n", gamemode, numswitches, h, switchlist[2*numswitches]);
    }
    sector_t room = { .tag = 42 };
    side_t face = { .toptexture = -1, .midtexture = -1, .bottomtexture = -1 };
    line_t wall = { .tag = 42, .sidenum = {0, -1}, .frontsector = &room };
    mobj_t hero = { .player = &players[0] }, monster = {0};
    mobj_t *oldmo = players[consoleplayer].mo;
    players[consoleplayer].mo = &hero;
    numsectors = 1;
    sectors = &room;
    sides = &face;
    short *parts[] = { &face.toptexture, &face.midtexture, &face.bottomtexture };
    for (int part = 0; part < 3; ++part) {
        memset(buttonlist, 0, sizeof(buttonlist));
        *parts[part] = switchlist[part*7];
        wall.special = 138;
        int back = P_UseSpecialLine(&hero, &wall, 1);
        int denied = P_UseSpecialLine(&monster, &wall, 0);
        int ok = P_UseSpecialLine(&hero, &wall, 0);
        P_StartButton(&wall, bottom, -1, 3);
        button_t *b = buttonlist;
        printf("button %d %d %d %d %d %d %d %d %d %d %d %d\n", part, back,
               denied, ok, room.lightlevel, *parts[part], b->where, b->btexture,
               b->btimer, b->soundorg == &room.soundorg, b->line == &wall, b[1].btimer);
        wall.special = 139;
        P_UseSpecialLine(&hero, &wall, 0);
        printf("repeat %d %d %d %d\n", *parts[part], b->btexture, room.lightlevel, b[1].btimer);
        P_ChangeSwitchTexture(&wall, 0);
        printf("once %d %d\n", *parts[part], wall.special);
        *parts[part] = -1;
    }
    wall.flags = ML_SECRET;
    wall.special = 1;
    int denied = P_UseSpecialLine(&monster, &wall, 0);
    wall.special = 124;
    int back = P_UseSpecialLine(&hero, &wall, 1);
    printf("secret %d %d\n", denied, back);
    memset(buttonlist, 0, sizeof(buttonlist));
    players[consoleplayer].mo = oldmo;
    numsectors = 0;
    sides = NULL;
    sectors = NULL;
    gamemode = oldmode;
}

extern int fb_scaling;
extern void cmap_to_rgb565(uint16_t *, byte *, int);
extern void cmap_to_fb(byte *, byte *, int);

static unsigned pixel_hash(const void *buffer, size_t n)
{
    const byte *pixels = buffer;
    unsigned h = 0;
    for (size_t i = 0; i < n; i++) h = h*33 + pixels[i];
    return h;
}

static void lookup_tables(void)
{
    printf("angles %u %u %u %d\n", pixel_hash(finetangent, sizeof(finetangent)),
           pixel_hash(finesine, sizeof(finesine)), pixel_hash(tantoangle, sizeof(tantoangle)),
           finecosine == &finesine[FINEANGLES / 4]);
    for (int ramp = 0; ramp < 5; ++ramp)
        printf("gamma %d %u\n", ramp, pixel_hash(gammatable[ramp], 256));

    const unsigned inputs[] = {0, 1, 511, 512, 513, 767, 768, 65536,
                               0x1fffffff, 0x20000000, 0x80000001, UINT_MAX};
    for (unsigned i = 0; i < sizeof(inputs)/sizeof(*inputs); ++i)
        for (unsigned j = 0; j < sizeof(inputs)/sizeof(*inputs); ++j)
            printf("slope %u %u %d\n", inputs[i], inputs[j], SlopeDiv(inputs[i], inputs[j]));
}

extern void R_InitTextureMapping(void);
extern void R_ClipSolidWallSegment(int, int);
extern void R_ClipPassWallSegment(int, int);
extern boolean R_CheckBBox(fixed_t *);
extern void R_AddLine(seg_t *);
typedef struct { int first, last; } clip_post_t;
extern clip_post_t solidsegs[];

static void clip_state(int trial)
{
    // The sentinel covering the right edge ends the visible part of the list.
    int n = 0;
    do {
        printf("post %d %d %d %d\n", trial, n, solidsegs[n].first, solidsegs[n].last);
        if (++n == 32) exit(7);
    } while (solidsegs[n-1].last != INT_MAX);
}

static void bsp(void)
{
    _Static_assert(sizeof(drawseg_t) == 64 && sizeof(subsector_t) == 16
                   && MAXDRAWSEGS == 256, "draw segment ABI");
    const int u = FRACUNIT;
    viewwidth = 320;
    centerx = viewwidth/2;
    centerxfrac = centerx*u;
    viewx = viewy = viewangle = 0;
    viewz = 32*u;
    R_InitTextureMapping();
    R_ClearClipSegs();
    R_ClearDrawSegs();
    printf("draw-start %d\n", ds_p == drawsegs);
    // A full draw list leaves projection and clipping active without texturing.
    ds_p = drawsegs + MAXDRAWSEGS;
    const int ranges[][2] = {{62,90}, {130,166}, {4,9}, {66,70}, {91,103},
                             {111,120}, {20,50}, {9,62}, {80,150}, {180,319}, {0,179}};
    for (size_t i = 0; i < sizeof(ranges)/sizeof(*ranges); ++i) {
        R_ClipPassWallSegment(0, 319);
        R_ClipSolidWallSegment(ranges[i][0], ranges[i][1]);
        clip_state((int) i);
    }
    sector_t rooms[2] = {{.ceilingheight = 64*u, .lightlevel = 64},
                         {.ceilingheight = 64*u, .lightlevel = 64}};
    vertex_t a = {64*u, 32*u}, b = {64*u, -32*u};
    side_t side = {0};
    line_t wall = {0};
    seg_t edge = {.v1=&a, .v2=&b, .sidedef=&side, .linedef=&wall,
                  .frontsector=rooms, .backsector=rooms+1};
    frontsector = rooms;
    R_ClearClipSegs();
    for (int i = 0; i < 5; ++i) {
        if (i == 1) side.midtexture = 1;
        if (i == 2) rooms[1].floorheight = 10*u;
        if (i == 3) rooms[1].floorheight = 64*u;
        if (i == 4) { edge.backsector = NULL; edge.v1 = &b; edge.v2 = &a; }
        R_AddLine(&edge);
        clip_state(20+i);
        printf("project %d %d %d %d\n", i, curline == &edge, rw_angle1, backsector == rooms+1);
    }
    fixed_t box[] = {8*u,-8*u,72*u,88*u};
    for (int i = 0; i < 2; ++i) {
        if (i == 1) R_ClearClipSegs();
        for (int j = 0; j < 16; ++j) {
            viewangle = (unsigned)j << 28;
            printf("visible %d %d %d\n", i, j, R_CheckBBox(box));
        }
    }
    viewangle = 0;
    subsector_t leaves[] = {{.sector=rooms}, {.sector=rooms+1}};
    node_t root = {.dy = 64*u, .children = {NF_SUBSECTOR, NF_SUBSECTOR+1}};
    rooms[1].floorheight = 16*u;
    subsectors = leaves;
    nodes = &root;
    segs = &edge;
    numsubsectors = 2;
    numnodes = 1;
    for (int i = 0; i < 2; ++i) memcpy(root.bbox[i], box, sizeof box);
    for (int i = 0; i < 3; ++i) {
        sscount = 0;
        R_ClearPlanes();
        R_ClearClipSegs();
        if (i == 2) R_ClipSolidWallSegment(0, viewwidth-1);
        R_RenderBSPNode(i == 0 ? -1 : 0);
        printf("leaves %d %d %d %d %d\n", i, sscount, frontsector == rooms,
               floorplane != NULL, ceilingplane != NULL);
    }
    R_ClearDrawSegs();
    R_ClearClipSegs();
    numnodes = numsubsectors = 0;
    nodes = NULL;
    subsectors = NULL;
    segs = curline = NULL;
    frontsector = backsector = NULL;
}

extern void R_InitFlats(void);
extern visplane_t visplanes[], *lastvisplane;
extern short openings[];
extern fixed_t planeheight;

static void log_span(void)
{
    printf("flat-row %d %d %d %d %d %d %d %d %d\n", ds_y, ds_x1, ds_x2,
           ds_xfrac, ds_yfrac, ds_xstep, ds_ystep, (int)(ds_colormap-maps), ds_source[0]);
}

static void log_sky(void)
{
    printf("sky-column %d %d %d %d %d %d %d\n", dc_x, dc_yl, dc_yh, dc_iscale,
           dc_texturemid, dc_source[0], dc_colormap == maps);
}

static void planes(void)
{
    _Static_assert(sizeof(visplane_t) == 664 && offsetof(visplane_t, top) == 21
                   && offsetof(visplane_t, bottom) == 343, "plane column guards");
    R_InitFlats();
    R_InitPlanes();
    viewheight = 200;
    viewangle = ANG270;
    viewx = -19*FRACUNIT;
    viewy = 45*FRACUNIT;
    viewz = 128*FRACUNIT;
    skytexture = R_TextureNumForName("SKY1");
    skyflatnum = R_FlatNumForName("F_SKY1");
    skytexturemid = 100*FRACUNIT;
    pspriteiscale = 3*FRACUNIT;
    detailshift = 1;
    colormaps = maps;
    fixedcolormap = NULL;
    spanfunc = log_span;
    colfunc = log_sky;
    for (int i = 0; i < LIGHTLEVELS; ++i)
        for (int j = 0; j < MAXLIGHTZ; ++j) zlight[i][j] = maps + i*MAXLIGHTZ+j;
    for (int i = 0; i < 320; ++i) distscale[i] = FRACUNIT+i*256;
    for (int i = 0; i < 200; ++i) yslope[i] = FRACUNIT+i*14000;
    R_ClearPlanes();
    printf("clear-planes %d %d %d %d\n", lastvisplane == visplanes, lastopening == openings,
           floorclip[319], ceilingclip[0]);
    int pic = R_FlatNumForName("FLOOR4_8");
    visplane_t *p = R_FindPlane(-4*FRACUNIT, pic, 192);
    visplane_t *q = R_CheckPlane(p, 0, 2);
    p->top[1] = 15;
    p->bottom[1] = 18;
    visplane_t *join = R_CheckPlane(p, 2, 5);
    visplane_t *split = R_CheckPlane(p, 1, 3);
    printf("planes %d %d %d %d %d %d %d %d\n", q == p, join == p, split == p,
           p->minx, p->maxx, split->minx, split->maxx, split->top[1]);
    p->top[0] = 16;
    p->bottom[0] = 17;
    p->top[2] = 16;
    p->bottom[2] = 16;
    p->top[5] = 15;
    p->bottom[5] = 17;
    split->top[3] = 15;
    split->bottom[3] = 15;
    visplane_t *far = R_CheckPlane(R_FindPlane(4096*FRACUNIT, pic, 800), 319, 319);
    far->top[319] = 90;
    far->bottom[319] = 91;
    visplane_t *sky = R_FindPlane(5*FRACUNIT, skyflatnum, 65);
    visplane_t *same = R_FindPlane(77*FRACUNIT, skyflatnum, 120);
    printf("sky-plane %d %d %d %d\n", sky == same, sky->height, sky->lightlevel,
           (int)(lastvisplane-visplanes));
    R_CheckPlane(sky, 125, 129);
    for (int i = 125; i <= 129; i++) {
        sky->top[i] = i == 127 ? 20 : 1;
        sky->bottom[i] = 14;
    }
    R_DrawPlanes();
    fixedcolormap = maps+3000;
    planeheight = 132*FRACUNIT;
    R_MapPlane(15, 0, 1);
    R_MapPlane(15, 100, 101);
    fixedcolormap = NULL;
    detailshift = 0;
    R_ClearPlanes();
}

extern void R_SetupFrame(player_t *);
extern void R_ExecuteSetViewSize(void);
extern void R_InitLightTables(void);
extern boolean setsizeneeded;
extern int framecount;
extern lighttable_t **walllights;

static void camera(void)
{
    _Static_assert(offsetof(player_t, extralight) == 256 &&
                   offsetof(player_t, fixedcolormap) == 260, "view ABI");
    const int u = FRACUNIT;
    const int delta[] = {-7*u, -u, -511, 0, 511, u, 7*u};
    fixed_t bounds[4];
    M_ClearBox(bounds);
    vertex_t a = {-u, 2*u}, b;
    seg_t line = {.v1=&a, .v2=&b};
    for (int i = 0; i < 7; ++i) {
        for (int j = 0; j < 7; ++j) {
            int x = delta[i], y = delta[j];
            R_AddPointToBox(x, y, bounds);
            b.x = a.x+x;
            b.y = a.y+y;
            node_t node = {.x=a.x, .y=a.y, .dx=x, .dy=y};
            unsigned angle = R_PointToAngle2(a.x, a.y, b.x, b.y);
            printf("octant %d %d %u %d %d %d %u\n", x, y, angle, R_PointToDist(b.x, b.y),
                   R_PointOnSide(y, -x, &node), R_PointOnSegSide(y, -x, &line),
                   pixel_hash(bounds, sizeof(bounds)));
        }
    }

    colormaps = maps;
    R_InitLightTables();
    int levels[LIGHTLEVELS][MAXLIGHTZ];
    for (int i = 0; i < LIGHTLEVELS; i++)
        for (int j = 0; j < MAXLIGHTZ; j++) levels[i][j] = zlight[i][j]-maps;
    printf("depth %u\n", pixel_hash(levels, sizeof(levels)));
    mobj_t actor = {.x=-4*u, .y=17*u, .angle=ANG270};
    player_t p = {.mo=&actor, .viewz=33*u, .extralight=3};
    for (int blocks = 3; blocks <= 11; ++blocks) {
        for (int mode = 0; mode <= 1; ++mode) {
            R_SetViewSize(blocks, mode);
            int pending = setsizeneeded;
            R_ExecuteSetViewSize();
            int lights[LIGHTLEVELS][MAXLIGHTSCALE];
            for (int i = 0; i < LIGHTLEVELS; i++)
                for (int j = 0; j < MAXLIGHTSCALE; j++) lights[i][j] = scalelight[i][j]-maps;
            printf("viewport %d %d %d %d %d %d %d %d %u %u %u %u %u %u %u\n",
                   pending, setsizeneeded, viewwidth, viewheight, centeryfrac,
                   projection, pspritescale, pspriteiscale, clipangle,
                   pixel_hash(viewangletox, 4096*sizeof(int)),
                   pixel_hash(xtoviewangle, (viewwidth+1)*sizeof(angle_t)),
                   pixel_hash(screenheightarray, viewwidth*sizeof(short)),
                   pixel_hash(distscale, viewwidth*sizeof(int)),
                   pixel_hash(yslope, viewheight*sizeof(int)), pixel_hash(lights, sizeof(lights)));
            printf("callbacks %d %d %d %d %d\n", colfunc == basecolfunc,
                   colfunc == (mode ? R_DrawColumnLow : R_DrawColumn),
                   fuzzcolfunc == (mode ? R_DrawFuzzColumnLow : R_DrawFuzzColumn),
                   transcolfunc == (mode ? R_DrawTranslatedColumnLow : R_DrawTranslatedColumn),
                   spanfunc == (mode ? R_DrawSpanLow : R_DrawSpan));
            p.fixedcolormap = mode ? 17 : 0;
            viewangleoffset = (blocks-7)*0x10000000;
            R_SetupFrame(&p);
            printf("eye %d %d %d %d %d %u %d %d %d %d %d %d\n", viewplayer == &p,
                   framecount, viewx, viewy, viewz, viewangle, viewsin, viewcos, extralight, sscount,
                   fixedcolormap ? (int)(fixedcolormap-maps) : -1,
                   mode && walllights == scalelightfixed && walllights[47] == fixedcolormap);
            rw_normalangle = viewangle + ANG45;
            for (int d = 0; d < 4; ++d) {
                rw_distance = d == 0 ? 0 : d == 1 ? u : d == 2 ? 111*u : 28000*u;
                printf("scale %d %d %d %d\n", rw_distance, R_ScaleFromGlobalAngle(viewangle),
                       R_ScaleFromGlobalAngle(viewangle+ANG45), R_ScaleFromGlobalAngle(viewangle-ANG90));
            }
        }
    }
    viewplayer = NULL;
    viewangleoffset = 0;
    fixedcolormap = NULL;
}

extern void R_StoreWallRange(int, int);
extern short openings[];
static unsigned wall_hash;
static void record_column(void)
{
    int vals[] = {dc_x, dc_yl, dc_yh, dc_iscale, dc_texturemid, dc_source[0],
                  (int)(dc_colormap - maps)};
    wall_hash = wall_hash*33 + pixel_hash(vals, sizeof(vals));
}

static void wall_ranges(int port)
{
    _Static_assert(offsetof(drawseg_t, sprtopclip) == 40 && offsetof(line_t, flags) == 24
                   && offsetof(seg_t, sidedef) == 24 && ML_MAPPED == 256, "wall ABI");
    const int u = FRACUNIT;
    const int stone = R_TextureNumForName("SKY1");
    const int bars = R_TextureNumForName("MIDBARS1");
    vertex_t a = {96*u, 64*u}, b = {96*u, -64*u};
    line_t wall = {.v1=&a, .v2=&b};
    side_t face = {.textureoffset=17*u, .rowoffset=-3*u, .toptexture=stone, .bottomtexture=stone};
    sector_t near = {.ceilingheight=96*u, .lightlevel=128, .floorpic=3, .ceilingpic=5};
    sector_t far = near;
    seg_t edge = {.v1=&a, .v2=&b, .offset=5*u, .angle=ANG270,
                  .sidedef=&face, .linedef=&wall, .frontsector=&near};
    mobj_t actor = {0};
    player_t p = {.mo=&actor, .viewz=40*u};
    for (int i = 0; i < 320; ++i) negonearray[i] = -1;
    for (int k = 0; k < 16; ++k) {
        R_SetViewSize(11, k&1);
        R_ExecuteSetViewSize();
        p.fixedcolormap = (k&2) ? 7 : 0;
        R_SetupFrame(&p);
        R_ClearPlanes();
        R_ClearDrawSegs();
        colfunc = record_column;
        wall_hash = 0;
        wall.flags = (k&1 ? ML_DONTPEGTOP : 0) | (k&4 ? ML_DONTPEGBOTTOM : 0);
        near.ceilingpic = k >= 14 ? skyflatnum : 5;
        far = near;
        far.ceilingheight = (k == 12 ? -8 : k == 10 ? 128 : 70)*u;
        far.floorheight = (k == 13 ? 100 : k == 11 ? -12 : 16)*u;
        far.lightlevel = k%2 ? 160 : 128;
        curline = &edge;
        frontsector = &near;
        backsector = edge.backsector = k < 4 ? NULL : &far;
        face.midtexture = k < 4 ? stone : k < 8 ? 0 : bars;
        ceilingplane = R_FindPlane(near.ceilingheight, near.ceilingpic, near.lightlevel);
        floorplane = R_FindPlane(0, near.floorpic, near.lightlevel);
        rw_angle1 = R_PointToAngle(a.x, a.y);
        int lo = centerx-21, hi = centerx+6;
        R_StoreWallRange(lo, hi);
        drawseg_t *d = drawsegs;
        printf("wall %d %d %d %d %d %d %d %d %d %d %d %d %d %d %u %u %u\n",
               k, wall.flags, (int)(ds_p-drawsegs), d->x1, d->x2, rw_distance,
               d->scale1, d->scale2, d->scalestep, d->silhouette, d->sprtopclip != NULL,
               d->sprbottomclip != NULL, d->maskedtexturecol != NULL, (int)(lastopening-openings),
               pixel_hash(ceilingclip, viewwidth*2), pixel_hash(floorclip, viewwidth*2), wall_hash);
        if (d->maskedtexturecol) {
            R_RenderMaskedSegRange(d, lo+2, hi-1);
            unsigned first = wall_hash;
            R_RenderMaskedSegRange(d, lo, hi);
            printf("masked %d %u %u %u\n", k, first, wall_hash,
                   pixel_hash(openings, (lastopening-openings)*2));
        }
    }
    // This case would access memory beyond finetangent in the original C.
    // Test the ports against the known table layout of the reference image.
    if (port) {
        int x = centerx + 8;
        edge.angle = 0;
        rw_angle1 = ANG90;
        far = near;
        R_ClearPlanes();
        R_ClearDrawSegs();
        R_StoreWallRange(x, x);
        unsigned index = xtoviewangle[x] >> ANGLETOFINESHIFT;
        if (index < 4096 || index >= 8192 || !drawsegs[0].maskedtexturecol) exit(9);
        int hyp = R_PointToDist(a.x, a.y);
        int delta = face.textureoffset + edge.offset - FixedMul(hyp, finesine[0]);
        int expected = (delta - FixedMul(finesine[index-4096], rw_distance)) >> FRACBITS;
        if (drawsegs[0].maskedtexturecol[x] != (short)expected) {
            fprintf(stderr, "Edge-on wall column differs at angle index %u\n", index);
            exit(9);
        }
    }
    viewplayer = NULL;
    fixedcolormap = NULL;
    curline = NULL;
    sidedef = NULL;
    linedef = NULL;
    frontsector = backsector = NULL;
}

extern void R_InitSpriteLumps(void);
extern void R_InitColormaps(void);
extern void R_DrawColumnInCache(column_t *, byte *, int, int);
extern int numtextures, numflats, flatmemory, texturememory, spritememory;
extern int *texturewidthmask, *texturecompositesize;
extern short **texturecolumnlump;

static void materials(void)
{
    _Static_assert(sizeof(spriteframe_t) == 28 && sizeof(spritedef_t) == 16
                   && sizeof(side_t) == 24 && offsetof(mobj_t, sprite) == 60, "texture ABI");
    byte posts[] = {0,4,0,17,33,49,55,0, 6,2,0,71,92,0, 255};
    for (int y = -6; y <= 8; ++y) {
        byte cache[10];
        memset(cache, 0xab, sizeof(cache));
        R_DrawColumnInCache((column_t *)posts, cache+1, y, 8);
        printf("patch %d %u\n", y, pixel_hash(cache, sizeof(cache)));
    }
    R_InitSpriteLumps();
    R_InitColormaps();
    printf("lumps %d %d %d %d %d %u %u %u %u\n", numtextures, firstflat, numflats,
           firstspritelump, numspritelumps, pixel_hash(spritewidth, numspritelumps*4),
           pixel_hash(spriteoffset, numspritelumps*4), pixel_hash(spritetopoffset, numspritelumps*4),
           pixel_hash(colormaps, 8192));
    char *names[] = {"-", "sky1", "Sky2", "MIDBARS1", "MIDGRATE", "NO SUCH!"};
    for (int i = 0; i < 6; ++i) {
        int t = R_CheckTextureNumForName(names[i]);
        printf("material %d %d %d\n", i, t, t < 0 ? -1 : textureheight[t]);
    }
    for (int t = 0; t < numtextures; ++t) {
        int width = texturewidthmask[t]+1;
        unsigned h = 0;
        for (int x = 0; x < width; ++x) {
            if (texturecolumnlump[t][x] < 0) {
                byte *col = R_GetColumn(t, x-width);
                h = h*33 + pixel_hash(col, textureheight[t] >> 16);
                if (col != R_GetColumn(t, x+width)) exit(8);
            }
        }
        printf("columns %d %d %d %d %u\n", t, width, textureheight[t], texturecompositesize[t], h);
    }
    sector_t rooms[] = {{.floorpic=1, .ceilingpic=3}, {.floorpic=3, .ceilingpic=5}};
    side_t wall = {.toptexture=2, .bottomtexture=2, .midtexture=3};
    spriteframe_t frame = {0};
    for (int i = 0; i < 8; i++) frame.lump[i] = i;
    spritedef_t def = {.numframes=1, .spriteframes=&frame};
    mobj_t actor = {.sprite=0};
    boolean playback = demoplayback;
    sectors = rooms;
    numsectors = 2;
    sides = &wall;
    numsides = 1;
    sprites = &def;
    numsprites = 1;
    P_InitThinkers();
    actor.thinker.function.acp1 = (actionf_p1)P_MobjThinker;
    P_AddThinker(&actor.thinker);
    for (int skip = 0; skip <= 1; skip++) {
        demoplayback = skip;
        flatmemory = texturememory = spritememory = -42;
        R_PrecacheLevel();
        printf("prefetch %d %d %d %d\n", skip, flatmemory, texturememory, spritememory);
    }
    demoplayback = playback;
    P_InitThinkers();
    sprites = NULL;
    sides = NULL;
    sectors = NULL;
    numsprites = numsides = numsectors = 0;
}

extern vissprite_t *R_NewVisSprite(void);
extern void R_DrawSprite(vissprite_t *);
static int paint_count;
static unsigned sprite_hash;
static byte translations[768];
static void record_sprite_column(void)
{
    int data[] = {dc_x, dc_yl, dc_yh, dc_iscale, dc_texturemid, dc_source[0],
                  dc_colormap ? (int)(dc_colormap-maps) : -1,
                  dc_translation ? (int)(dc_translation-translations) : -1};
    sprite_hash = sprite_hash*33 + pixel_hash(data, sizeof(data));
    ++paint_count;
}

static void sprite_render(void)
{
    _Static_assert(sizeof(vissprite_t) == 80 && offsetof(vissprite_t, colormap) == 64
                   && offsetof(player_t, psprites) == 272 && sizeof(pspdef_t) == 24
                   && offsetof(sector_t, validcount) == 88 && offsetof(sector_t, thinglist) == 96,
                   "sprite ABI");
    _Static_assert(MAXVISSPRITES == 128 && pw_invisibility == 2 && MF_TRANSSHIFT == 26
                   && MF_SHADOW == 0x40000 && MF_TRANSLATION == 0xc000000, "sprite flags");
    R_InitSprites(sprnames);
    for (int i = 0; i < numsprites; ++i) {
        spritedef_t *def = sprites+i;
        printf("sprite %d %d %u\n", i, def->numframes,
               pixel_hash(def->spriteframes, def->numframes*sizeof(spriteframe_t)));
    }
    R_ClearSprites();
    for (int i = 0; i < MAXVISSPRITES; ++i) {
        vissprite_t *s = R_NewVisSprite();
        s->scale = (i*43)%17;
    }
    vissprite_t *overflow = R_NewVisSprite();
    printf("sprite-limit %d %d\n", (int)(vissprite_p-vissprites), overflow == R_NewVisSprite());
    R_SortVisSprites();
    int count = 0;
    for (vissprite_t *s = vsprsortedhead.next; s != &vsprsortedhead; s = s->next) {
        if (++count > MAXVISSPRITES || s->next->prev != s) exit(10);
        printf("sprite-sort %d %d %d\n", count, (int)(s-vissprites), s->scale);
    }
    const int u = FRACUNIT;
    sector_t room = {.lightlevel=128};
    subsector_t leaf = {.sector=&room};
    mobj_t hero = {.subsector=&leaf};
    mobj_t mob[5] = {{0}};
    room.thinglist = mob;
    for (int i = 0; i < 5; ++i) {
        mob[i].x = (i == 0 ? 2 : i == 1 ? 44 : 96+i)*u;
        mob[i].y = (i == 4 ? 800 : 16*i-8)*u;
        mob[i].sprite = SPR_TROO;
        mob[i].flags = i == 1 ? MF_SHADOW : i == 2 ? (2 << MF_TRANSSHIFT) : 0;
        mob[i].frame = i == 3 ? FF_FULLBRIGHT : 0;
        mob[i].snext = i == 4 ? NULL : &mob[i+1];
    }
    state_t state = {.sprite=SPR_PUNG, .frame=0};
    player_t player = {.mo=&hero, .viewz=32*u};
    player.psprites[0].state = &state;
    player.psprites[0].sx = 160*u;
    player.psprites[0].sy = 40*u;
    colormaps = maps;
    translationtables = translations;
    for (int i = 0; i < 16; ++i) {
        R_SetViewSize(11, i/8);
        R_ExecuteSetViewSize();
        colfunc = basecolfunc = transcolfunc = fuzzcolfunc = record_sprite_column;
        dc_translation = NULL;
        player.powers[pw_invisibility] = i%3 == 0 ? 140 : 0;
        player.fixedcolormap = i%4 == 0 ? 5 : 0;
        player.extralight = i-7;
        for (int j = 0; j < 5; ++j) mob[j].angle = i*ANG45;
        R_SetupFrame(&player);
        R_ClearSprites();
        R_ClearDrawSegs();
        R_AddSprites(&room);
        R_AddSprites(&room);
        for (vissprite_t *s = vissprites; s < vissprite_p; ++s)
            printf("project %d %d %d %d %d %d %d %d %d %d\n", i, s->x1, s->x2, s->patch,
                   s->texturemid, s->scale, s->xiscale, s->startfrac, s->gzt,
                   s->colormap ? (int)(s->colormap-maps) : -1);
        drawseg_t *d = ds_p++;
        d->x1 = centerx-8;
        d->x2 = centerx+8;
        d->scale1 = d->scale2 = 8*u;
        d->silhouette = SIL_BOTH;
        d->tsilheight = INT_MIN;
        d->bsilheight = INT_MAX;
        d->sprtopclip = screenheightarray;
        d->sprbottomclip = negonearray;
        d->maskedtexturecol = NULL;
        paint_count = sprite_hash = 0;
        R_DrawMasked();
        printf("paint-sprite %d %d %u %d\n", i, paint_count, sprite_hash, colfunc == basecolfunc);
    }
    R_ClearDrawSegs();
    R_ClearSprites();
    viewplayer = NULL;
    fixedcolormap = NULL;
}

extern byte *xlatab;
extern int usemouse;
extern void WritePCXfile(char *, byte *, int, int, byte *);
static int clip_calls;

static boolean clip_patch(patch_t *patch, int x, int y)
{
    ++clip_calls;
    return x >= 0 && y >= 0 && x + patch->width <= 320 && y + patch->height <= 200;
}

static void check_pcx(char *path, byte *pixels, int w, int h, byte *palette)
{
    FILE *f = fopen(path, "rb");
    byte header[128], colors[768];
    if (!f || fread(header, 1, sizeof(header), f) != sizeof(header)) exit(11);
    // The original leaves the reserved header byte unspecified.
    header[64] = 0;
    for (int i = 0; i < w*h; ++i) {
        int c = fgetc(f);
        if (c == 0xc1) c = fgetc(f);
        if (c != pixels[i]) exit(12);
    }
    if (fgetc(f) != 12 || fread(colors, 1, 768, f) != 768
        || memcmp(colors, palette, 768) || fgetc(f) != EOF) exit(13);
    printf("pcx %s %u %u\n", path, pixel_hash(header, sizeof(header)), pixel_hash(colors, 768));
    fclose(f);
}

extern const wbstartstruct_t *DoomStatAt(unsigned index);

static void statistics(void)
{
    char **saved = myargv, *args[] = {"doom", "-statdump", "stats.txt", NULL};
    int count = myargc;
    wbstartstruct_t level = {0};
    myargv = args;
    myargc = 1;
    StatCopy(&level);
    if (DoomStatAt(0)) exit(17);
    myargc = 3;
    for (int i = 0; i < 35; ++i) {
        level.epsd = i / 9;
        level.last = i % 9;
        level.next = (i+1) % 9;
        level.maxkills = i*9;
        level.maxitems = i*3;
        level.partime = i*35;
        level.pnum = i%4;
        level.plyr[i%4].in = 1;
        level.plyr[i%4].frags[(i+1)%4] = i-1;
        level.plyr[i%4].score = i*123;
        StatCopy(&level);
    }
    memset(&level, 0, sizeof(level));
    StatDump();
    if (DoomStatAt(32) || M_FileExists("stats.txt")) exit(17);
    for (int i = 0; i < 32; ++i) {
        const wbstartstruct_t *s = DoomStatAt(i);
        if (!s || s->partime != i*35) exit(17);
        printf("statistics %d %u\n", i, pixel_hash(s, sizeof(*s)));
    }
    myargv = saved;
    myargc = count;
}

static void files_and_strings(int port)
{
    char buf[40], lump[8], *copy;
    const char *numbers[] = {"0", "012", "09", "0x1f", "  0XEE", "0779", "-12x", "+87", "n/a"};
    for (int i = 0; i < 9; ++i) {
        int n = 777, ok = M_StrToInt(numbers[i], &n);
        printf("parse %d %d %d\n", i, ok, n);
    }
    for (size_t n = 0; n <= 14; ++n) {
        memset(buf, '!', sizeof(buf));
        buf[39] = 0;
        int a = M_StringCopy(buf, "e1m1", n);
        int b = M_StringConcat(buf, ".lmp", n);
        unsigned h = pixel_hash(buf, sizeof(buf));
        int written = M_snprintf(buf, n, "%s %03d", "demo", 12);
        printf("copy %d %d %d %u %d %u\n", (int)n, a, b, h, written, pixel_hash(buf, sizeof(buf)));
    }
    char text[] = "The WALKway.WaD";
    char *t = M_StrCaseStr(text, "kWaY");
    printf("search %d %d %d %d %d %d %d\n", t ? (int)(t-text) : -1,
           M_StrCaseStr(text, "longer than the entire string") == NULL,
           M_StrCaseStr(text, "") == text, M_StringStartsWith(text, text),
           M_StringEndsWith(text, text), M_StringStartsWith(text, "The"),
           M_StringEndsWith(text, ".wad"));
    copy = M_StringDuplicate(text);
    M_ForceUppercase(copy);
    printf("uppercase %s %s\n", text, copy);
    free(copy);
    char *a = M_StringReplace("aaaabaaa", "aa", "xyZ");
    char *b = M_StringReplace("xx/yy/x", "x", "");
    char *c = M_StringReplace(text, "lost", "unchanged");
    char *d = M_StringJoin("a", "bc", "", "d", "ef", NULL);
    char *e = M_StringJoin("1","2","3","4","5","6","7","8","9","A","B","C","D","E","F","G","H",NULL);
    printf("strings %s %s %s %s %s\n", a, b, c, d, e);
    free(a); free(b); free(c); free(d); free(e);
    if (port) {
        // The original loops forever on an empty needle.
        char *safe = M_StringReplace(text, "", "ignored");
        if (!safe || safe == text || strcmp(safe, text)) exit(15);
        free(safe);
    }
    M_ExtractFileBase("levels" DIR_SEPARATOR_S "e1m1.lmp", lump);
    printf("lump %u\n", pixel_hash(lump, 8));
    M_ExtractFileBase("LongerThanEight.lmp", lump);
    printf("lump %u\n", pixel_hash(lump, 8));
    char *tmp = M_TempFile("echo.tmp");
    printf("temp %d\n", M_StringEndsWith(tmp, DIR_SEPARATOR_S "echo.tmp"));
    free(tmp);
    char *path = "saves" DIR_SEPARATOR_S "test.bin";
    M_MakeDirectory("saves");
    if (M_FileExists(path) || !M_WriteFile(path, buf, sizeof(buf))) exit(15);
    FILE *f = fopen(path, "rb");
    if (!f || fseek(f, 7, SEEK_SET)) exit(15);
    long length = M_FileLength(f);
    printf("file %d %ld %ld\n", M_FileExists(path), length, ftell(f));
    fclose(f);
    byte *data;
    int size = M_ReadFile(path, &data);
    if (size != sizeof(buf) || memcmp(buf, data, size)) exit(15);
    printf("read %d %u\n", size, pixel_hash(data, size));
    Z_Free(data);
}

static void scaling(void)
{
    screen_mode_t *modes[] = {
        &mode_scale_1x, &mode_scale_2x, &mode_scale_3x, &mode_scale_4x, &mode_scale_5x,
        &mode_stretch_1x, &mode_stretch_2x, &mode_stretch_3x, &mode_stretch_4x, &mode_stretch_5x,
        &mode_squash_1x, &mode_squash_2x, &mode_squash_3x, &mode_squash_4x, &mode_squash_5x,
    };
    static byte src[64000], dst[1613*1200];
    byte palette[768];
    char **saved = myargv, *args[] = {"doom", "-scanline", NULL};
    int count = myargc;
    myargv = args;
    myargc = 1;
    for (int i = 0; i < 64000; ++i) src[i] = i*71 + i/3 + i/320;
    for (int pass = 0; pass < 2; ++pass) {
        for (int i = 0; i < 768; ++i) palette[i] = i*13 + i/(3+pass) + pass*37;
        I_ResetScaleTables(palette);
        myargc = 1 + pass;
        for (int i = 0; i < 15; ++i) {
            screen_mode_t *m = modes[i];
            if (m->InitMode) m->InitMode(palette);
            int pitch = m->width+13, bytes = pitch*m->height;
            if (pitch > 1613 || m->height > 1200 || bytes <= 0) abort();
            I_InitScale(src, dst, pitch);
            memset(dst, 0xab, bytes);
            int part = m->DrawScreen(11, 13, 287, 163);
            unsigned clip = pixel_hash(dst, bytes);
            int full = m->DrawScreen(0, 0, 320, 200);
            printf("scale %d %d %d %d %d %d %u %d %u\n", pass, i, m->width,
                   m->height, m->poor_quality, part, clip, full, pixel_hash(dst, bytes));
        }
    }
    myargv = saved;
    myargc = count;
}

extern void F_DrawPatchCol(int x, patch_t *p, int column);

enum { WIDE_PATCH_BYTES = 8 + 576 * (4 + 11) };

static void numbered_columns(byte *data, int width, int height)
{
    // Encode each source column number in the top and bottom pixels.
    patch_t *patch = (patch_t *)data;
    patch->width = width;
    patch->height = height;
    for (int x = 0; x < width; ++x) {
        int offset = 8 + 4*width + 11*x;
        byte posts[] = {0, 1, 0, x, 0, height-1, 1, 0, x >> 8, 0, 255};
        memcpy(data + 8 + 4*x, &offset, sizeof(offset));
        memcpy(data + offset, posts, sizeof(posts));
    }
}

static void wide_patch(int width, int height)
{
    // The transparent middle and both guard rows must remain untouched.
    static byte data[WIDE_PATCH_BYTES];
    static byte bar[SCREENWIDTH * (ST_HEIGHT + 2)], page[SCREENWIDTH * (SCREENHEIGHT + 2)];
    numbered_columns(data, width, height);
    patch_t *patch = (patch_t *)data;
    byte *guarded = height == ST_HEIGHT ? bar : page;
    byte *old = I_VideoBuffer;
    memset(guarded, 0xa5, SCREENWIDTH * (height + 2));
    if (height == ST_HEIGHT) {
        V_UseBuffer(guarded + SCREENWIDTH);
        V_DrawPatch(0, 0, patch);
    } else {
        I_VideoBuffer = guarded + SCREENWIDTH;
        V_RestoreBuffer();
        M_ClearBox(dirtybox);
        V_DrawPatchDirect(0, 0, patch);
        if (dirtybox[BOXLEFT] != 0 || dirtybox[BOXRIGHT] != SCREENWIDTH-1 ||
            dirtybox[BOXBOTTOM] != 0 || dirtybox[BOXTOP] != SCREENHEIGHT-1) exit(12);
    }
    I_VideoBuffer = old;
    V_RestoreBuffer();
    for (int y = -1; y <= height; ++y) {
        for (int x = 0; x < SCREENWIDTH; ++x) {
            int source = (width - SCREENWIDTH)/2 + x;
            byte expected = y == 0 ? source : y == height-1 ? source >> 8 : 0xa5;
            if (guarded[(y+1)*SCREENWIDTH+x] != expected) {
                fprintf(stderr, "Wide patch %dx%d differs at (%d, %d)\n", width, height, x, y);
                exit(12);
            }
        }
    }
}

static void canvas(int port)
{
    static byte dest[64000], other[64000], tint[65536], xlat[65536];
    byte *old = I_VideoBuffer;
    // WAD patches are packed. Exercise an unaligned column directory.
    _Alignas(4) byte patchdata[] = {0, 3,0, 6,0, 1,0, 2,0, 20,0,0,0, 32,0,0,0, 39,0,0,0,
                       0,2,0,11,22,0, 4,1,0,33,0, 255,
                       2,2,0,44,55,0, 255, 1,3,0,66,77,88,0, 255};
    patch_t *patch = (patch_t *)(patchdata + 1);
    byte tile[21];
    for (int i = 0; i < 21; ++i) tile[i] = i*51;
    for (int i = 0; i < 64000; ++i) other[i] = i*37 + i/29;
    for (int i = 0; i < 65536; ++i) {
        tint[i] = i*7 + i/256*13;
        xlat[i] = i*29 - i/256*3;
    }
    I_VideoBuffer = dest;
    for (int i = 0; i < 3; ++i) F_DrawPatchCol(319-i, patch, i);
    printf("ending-columns %08x\n", pixel_hash(dest, sizeof(dest)));
    memset(dest, 0, sizeof(dest));
    tinttable = tint;
    xlatab = xlat;
    V_Init();
    V_RestoreBuffer();
    // The original C renderer rejects graphics wider than the screen.
    if (port) {
        wide_patch(426, 200);
        wide_patch(560, 200);
        wide_patch(426, 32);
        wide_patch(576, 32);
    }
    M_ClearBox(dirtybox);
    V_SetPatchClipCallback(clip_patch);
    V_DrawPatch(-1, 0, patch);
    V_DrawPatchFlipped(320, 200, patch);
    V_DrawXlaPatch(3, -2, patch);
    V_DrawRawScreen(other);
    V_DrawBlock(313, 197, 7, 3, tile);
    V_CopyRect(291, 189, other, 29, 11, 2, 157);
    V_DrawPatch(4, 4, patch);
    V_DrawPatchDirect(40, 9, patch);
    V_DrawPatchFlipped(117, 12, patch);
    V_DrawTLPatch(33, 28, patch);
    V_DrawAltTLPatch(33, 30, patch);
    V_DrawXlaPatch(34, 31, patch);
    V_DrawShadowedPatch(90, 130, patch);
    printf("canvas %d %u %u\n", clip_calls, pixel_hash(dest, 64000), pixel_hash(dirtybox, 16));
    V_UseBuffer(other);
    V_DrawPatch(1, 2, patch);
    V_DrawFilledBox(24, 6, 39, 54, 511);
    V_DrawBox(8, 12, 65, 56, 260);
    int oldmouse = usemouse;
    usemouse = 1;
    V_DrawMouseSpeedBox(6);
    V_DrawMouseSpeedBox(72);
    usemouse = oldmouse;
    V_SetPatchClipCallback(NULL);
    V_RestoreBuffer();
    printf("surface %d %u %u %u\n", clip_calls, pixel_hash(dest, 64000), pixel_hash(other, 64000),
           pixel_hash(dirtybox, 16));
    byte *palette = W_CacheLumpName("PLAYPAL", PU_CACHE);
    WritePCXfile("shot00.pcx", tile, 7, 3, palette);
    check_pcx("shot00.pcx", tile, 7, 3, palette);
    V_ScreenShot("shot%02d.%s");
    check_pcx("shot01.pcx", dest, 320, 200, palette);
    I_VideoBuffer = old;
    V_RestoreBuffer();
    tinttable = xlatab = NULL;
}

static void framebuffer(void)
{
    static pixel_t output[DOOMGENERIC_RESX * DOOMGENERIC_RESY];
    static byte copy[SCREENWIDTH * SCREENHEIGHT];
    byte palette[768];
    int argc = myargc;
    char **argv = myargv;
    byte *video = I_VideoBuffer;
    pixel_t *buffer = DG_ScreenBuffer;
    DG_ScreenBuffer = output;
    for (size_t i = 0; i < sizeof(palette); i++) palette[i] = 19*i + i/5;

    for (int mode = 0; mode < 4; mode++) {
        char *options[] = {"test", "-gfxmode", mode < 2 ? "rgba8888" : "rgb565", "-scaling", "1", NULL};
        myargc = mode % 2 ? 5 : 3;
        myargv = options;
        I_InitGraphics();
        for (size_t i = 0; i < sizeof(copy); i++) I_VideoBuffer[i] = i + 11*(i/320);
        I_ReadScreen(copy);
        printf("screen %d %d %d %08x\n", mode, screenvisible, fb_scaling, pixel_hash(copy, sizeof(copy)));
        for (usegamma = 0; usegamma < 5; usegamma++) {
            uint16_t sparse[512];
            uint32_t row[512];
            memset(sparse, 0xa5, sizeof(sparse));
            memset(row, 0x5a, sizeof(row));
            memset(output, 0x3c, sizeof(output));
            I_SetPalette(palette);
            cmap_to_rgb565(sparse, copy, 256);
            cmap_to_fb((byte *)row, copy, 256);
            I_FinishUpdate();
            printf("pixels %d %d %u %08x %08x %08x\n", mode, usegamma, frames_presented,
                   pixel_hash(sparse, sizeof(sparse)), pixel_hash(row, sizeof(row)),
                   pixel_hash(output, sizeof(output)));
        }
        usegamma = 0;
        int index = I_GetPaletteIndex(20, 10, 5);
        printf("palette-index %d\n", index);
        I_ShutdownGraphics();
    }
    I_VideoBuffer = video;
    DG_ScreenBuffer = buffer;
    myargc = argc;
    myargv = argv;
}

extern void D_ReceiveTic(ticcmd_t *, boolean *);
extern void D_ConnectNetGame(void);
extern void D_CheckNetGame(void);
_Static_assert(offsetof(player_t, message) == 232, "player notice ABI");
static void sessions(void)
{
    char **old_args = myargv;
    int old_count = myargc;
    char *args[] = {"test", "-record", "-left", "-solo-net", "-right", "-longtics", "-avg", NULL};
    myargv = args;
    startmap = 3;
    startepisode = 2;
    startskill = sk_hard;
    deathmatch = 1;
    for (int i = 0; i < 3; i++) {
        myargc = 3 + 2*i;
        timelimit = i == 2 ? 20 : i + 1;
        consoleplayer = 2;
        autostart = false;
        D_ConnectNetGame();
        D_CheckNetGame();
        printf("session %d %d %d %d %d %d %d %d %d %d\n", netgame, autostart,
               viewangleoffset, lowres_turn, consoleplayer, playeringame[0], playeringame[1],
               playeringame[2], playeringame[3], ticdup);
    }
    // Exercise the engine's callback table before installing the test hooks.
    // An observer processes events and advances the menu without queuing input.
    extern short skullAnimCounter, whichSkull;
    boolean was_drone = drone, was_single = singletics;
    drone = true;
    singletics = false;
    skullAnimCounter = 1;
    whichSkull = 0;
    ticks = 9000;
    D_StartGameLoop();
    ticks += 35;
    NetUpdate();
    printf("menu-tic %d %d\n", whichSkull, skullAnimCounter);
    drone = was_drone;
    singletics = was_single;
    myargv = old_args;
    myargc = old_count;
}

extern int lasttime;
_Static_assert(sizeof(ticcmd_t) == 16 && offsetof(ticcmd_t, buttons) == 5 &&
               offsetof(net_gamesettings_t, new_sync) == 44 &&
               offsetof(net_connect_data_t, player_class) == 64, "command loop ABI");
static int event_tics, menu_tics, built;
static unsigned loop_hash;
static void process_events(void) { event_tics++; }
static void run_menu(void) { menu_tics++; }
static void build_cmd(ticcmd_t *cmd, int n)
{
    built++;
    cmd->forwardmove = n % 69;
    cmd->angleturn = n * 13;
    cmd->chatchar = 32 + n % 80;
    cmd->buttons = n % 2 ? BT_SPECIAL | 2 : BT_ATTACK;
}
static void run_cmd(ticcmd_t *cmds, boolean *players)
{
    unsigned mask = 0;
    for (int i = 0; i < NET_MAXPLAYERS; i++) {
        if (!players[i]) continue;
        mask |= 1u << i;
        loop_hash = loop_hash * 33 + cmds[i].angleturn + 19 * cmds[i].buttons + cmds[i].chatchar;
    }
    if (gametic < 6 || gametic >= 254)
        printf("command %d %u %d %d %d %d %08x\n", gametic, mask, cmds->forwardmove,
               cmds->chatchar, cmds->buttons, cmds[1].chatchar, loop_hash);
}
static void game_loop(void)
{
    static loop_interface_t hooks = {process_events, build_cmd, run_cmd, run_menu};
    net_connect_data_t info = {.player_class = 7};
    net_gamesettings_t settings = {.map = 17, .skill = 3};
    int online = D_InitNetGame(&info);
    D_RegisterLoopCallbacks(&hooks);
    D_StartNetGame(&settings, NULL);
    printf("game-settings %d %d %d %d %d %d %d %d %d\n", online, settings.num_players,
           settings.player_classes[0], settings.consoleplayer, settings.ticdup,
           settings.extratics, settings.new_sync, settings.map, settings.skill);
    ticdup = 2;
    singletics = true;
    gametic = 0;
    ticks = 10000;
    D_StartGameLoop();
    ticcmd_t remote[NET_MAXPLAYERS] = {{0}};
    boolean mask[NET_MAXPLAYERS] = {false, true};
    remote[1].chatchar = 'R';
    remote[1].buttons = BT_SPECIAL;
    net_client_connected = true;
    D_ReceiveTic(remote, mask);
    TryRunTics();
    net_client_connected = false;
    D_ReceiveTic(remote, mask);
    for (int i = 1; i < 132; ++i) TryRunTics();
    singletics = false;
    ticks += 400;
    NetUpdate();
    TryRunTics();
    printf("loop %d %d %d %d %d %08x\n", event_tics, menu_tics, built, gametic, lasttime, loop_hash);
    D_QuitNetGame();
}

extern void DoomInitTables(void);

static void sound_tables(void)
{
    _Static_assert(sizeof(musicinfo_t) == 32 && sizeof(sfxinfo_t) == 64
                   && offsetof(sfxinfo_t, priority) == 20 && offsetof(sfxinfo_t, link) == 24
                   && NUMMUSIC == 68 && NUMSFX == 109 && sfx_chgun == 86, "sound tables");
    for (int i = 0; i < NUMMUSIC; ++i) {
        musicinfo_t *s = &S_music[i];
        printf("track %d %s %d %d %d\n", i, s->name ? s->name : "-", s->lumpnum,
               s->data == NULL, s->handle == NULL);
    }
    for (int i = 0; i < NUMSFX; ++i) {
        sfxinfo_t *s = &S_sfx[i];
        printf("effect %d %s %d %d %d %d %d %d %d %d %d\n", i, s->name, s->priority,
               s->link == NULL, s->link == &S_sfx[sfx_pistol], s->pitch, s->volume,
               s->usefulness, s->lumpnum, s->numchannels, !s->tagname && !s->driver_data);
    }
}

static void messages(void)
{
    for (int i = 0; i < NUM_QUITMESSAGES; ++i) {
        const char *first = doom1_endmsg[i], *second = doom2_endmsg[i];
        printf("messages %d %u %u\n", i, pixel_hash(first, strlen(first)),
               pixel_hash(second, strlen(second)));
    }
}

extern int DoomSpatial(mobj_t *listener, mobj_t *source, int *volume, int *pan);

static void mixer(void)
{
    static const int offsets[][2] = {
        {0,0}, {1,-1}, {-199,0}, {150,100}, {0,200}, {-900,-430},
        {0,-1199}, {1200,0}, {1201,0}, {1280,1280}
    };
    mobj_t ear = {0}, source[4] = {0};
    consoleplayer = 1;
    players[1].mo = &ear;
    snd_channels = 2;
    S_Init(96, 80);
    for (int k = 0; k < 4; ++k) {
        gamemap = k & 1 ? 8 : 1;
        S_SetSfxVolume(k < 2 ? 111 : 7);
        for (int i = 0; i < 10; ++i) {
            source[0].x = offsets[i][0]*FRACUNIT;
            source[0].y = offsets[i][1]*FRACUNIT;
            for (unsigned j = 0; j < 8; ++j) {
                ear.angle = j*ANG45;
                int v = -1, p = -1;
                int audible = DoomSpatial(&ear, source, &v, &p);
                printf("spatial %d %d %u %d %d %d\n", k, i, j, audible, v, p);
            }
        }
    }
    gamemap = 1;
    S_SetSfxVolume(96);
    S_StartSound(source, sfx_pistol);
    source[0].x = source[0].y = 0;
    int sounds[] = {sfx_pistol, sfx_shotgn, sfx_sawidl, sfx_itemup, sfx_chgun, sfx_chgun};
    for (int i = 0; i < 6; ++i) {
        S_StartSound(&source[i%4], sounds[i]);
        printf("channel %d", i);
        for (int j = 0; j < 5; ++j) printf(" %d", S_sfx[sounds[j]].usefulness);
        puts("");
    }
    S_StopSound(source);
    S_UpdateSounds(&ear);
    S_StartSound(NULL, sfx_pistol);
    S_StartSound(NULL, sfx_pistol);
    printf("audio %d %d %d\n", S_sfx[sfx_pistol].usefulness, S_sfx[sfx_chgun].usefulness,
           S_sfx[sfx_pistol].lumpnum);
    gamemode = retail;
    for (int i = 1; i <= 4; ++i) {
        gameepisode = i;
        for (int j = 1; j <= 9; ++j) {
            gamemap = j;
            S_Start();
            int active = 0;
            for (int song = 1; song < NUMMUSIC; ++song)
                if (S_music[song].data) active = song;
            if (!active) exit(18);
            printf("track %d %d %d %d\n", i, j, active, S_music[active].lumpnum);
        }
    }
    snd_musicdevice = SNDDEVICE_SB;
    S_StartMusic(mus_intro);
    S_PauseSound();
    S_ResumeSound();
    S_ChangeMusic(mus_intro, true);
    printf("intro %d %d\n", S_music[mus_introa].data != NULL, S_MusicPlaying());
    S_PauseSound();
    S_StopMusic();
    S_Shutdown();
    players[1].mo = NULL;
}

static void discover_games(void)
{
    char **saved = myargv, *args[] = {"doom", "-iwad", "wads" DIR_SEPARATOR_S "FrEeDooM1.WAD", NULL};
    int count = myargc;
    GameMission_t mission = none;
    myargv = args;
    myargc = 1;
    for (int m = doom; m <= none; ++m) {
        for (int mode = shareware; mode <= indetermined; ++mode) {
            printf("suggest %d %d %s %s %s\n", m, mode, D_SaveGameIWADName(m),
                   D_SuggestIWADName(m, mode), D_SuggestGameName(m, mode));
        }
    }
    M_MakeDirectory("wads");
    char *files[] = {"tnt.wad", "doom1.wad", "heretic1.wad", "freedoom1.wad", args[2]};
    for (int i = 0; i < 5; ++i)
        if (!M_WriteFile(files[i], "IWAD", 4)) exit(19);
    char *found = D_FindIWAD(IWAD_MASK_DOOM, &mission);
    printf("auto %s %d\n", found, mission);
    free(found);
    myargc = 3;
    found = D_FindIWAD(IWAD_MASK_DOOM, &mission);
    printf("explicit %d %d\n", found == args[2], mission);
    found = D_FindIWAD(IWAD_MASK_HEXEN, &mission);
    printf("filtered %d %d\n", found == args[2], mission);
    char *missing = "not-present.wad";
    printf("absent %d %d\n", D_FindWADByName(missing) == NULL,
           D_TryFindWADByName(missing) == missing);
    const iwad_t **all = D_FindAllIWADs(IWAD_MASK_DOOM | IWAD_MASK_HERETIC);
    for (int i = 0; all[i]; ++i) {
        const iwad_t *w = all[i];
        printf("found %s %d %d %s\n", w->name, w->mission, w->mode, w->description);
    }
    free(all);
    myargv = saved;
    myargc = count;
}

static void control(char *name, int *value)
{
    int saved = *value;
    *value = -777;
    int bound = M_SetVariable(name, "30");
    if (!bound || *value == -777) exit(20);
    printf("binding %s %d %d\n", name, saved, *value);
    *value = saved;
}

static void controls(void)
{
#define KEY(k) control("key_" #k, &key_##k)
#define MOUSE(k) control("mouseb_" #k, &mouseb##k)
#define JOY(k) control("joyb_" #k, &joyb##k)
    M_ApplyPlatformDefaults();
    M_BindBaseControls();
    KEY(right); KEY(left); KEY(up); KEY(down); KEY(strafeleft); KEY(straferight);
    KEY(fire); KEY(use); KEY(strafe); KEY(speed); KEY(pause); KEY(message_refresh);
    MOUSE(fire); MOUSE(strafe); MOUSE(forward); MOUSE(strafeleft); MOUSE(straferight);
    MOUSE(use); MOUSE(backward); JOY(fire); JOY(strafe); JOY(use); JOY(speed);
    JOY(strafeleft); JOY(straferight); control("joyb_menu_activate", &joybmenu);
    control("dclick_use", &dclick_use);
    M_BindWeaponControls();
    KEY(weapon1); KEY(weapon2); KEY(weapon3); KEY(weapon4);
    KEY(weapon5); KEY(weapon6); KEY(weapon7); KEY(weapon8);
    KEY(prevweapon); KEY(nextweapon); JOY(prevweapon); JOY(nextweapon);
    MOUSE(prevweapon); MOUSE(nextweapon);
    M_BindMapControls();
    KEY(map_north); KEY(map_south); KEY(map_east); KEY(map_west);
    KEY(map_zoomin); KEY(map_zoomout); KEY(map_toggle); KEY(map_maxzoom);
    KEY(map_follow); KEY(map_grid); KEY(map_mark); KEY(map_clearmark);
    M_BindMenuControls();
    KEY(menu_activate); KEY(menu_up); KEY(menu_down); KEY(menu_left); KEY(menu_right);
    KEY(menu_back); KEY(menu_forward); KEY(menu_confirm); KEY(menu_abort);
    KEY(menu_help); KEY(menu_save); KEY(menu_load); KEY(menu_volume); KEY(menu_detail);
    KEY(menu_qsave); KEY(menu_endgame); KEY(menu_messages); KEY(menu_qload);
    KEY(menu_quit); KEY(menu_gamma); KEY(menu_incscreen); KEY(menu_decscreen);
    KEY(menu_screenshot); KEY(demo_quit); KEY(spy);
    M_BindChatControls(8);
    KEY(multi_msg);
    for (int i = 0; i < 8; ++i) {
        char name[32];
        snprintf(name, sizeof(name), "key_multi_msgplayer%d", i+1);
        control(name, &key_multi_msgplayer[i]);
    }
    M_BindHereticControls();
    KEY(flyup); KEY(flydown); KEY(flycenter); KEY(lookup); KEY(lookdown);
    KEY(lookcenter); KEY(invleft); KEY(invright); KEY(useartifact);
    M_BindHexenControls();
    KEY(jump); MOUSE(jump); JOY(jump); KEY(arti_all); KEY(arti_health);
    KEY(arti_poisonbag); KEY(arti_blastradius); KEY(arti_teleport);
    KEY(arti_teleportother); KEY(arti_egg); KEY(arti_invulnerability);
    M_BindStrifeControls();
    KEY(message_refresh); KEY(jump); KEY(invquery); KEY(mission);
    control("key_lookUp", &key_lookup); control("key_lookDown", &key_lookdown);
    control("key_invLeft", &key_invleft); control("key_invRight", &key_invright);
    control("key_useHealth", &key_usehealth); control("key_invPop", &key_invpop);
    control("key_invKey", &key_invkey); control("key_invHome", &key_invhome);
    control("key_invEnd", &key_invend); control("key_invUse", &key_invuse);
    control("key_invDrop", &key_invdrop);
#undef KEY
#undef MOUSE
#undef JOY
}

static void configuration(void)
{
    char **saved = myargv, *args[] = {"doom", "-config", "main.cfg", "-extraconfig", "extra.cfg", NULL};
    int count = myargc;
    int port = 0, replacement = 0;
    /* The variable is a C float. A wider write would reach the guard. */
    struct { float value; int guard; } acceleration = {0, 7};
    char *nickname = NULL, name[] = "Daisy";
    char value[20];
    printf("unbound %d %d %d\n", M_SetVariable("comport", "7"),
           M_GetIntVariable("comport"), M_GetStrVariable("savedir") == NULL);
    M_BindVariable("opl_io_port", &port);
    M_BindVariable("nickname", &nickname);
    M_BindVariable("mouse_acceleration", &acceleration.value);
    M_SetVariable("nickname", name);
    name[0] = 'X';
    M_SetVariable("mouse_acceleration", "2.125");
    if (acceleration.value != 2.125f || acceleration.guard != 7) {
        fprintf(stderr, "M_SetVariable wrote more or less than a C float\n");
        exit(28);
    }
    M_SetVariable("opl_io_port", "0x388");
    printf("typed %s %d %d %d %d %d\n", M_GetStrVariable("nickname"),
           (int)(M_GetFloatVariable("mouse_acceleration")*1000), M_GetIntVariable("opl_io_port"),
           M_GetIntVariable("nickname"), M_GetStrVariable("opl_io_port") == NULL,
           M_GetFloatVariable("key_use") == 0);
    M_BindVariable("opl_io_port", &replacement);
    M_SetVariable("opl_io_port", "010");
    printf("rebound %d %d %d\n", port, replacement, M_GetIntVariable("opl_io_port"));
    for (int i = -2; i <= 129; ++i) {
        snprintf(value, sizeof(value), "%d", i);
        M_SetVariable("key_use", value);
        printf("scan %d %d %d\n", i, key_use, M_GetIntVariable("key_use"));
    }
    myargv = args;
    myargc = 1;
    M_SetConfigFilenames("doom.cfg", "more.cfg");
    M_SetConfigDir(NULL);
    M_LoadDefaults();
    M_SetConfigDir("");
    char *dir = M_GetSaveGameDir("doom.wad");
    printf("empty [%s]\n", dir);
    free(dir);
    M_SetConfigDir("prefs");
    dir = M_GetSaveGameDir("doom.wad");
    printf("saves %s %s\n", configdir, dir);
    free(dir);
    myargc = 5;
    M_LoadDefaults();
    M_SaveDefaultsAlternate("a.cfg", "b.cfg");
    M_SaveDefaults();
    if (M_FileExists("main.cfg") || M_FileExists("a.cfg")) exit(21);
    myargc = count;
    myargv = saved;
}

_Static_assert(offsetof(player_t, message) == 232 && offsetof(player_t, cmd.chatchar) == 16 &&
               sfx_tink == 87 && sfx_radio == 108 && exe_chex == 9, "HUD bindings");
extern boolean chat_on, message_dontfuckwithme;
extern int showMessages;
extern void HU_Stop(void);
extern void HU_queueChatChar(char c);

static void hud_key(int type, int key, int ch)
{
    event_t e = {type, key, ch, 0, 0};
    int used = HU_Responder(&e);
    printf("hud-key %d %d %d %d %d\n", type, key, ch, used, chat_on);
}

static void hud_frame(void)
{
    memset(screen, 31, sizeof(screen));
    HU_Erase();
    HU_Drawer();
    frame("hud");
}

static void hud(void)
{
    HU_Init();
    consoleplayer = 1;
    V_UseBuffer(screen);
    automapactive = true;
    for (int mission = doom; mission <= heretic; ++mission) {
        gamemission = mission;
        gameversion = mission == pack_chex ? exe_chex : exe_final;
        int levels = mission == doom ? 45 : mission <= pack_plut ? 32 : 5;
        for (int i = 0; i < levels; ++i) {
            gameepisode = mission == doom ? i/9+1 : 2;
            gamemap = mission == doom ? i%9+1 : i+1;
            HU_Start();
            hud_frame();
        }
    }
    gamemission = doom;
    gameversion = exe_ultimate;
    gameepisode = gamemap = 1;
    HU_Start();
    automapactive = false;
    netgame = false;
    showMessages = false;
    player_t *local = &players[consoleplayer];
    local->message = "wait";
    HU_Ticker();
    printf("hidden %d\n", local->message != NULL);
    message_dontfuckwithme = true;
    HU_Ticker();
    local->message = "second";
    showMessages = true;
    for (int i = 1; i <= 2*HU_MSGTIMEOUT; i++) {
        HU_Ticker();
        if (i == 1 || i % HU_MSGTIMEOUT == 0 || i % HU_MSGTIMEOUT == HU_MSGTIMEOUT-1) {
            printf("priority %d %d %d\n", i, local->message != NULL, message_dontfuckwithme);
            hud_frame();
        }
    }
    key_message_refresh = KEY_ENTER;
    key_multi_msg = 't';
    hud_key(ev_keydown, KEY_ENTER, KEY_ENTER);
    hud_frame();
    hud_key(ev_keydown, 't', 't');
    netgame = true;
    for (int i = 0; i < MAXPLAYERS; i++) {
        playeringame[i] = i != 3;
        players[i].cmd.chatchar = 0;
        key_multi_msgplayer[i] = 'a'+i;
    }
    hud_key(ev_keydown, 'd', 'd');
    for (int i = 0; i < 33; ++i) {
        hud_key(ev_keydown, 'b', 'b');
        printf("self %s\n", local->message);
    }
    hud_key(ev_keydown, 'c', 'c');
    hud_key(ev_keydown, KEY_RSHIFT, 0);
    hud_key(ev_keyup, 'z', 'z');
    hud_key(ev_keydown, 'h', 'H');
    hud_key(ev_keydown, 'i', 'i');
    hud_frame();
    hud_key(ev_keydown, KEY_ENTER, KEY_ENTER);
    printf("last %s\n", local->message);
    hud_key(ev_keydown, 't', 't');
    hud_key(ev_keydown, KEY_ESCAPE, KEY_ESCAPE);
    hud_key(ev_keydown, KEY_RALT, 0);
    for (int digit = '0'; digit <= '9'; digit++) {
        hud_key(ev_keydown, 't', 't');
        hud_key(ev_keydown, 'x', 'x');
        hud_key(ev_keydown, digit, digit);
        printf("macro %s ", local->message);
        for (int ch; (ch = HU_dequeueChatChar()) != 0;) printf("%02x", ch);
        puts("");
    }
    hud_key(ev_keyup, KEY_RALT, 0);
    for (int i = 0; i < 130; ++i) HU_queueChatChar(i%90+32);
    printf("overflow %s ", local->message);
    for (int ch; (ch = HU_dequeueChatChar()) != 0;) printf("%02x", ch);
    puts("");
    for (int target = 1; target <= HU_BROADCAST; ++target) {
        gamemode = target == HU_BROADCAST ? commercial : retail;
        const int seq[] = {target, 'a'+target, 'b', KEY_BACKSPACE, KEY_ENTER, KEY_ENTER};
        for (int k = 0; k < 6; ++k) {
            players[2].cmd.chatchar = seq[k];
            HU_Ticker();
            if (players[2].cmd.chatchar) exit(22);
        }
        printf("notify %d %d %d\n", target, S_sfx[sfx_tink].usefulness, S_sfx[sfx_radio].usefulness);
        hud_frame();
    }
    HU_Stop();
    netgame = false;
    V_RestoreBuffer();
}

_Static_assert(sizeof(state_t) == 40 && offsetof(state_t, nextstate) == 24 &&
               sizeof(mobjinfo_t) == 92 && sizeof(spriteframe_t) == 28 &&
               PU_CACHE == 8 && PU_LEVEL == 5 && mus_victor == 31 && mus_evil == 63 &&
               mus_bunny == 30 && mus_read_m == 65 && S_PLAY_ATK1 == 154, "finale ABI");
extern int finalestage, castnum, casttics, castframes, castonmelee;
extern unsigned finalecount;
extern boolean castdeath, castattacking;
extern state_t *caststate;
extern char *finaletext, *finaleflat;
extern gameaction_t gameaction;

static void finale_frame(unsigned tic)
{
    finalecount = tic;
    memset(screen, 20, sizeof(screen));
    F_Drawer();
    frame("finale");
}

static void wide_panorama(void)
{
    // Episode 3 scrolls between two pictures. Only the left one is wide.
    static byte left[WIDE_PATCH_BYTES], right[WIDE_PATCH_BYTES];
    numbered_columns(left, 560, SCREENHEIGHT);
    numbered_columns(right, 320, SCREENHEIGHT);
    wad_file_t pages[2] = {{.mapped = left}, {.mapped = right}};
    lumpinfo_t *a = &lumpinfo[W_GetNumForName("PFUB2")];
    lumpinfo_t *b = &lumpinfo[W_GetNumForName("PFUB1")];
    lumpinfo_t saved_a = *a, saved_b = *b;
    a->wad_file = &pages[0];
    b->wad_file = &pages[1];
    a->position = b->position = 0;
    finalecount = 550;  // halfway through the scroll
    memset(screen, 0xa5, sizeof(screen));
    F_Drawer();
    *a = saved_a;
    *b = saved_b;
    for (int x = 0; x < SCREENWIDTH; ++x) {
        int expected = x < 160 ? 120+160+x : x-160;
        int source = screen[x] + 256*screen[(SCREENHEIGHT-1)*SCREENWIDTH+x];
        if (source != expected) {
            fprintf(stderr, "Panorama column %d drew %d instead of %d\n", x, source, expected);
            exit(12);
        }
    }
}

static void finale(int port)
{
    event_t down = {ev_keydown, 'x', 'x', 0, 0}, up = {ev_keyup, 'x', 'x', 0, 0};
    I_VideoBuffer = screen;
    V_UseBuffer(screen);
    for (int i = 0; i < 4; i++) players[i].cmd.buttons = 0;
    gamemode = retail;
    gameversion = exe_ultimate;
    gamemission = doom;
    gamemap = 8;
    for (gameepisode = 1; gameepisode <= 4; gameepisode++) {
        viewactive = automapactive = true;
        wipegamestate = GS_LEVEL;
        F_StartFinale();
        printf("episode %d %d %d %d %d %s %u %d\n", gameepisode, gameaction, gamestate,
               viewactive, automapactive, finaleflat, (unsigned)strlen(finaletext), F_Responder(&down));
        finale_frame(0);
        finale_frame(12);
        finale_frame(13);
        finale_frame(175);
        finale_frame(3*strlen(finaletext)+250);
        F_Ticker();
        printf("art %d %u %d %d\n", finalestage, finalecount, (int)wipegamestate, S_music[mus_bunny].data != NULL);
        finale_frame(0);
        if (gameepisode == 1) {
            gamemode = shareware;
            finale_frame(1);
            gamemode = retail;
        }
        if (gameepisode == 3) {
            if (port) wide_panorama();
            unsigned timeline[] = {230, 232, 379, 550, 869, 870, 1129, 1130, 1179, 1180, 1185, 1190, 1195, 1200, 1205, 1210, 1270};
            for (size_t i = 0; i < sizeof(timeline)/sizeof(timeline[0]); i++) finale_frame(timeline[i]);
        }
    }
    /* Phase 1 has the artwork and flats, but lacks these two Phase 2 music lumps. */
    S_music[mus_read_m].lumpnum = W_GetNumForName("D_E1M1");
    S_music[mus_evil].lumpnum = W_GetNumForName("D_E1M2");
    gamemode = commercial;
    gameversion = exe_final;
    gameepisode = 1;
    for (gamemission = doom2; gamemission <= pack_plut; gamemission++) {
        int maps[] = {6, 11, 20, 30, 15, 31};
        for (int i = 0; i < 6; i++) {
            gamemap = maps[i];
            F_StartFinale();
            printf("story %d %d %s %u %08x\n", gamemission, gamemap, finaleflat,
                   (unsigned)strlen(finaletext), pixel_hash(finaletext, strlen(finaletext)));
            finale_frame(190);
            if (gamemap == 30) continue;
            finalecount = 50;
            players[3].cmd.buttons = BT_ATTACK;
            F_Ticker();
            printf("early %d\n", gameaction);
            F_Ticker();
            printf("advance %d\n", gameaction);
            players[3].cmd.buttons = 0;
        }
    }
    gamemission = doom2;
    gamemap = 30;
    F_StartFinale();
    finalecount = 51;
    players[2].cmd.buttons = BT_USE;
    F_Ticker();
    players[2].cmd.buttons = 0;
    for (int actor = 0; actor < 17; ++actor) {
        printf("cast %d %d %d %d\n", finalestage, castnum, castdeath, F_Responder(&up));
        /* The Phase 1 WAD omits some Phase 2 sprites. Keep testing their
         * state transitions, and draw every frame present in this WAD. */
        spritedef_t *def = &sprites[caststate->sprite];
        if ((caststate->frame & FF_FRAMEMASK) < def->numframes) {
            F_Drawer();
            frame("cast");
        } else if (port) {
            /* The C drawer dereferences a missing frame. The port must
             * still paint the backdrop and caption without crashing. */
            V_DrawPatch(0, 0, W_CacheLumpName("BOSSBACK", PU_CACHE));
            unsigned background = pixel_hash(screen, 320*170);
            unsigned plain = pixel_hash(screen+320*170, 320*30);
            memset(screen, 0, sizeof(screen));
            F_Drawer();
            if (pixel_hash(screen, 320*170) != background
                || pixel_hash(screen+320*170, 320*30) == plain) exit(24);
        }
        for (int i = 0; i < 280; ++i) {
            F_Ticker();
            if (i%17 == 0 || casttics == 1)
                printf("cycle %d %d %d %d %d %d\n", castnum, (int)(caststate-states), casttics,
                       castframes, castonmelee, castattacking);
        }
        int first = F_Responder(&down);
        printf("hit %d %d %d %d %d\n", first, F_Responder(&down), castdeath, (int)(caststate-states), casttics);
        int old = castnum;
        for (int i = 0; castnum == old && i < 500; ++i) F_Ticker();
        if (castnum == old) exit(23);
    }
    gameversion = exe_chex;
    gamemode = retail;
    gamemission = pack_chex;
    gamemap = 5;
    F_StartFinale();
    printf("chex %s %u\n", finaleflat, (unsigned)strlen(finaletext));
    S_StopMusic();
    V_RestoreBuffer();
}

_Static_assert(sizeof(mobj_t) == 224 && offsetof(mobj_t, target) == 176 &&
               wp_nochange == 10 && am_noammo == 5 && S_CHAIN1 == 52 && S_SAW == 67 &&
               S_PLAY_ATK2 == 155 && MT_ROCKET == 33 && MT_PLASMA == 34 && MT_BFG == 35 &&
               MT_EXTRABFG == 42 && MF_JUSTATTACKED == 128 && sfx_punch == 83, "weapon constants");
extern void P_SetPsprite(player_t *player, int position, statenum_t state);
extern void P_CalcSwing(player_t *player);
extern boolean P_CheckAmmo(player_t *player);
extern void A_BFGSpray(mobj_t *projectile);
extern void A_Saw(player_t *player, pspdef_t *weapon);
extern void A_Punch(player_t *player, pspdef_t *weapon);
extern void A_FireShotgun2(player_t *player, pspdef_t *weapon);
extern void A_Lower(player_t *player, pspdef_t *weapon);
extern int swingx, swingy, bulletslope, prndindex;

static int layer_state(pspdef_t *p)
{
    return p->state ? (int)(p->state - states) : -1;
}

static void weapons(void)
{
    sector_t room = {.ceilingheight = 128*FRACUNIT};
    subsector_t leaf = {.sector = &room};
    mobj_t actor = {.subsector = &leaf, .x = FRACUNIT, .y = 3*FRACUNIT, .height = 56*FRACUNIT};
    player_t *p = &players[0];
    consoleplayer = 0;
    P_InitThinkers();
    bmapwidth = bmapheight = numnodes = 0;
    subsectors = &leaf;
    M_ClearRandom();
    int rounds[] = {0, 1, 2, 3, 39, 40, 41};
    for (gamemode = shareware; gamemode <= commercial; ++gamemode) {
        for (int w = 0; w < NUMWEAPONS; w++) {
            for (int j = 0; j < 7; j++) {
                for (int set = 0; set < 5; set++) {
                    memset(p, 0, sizeof(*p));
                    p->mo = &actor;
                    p->health = 100;
                    p->readyweapon = w;
                    p->pendingweapon = wp_nochange;
                    for (int i = 0; i < NUMWEAPONS; ++i)
                        p->weaponowned[i] = set == 0 || (i+set)%4 == 0;
                    for (int i = 0; i < 4; ++i)
                        p->ammo[i] = set == 0 || set == i+1 ? rounds[j] : 0;
                    int ok = P_CheckAmmo(p);
                    printf("ammo %d %d %d %d %d %d %d\n", gamemode, w, j, set, ok,
                           p->pendingweapon, layer_state(p->psprites));
                }
            }
        }
    }
    gamemode = commercial;
    for (int w = 0; w < NUMWEAPONS; ++w) {
        memset(p, 0, sizeof(*p));
        p->mo = &actor;
        actor.player = p;
        actor.state = &states[S_PLAY];
        actor.angle = (unsigned)w*ANG45;
        p->health = 100;
        p->readyweapon = w;
        p->weaponowned[w] = true;
        for (int i = 0; i < NUMAMMO; ++i) p->ammo[i] = 100;
        P_SetupPsprites(p);
        for (int i = 0; i < 140; ++i) {
            leveltime = i+200;
            p->bob = i*9031;
            p->cmd.buttons = i >= 20 && i < 86 ? BT_ATTACK : 0;
            if (i == 100) p->pendingweapon = wp_pistol;
            P_CalcSwing(p);
            P_MovePsprites(p);
            pspdef_t *gun = p->psprites, *flash = gun+1;
            printf("weapon-tic %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d\n",
                   w, i, swingx, swingy, layer_state(gun), gun->tics, gun->sx, gun->sy,
                   layer_state(flash), flash->tics, flash->sx, flash->sy, p->readyweapon, p->pendingweapon,
                   p->ammo[0], p->ammo[1], p->ammo[2], p->ammo[3], p->refire, p->attackdown,
                   p->extralight, prndindex, bulletslope, (int)(actor.state-states));
        }
    }
    for (mobj_t *mo = room.thinglist; mo; mo = mo->snext) {
        printf("projectile %d %u %d %d %d %d %d %d\n", mo->type, mo->angle, mo->x, mo->y, mo->z,
               mo->momx, mo->momy, mo->target == &actor);
        if (mo->type == MT_BFG) A_BFGSpray(mo);
    }
    short empty[] = {1, -1};
    mobj_t enemy = {.subsector=&leaf, .info=&mobjinfo[MT_TROOP], .type=MT_TROOP,
                    .health=100000, .height=56*FRACUNIT, .radius=20*FRACUNIT,
                    .flags=MF_SHOOTABLE, .state=&states[S_TROO_RUN1]};
    mobj_t *head = &enemy;
    blockmap = blockmaplump = empty;
    bmapwidth = bmapheight = 1;
    bmaporgx = bmaporgy = 0;
    blocklinks = &head;
    actor.x = 24*FRACUNIT;
    actor.y = 64*FRACUNIT;
    enemy.x = actor.x+49*FRACUNIT;
    for (int i = -12; i <= 12; i += 3) {
        enemy.y = actor.y+i*FRACUNIT;
        actor.angle = 0;
        actor.flags = 0;
        p->readyweapon = wp_chainsaw;
        A_Saw(p, p->psprites);
        printf("saw %d %d %u %d\n", i, enemy.health, actor.angle, actor.flags);
        actor.angle = 0;
        p->powers[pw_strength] = i > 0;
        p->readyweapon = wp_fist;
        A_Punch(p, p->psprites);
        printf("punch %d %d %u %d %d\n", i, enemy.health, actor.angle, enemy.momx, enemy.momy);
    }
    mobj_t ball = {.target=&actor, .type=MT_BFG};
    A_BFGSpray(&ball);
    p->readyweapon = wp_supershotgun;
    p->ammo[am_shell] = 10;
    A_FireShotgun2(p, p->psprites);
    printf("spread %d %d %d %d %d\n", enemy.health, enemy.momx, enemy.momy, prndindex, bulletslope);
    blockmap = blockmaplump = NULL;
    bmapwidth = bmapheight = 0;
    blocklinks = NULL;
    p->health = 0;
    p->playerstate = PST_DEAD;
    p->psprites[0].sy = 128*FRACUNIT;
    A_Lower(p, p->psprites);
    printf("down %d %d\n", layer_state(p->psprites), p->psprites[0].sy);
    p->playerstate = PST_LIVE;
    A_Lower(p, p->psprites);
    printf("gone %d %d\n", layer_state(p->psprites), p->psprites[0].sy);
    P_SetPsprite(p, ps_flash, S_NULL);
    P_InitThinkers();
    subsectors = NULL;
    p->mo = NULL;
}

_Static_assert(SPR_ARM1 == 55 && SPR_BON1 == 60 && SPR_SGN2 == 93 && MT_CLIP == 63 &&
               MT_CHAINGUN == 73 && MT_SHOTGUN == 77 && BASETHRESHOLD == 100 &&
               MF_CORPSE == 0x100000 && MF_COUNTITEM == 0x800000, "pickup constants");
extern int clipammo[NUMAMMO];
extern boolean P_GiveAmmo(player_t *p, ammotype_t ammo, int n);
extern boolean P_GiveWeapon(player_t *p, weapontype_t weapon, boolean dropped);
extern boolean P_GivePower(player_t *p, int power);

static void spawn_test_player(player_t *p, mobj_t *body, subsector_t *leaf)
{
    memset(p, 0, sizeof(*p));
    memset(body, 0, sizeof(*body));
    body->player = p;
    body->subsector = leaf;
    body->height = 56*FRACUNIT;
    body->state = &states[S_PLAY];
    body->info = &mobjinfo[MT_PLAYER];
    body->flags = MF_SHOOTABLE | MF_SOLID;
    p->mo = body;
    p->health = body->health = 42;
    p->readyweapon = wp_pistol;
    p->pendingweapon = wp_nochange;
    for (int i = 0; i < NUMAMMO; ++i) p->maxammo[i] = maxammo[i];
}

static void pickups(void)
{
    player_t *p = &players[1];
    sector_t room = {.ceilingheight=128*FRACUNIT};
    subsector_t leaf = {.sector=&room};
    mobj_t body;
    consoleplayer = 1;
    automapactive = false;
    subsectors = &leaf;
    bmapwidth = bmapheight = numnodes = 0;
    memset(players, 0, sizeof(players));
    P_InitThinkers();
    for (int i = 0; i < NUMAMMO; i++) printf("clips %d %d\n", maxammo[i], clipammo[i]);
    for (gameskill = sk_baby; gameskill <= sk_nightmare; ++gameskill) {
        for (int a = 0; a < NUMAMMO; ++a) {
            for (int w = wp_fist; w <= wp_shotgun; ++w) {
                spawn_test_player(p, &body, &leaf);
                p->readyweapon = w;
                p->weaponowned[wp_chaingun] = p->weaponowned[wp_shotgun] = true;
                p->weaponowned[wp_plasma] = p->weaponowned[wp_missile] = true;
                int counts[] = {0, 1, 5, 100, 1};
                for (int i = 0; i < 5; ++i) {
                    int ok = P_GiveAmmo(p, a, counts[i]);
                    printf("give %d %d %d %d %d %d\n", gameskill, a, w, ok, p->pendingweapon, p->ammo[a]);
                }
            }
        }
    }
    gameskill = sk_medium;
    for (int pass = 0; pass < 5; ++pass) {
        gamemode = pass == 0 ? shareware : commercial;
        netgame = pass >= 2;
        deathmatch = pass < 3 ? 0 : pass-2;
        for (int s = SPR_ARM1; s <= SPR_SGN2; ++s) {
            if (s > SPR_ARM2 && s < SPR_BON1) continue;
            spawn_test_player(p, &body, &leaf);
            for (int j = 0; j < 3; ++j) {
                mobj_t item = {.sprite=s, .flags=MF_NOSECTOR | MF_NOBLOCKMAP | MF_COUNTITEM};
                if (pass & 1) item.flags |= MF_DROPPED;
                if (j == 0) item.z = pass & 1 ? -8*FRACUNIT-1 : body.height+1;
                if (j == 2) item.z = -8*FRACUNIT;
                p->message = NULL;
                P_TouchSpecialThing(&item, &body);
                printf("pickup %d %d %d %d %d %d %d %d %d %d %d %d %d %d %u %u %u %u %u %u [%s]\n",
                       pass,s,j,item.thinker.function.acp1 != NULL,p->health,body.health,p->armorpoints,
                       p->armortype,p->itemcount,p->bonuscount,p->pendingweapon,p->backpack,body.flags,
                       p->readyweapon,pixel_hash(p->powers,sizeof(p->powers)),pixel_hash(p->cards,sizeof(p->cards)),
                       pixel_hash(p->weaponowned,sizeof(p->weaponowned)),pixel_hash(p->ammo,sizeof(p->ammo)),
                       pixel_hash(p->maxammo,sizeof(p->maxammo)),prndindex,p->message ? p->message : "");
            }
        }
    }
    netgame = false;
    deathmatch = 0;
    gameversion = exe_ultimate;
    mobj_t attacker = {.type=MT_TROOP, .x=23*FRACUNIT, .y=-17*FRACUNIT};
    for (int test = 0; test < 6; ++test) {
        for (int armor = 0; armor < 3; ++armor) {
            int hits[] = {0, 1, 5, 25, 42, 120, 1000};
            for (int i = 0; i < 7; ++i) {
                spawn_test_player(p, &body, &leaf);
                room.special = test == 1 ? 11 : 0;
                if (test == 2) p->cheats = CF_GODMODE;
                if (test == 3) P_GivePower(p,pw_invulnerability);
                if (test == 4) body.flags |= MF_SKULLFLY;
                gameskill = test == 5 ? sk_baby : sk_medium;
                p->armortype = armor;
                p->armorpoints = armor*9;
                P_DamageMobj(&body,&attacker,&attacker,hits[i]);
                printf("damage %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d\n",
                       test,armor,i,p->health,body.health,p->damagecount,p->armorpoints,p->armortype,
                       body.momx,body.momy,body.flags,body.threshold,p->playerstate,
                       p->attacker == &attacker,(int)(body.state-states),body.tics,prndindex);
            }
        }
    }
    gameskill = sk_medium;
    spawn_test_player(p,&body,&leaf);
    for (int pass = 0; pass < 3; ++pass) {
        int monsters[] = {MT_WOLFSS,MT_POSSESSED,MT_SHOTGUY,MT_CHAINGUY,MT_SKULL,MT_VILE};
        gameversion = pass == 2 ? exe_chex : exe_doom_1_9;
        for (int i = 0; i < 6; ++i) {
            mobj_t *target = P_SpawnMobj(40*FRACUNIT,0,ONFLOORZ,monsters[i]);
            P_DamageMobj(target,NULL,pass == 1 ? NULL : &body,2000);
            printf("killed %d %d %d %d %d %d %d %d %d %d\n", pass,i,p->killcount,players[0].killcount,
                   target->flags,target->height,(int)(target->state-states),target->tics,
                   room.thinglist->type,!!(room.thinglist->flags & MF_DROPPED));
        }
    }
    for (int i = 0; i < 2; ++i) {
        mobj_t victim;
        spawn_test_player(players+2,&victim,&leaf);
        P_DamageMobj(&victim,NULL,i ? NULL : &body,2000);
        printf("frag %d %d %d\n",i,p->frags[2],players[2].frags[2]);
    }
    P_InitThinkers();
    subsectors = NULL;
    memset(players, 0, sizeof(players));
}

_Static_assert(sizeof(mapthing_t) == 10 && offsetof(mobj_t, spawnpoint) == 204 &&
               offsetof(mobj_t,tracer) == 216 && MT_INV == 56 && MT_INS == 58 &&
               MF_NOTDMATCH == 0x2000000 && MF_INFLOAT == 0x200000, "actor layout");
extern void P_XYMovement(mobj_t *m);
extern void P_ZMovement(mobj_t *m);
extern void P_NightmareRespawn(mobj_t *m);
extern void P_SpawnMapThing(mapthing_t *point);
extern void P_SpawnPlayer(mapthing_t *point);
extern int attackrange;

static void actor_state(const char *label, mobj_t *m)
{
    printf("%s %d %d %d %d %u %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d\n",
           label, m->type,m->x,m->y,m->z,m->angle,m->momx,m->momy,m->momz,m->flags,m->health,
           m->floorz,m->ceilingz,m->height,m->radius,m->sprite,m->frame,m->tics,
           m->state ? (int)(m->state-states) : -1,m->reactiontime,m->lastlook,
           m->spawnpoint.type,m->thinker.function.acp1 == (actionf_p1)P_MobjThinker,
           m->thinker.function.acp1 == (actionf_p1)-1,prndindex);
}

static void actors(void)
{
    sector_t room = {.floorheight=-3*FRACUNIT, .ceilingheight=120*FRACUNIT};
    subsector_t leaf = {.sector=&room};
    subsectors = &leaf;
    numnodes = bmapwidth = bmapheight = 0;
    deathmatch = netgame = nomonsters = respawnmonsters = 0;
    gameskill = sk_medium;
    gameversion = exe_ultimate;
    P_InitThinkers();
    M_ClearRandom();
    mobj_t *dummy = P_SubstNullMobj(NULL);
    dummy->flags = 123;
    dummy->x = dummy->y = dummy->z = 45;
    if (P_SubstNullMobj(NULL) != dummy || dummy->flags || dummy->x || dummy->y || dummy->z) exit(25);
    for (int i = 0; i < NUMMOBJTYPES; ++i) {
        gameskill = (i & 1) ? sk_nightmare : sk_medium;
        mobj_t *m = P_SpawnMobj(i*FRACUNIT, -2*i*FRACUNIT,
                        i%3 == 0 ? ONCEILINGZ : i%3 == 1 ? ONFLOORZ : i, i);
        if (P_SubstNullMobj(m) != m || m->subsector != &leaf || m->info != &mobjinfo[i]) exit(25);
        actor_state("spawn",m);
    }
    gameskill = sk_medium;
    const int speeds[] = {-34*FRACUNIT, -15*FRACUNIT-1, -4096, -4095, 0, 1, 4096, 17*FRACUNIT+1, 40*FRACUNIT};
    mobj_t *runner = P_SpawnMobj(0,0,ONFLOORZ,MT_TROOP);
    for (int x = 0; x < 9; ++x) {
        for (int y = 0; y < 9; ++y) {
            runner->momx = speeds[x];
            runner->momy = speeds[y];
            P_XYMovement(runner);
            actor_state("move",runner);
        }
    }
    for (int pass = 0; pass < 7; ++pass) {
        mobj_t *m = P_SpawnMobj(0,0,40*FRACUNIT,MT_HEAD);
        m->flags = pass == 0 ? MF_FLOAT|MF_NOGRAVITY : pass == 1 ? MF_INFLOAT|MF_FLOAT :
                   pass <= 3 ? MF_SKULLFLY : 0;
        gameversion = pass == 2 ? exe_doom_1_9 : exe_ultimate;
        m->target = runner;
        runner->x = runner->y = 0;
        runner->z = pass ? -20*FRACUNIT : 80*FRACUNIT;
        m->momz = (pass == 4 ? 28 : -16)*FRACUNIT;
        for (int tic = 0; tic < 16; ++tic) {
            P_ZMovement(m);
            actor_state("vertical",m);
        }
    }
    mobj_t *puff = P_SpawnMobj(0,0,0,MT_PUFF);
    for (int i = 0; i < 20 && puff->state; ++i) {
        P_MobjThinker(puff);
        actor_state("puff-tic",puff);
    }
    consoleplayer = 0;
    players[consoleplayer].mo = runner;
    attackrange = MELEERANGE;
    P_SpawnPuff(0,0,8*FRACUNIT);
    actor_state("puff",room.thinglist);
    for (int n = 7; n <= 14; n++) {
        P_SpawnBlood(n,0,32*FRACUNIT,n);
        actor_state("blood",room.thinglist);
    }
    for (int i = 0; i < 6; ++i) {
        mobj_t dest = {.x=runner->x+FRACUNIT*(i*62+1),.y=runner->y-i*32*FRACUNIT,
                       .z=(16-i*7)*FRACUNIT,.flags=i&1 ? MF_SHADOW : 0};
        mobj_t *missile = P_SpawnMissile(runner,&dest,MT_TROOPSHOT);
        actor_state("launch",missile);
        missile->z = missile->ceilingz;
        P_ZMovement(missile);
        actor_state("explode",missile);
    }
    playeringame[2] = true;
    consoleplayer = 0;
    players[2].playerstate = PST_REBORN;
    mapthing_t point = {-55,20,135,3,7};
    P_SpawnMapThing(&point);
    actor_state("hero",players[2].mo);
    printf("start %d %d %d\n",playerstarts[2].x,players[2].viewheight,players[2].readyweapon);
    deathmatch_p = deathmatchstarts;
    point.type = 11;
    for (int i = 0; i < 12; ++i) {
        point.x = i;
        P_SpawnMapThing(&point);
    }
    printf("starts %d %d\n",(int)(deathmatch_p-deathmatchstarts),deathmatchstarts[9].x);
    totalkills = totalitems = 0;
    for (int i = 0; i < 5; ++i) {
        gameskill = i;
        for (int flag = 0; flag < 32; ++flag) {
            point.type = flag & 1 ? 3001 : 2014;
            point.options = flag;
            nomonsters = flag % 5 == 0;
            netgame = i%2;
            mobj_t *old = room.thinglist;
            P_SpawnMapThing(&point);
            printf("filter %d %d %d %d %d\n",i,flag,totalkills,totalitems,room.thinglist != old);
            if (room.thinglist != old) actor_state("placed",room.thinglist);
        }
    }
    netgame = nomonsters = 0;
    gameskill = sk_medium;
    runner->spawnpoint = (mapthing_t){41,-33,225,3001,15};
    P_NightmareRespawn(runner);
    actor_state("reborn",room.thinglist);
    iquehead = iquetail = 0;
    leveltime = 100;
    deathmatch = 2;
    for (int i = 0; i < 130; ++i) {
        mobj_t *item = P_SpawnMobj(0,0,ONFLOORZ,MT_CLIP);
        item->spawnpoint = (mapthing_t){i,11,90,2007,7};
        P_RemoveMobj(item);
    }
    for (int i = -1; i <= 3; ++i) {
        leveltime = 100+30*TICRATE+i;
        P_RespawnSpecials();
        printf("queue %d %d %d %d\n",i,iquehead,iquetail,itemrespawnque[iquetail].x);
        actor_state("item",room.thinglist);
    }
    P_InitThinkers();
    subsectors = NULL;
    deathmatch = iquehead = iquetail = 0;
    memset(players,0,sizeof(players));
}

extern sector_t *GetSectorAtNullAddress(void);

static void levels(void)
{
    gamemode = retail;
    gamemission = doom;
    gameversion = exe_ultimate;
    netgame = deathmatch = demoplayback = demorecording = 0;
    consoleplayer = displayplayer = 0;
    memset(playeringame, 0, sizeof(playeringame));
    playeringame[0] = true;
    P_Init();
    sector_t *glass = GetSectorAtNullAddress();
    printf("glass %d %d %d\n", glass->floorheight, glass->ceilingheight,
           glass == GetSectorAtNullAddress());
    static const int maps[][2] = {{1,1},{2,3},{4,7},{1,1}};
    for (int k = 0; k < 4; ++k) {
        gameepisode = maps[k][0];
        gamemap = maps[k][1];
        gameskill = k == 2 ? sk_hard : sk_medium;
        precache = k == 1;
        deathmatch = k == 3;
        players[0].playerstate = PST_REBORN;
        M_ClearRandom();
        // Simulate a truncated directory entry without changing the WAD.
        int reject = W_GetNumForName("E1M1") + ML_REJECT;
        int length = lumpinfo[reject].size;
        if (k == 3) lumpinfo[reject].size -= 15;
        P_SetupLevel(gameepisode, gamemap, 1, gameskill);
        lumpinfo[reject].size = length;
        printf("level %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d\n",
               gameepisode, gamemap, numvertexes, numsides, numlines, numsectors,
               numsubsectors, numnodes, numsegs, totalkills, totalitems, totalsecret,
               bmaporgx, bmaporgy, bmapwidth, bmapheight);
        printf("geometry %u %u %u %u %d %d %d %d %d %d\n",
               pixel_hash(vertexes, numvertexes*sizeof(*vertexes)),
               pixel_hash(nodes, numnodes*sizeof(*nodes)),
               pixel_hash(rejectmatrix, (numsectors*numsectors+7)/8),
               pixel_hash(blockmap, bmapwidth*bmapheight*sizeof(*blockmap)),
               players[0].mo->x, players[0].mo->y, players[0].mo->z,
               leveltime, wminfo.partime, prndindex);
        unsigned grid = 0, geometry = 0, partitions = 0;
        for (int i = 0; i < numsides; ++i) {
            side_t *s = &sides[i];
            geometry = geometry*33 + pixel_hash(s, 14) + (s->sector-sectors);
        }
        for (int i = 0; i < numlines; ++i) {
            line_t *l = &lines[i];
            geometry = geometry*33 + (l->v1-vertexes)*31 + (l->v2-vertexes);
            geometry = geometry*33 + pixel_hash(&l->dx, 18) + l->slopetype;
            geometry = geometry*33 + pixel_hash(l->bbox, sizeof(l->bbox));
        }
        for (int i = 0; i < numsectors; ++i) {
            sector_t *s = &sectors[i];
            grid = grid*33 + pixel_hash(s, 18) + pixel_hash(s->blockbox, sizeof(s->blockbox));
            grid = grid*33 + s->soundorg.x + 31u*s->soundorg.y;
            for (int j = 0; j < s->linecount; ++j)
                grid = grid*33 + (s->lines[j]-lines);
        }
        for (int i = 0; i < numsubsectors; ++i) {
            subsector_t *s = &subsectors[i];
            partitions = partitions*33 + (s->sector-sectors) + 31*s->firstline + s->numlines;
        }
        for (int i = 0; i < numsegs; ++i) {
            seg_t *s = &segs[i];
            partitions = partitions*33 + (s->v1-vertexes)*31 + (s->v2-vertexes);
            partitions = partitions*33 + s->offset + s->angle + (s->linedef-lines);
            partitions = partitions*33 + (s->sidedef-sides) + (s->frontsector-sectors);
            partitions = partitions*33 + (s->backsector ? s->backsector-sectors : -1);
        }
        printf("partitions %u %u %u %d %d %d %d\n", geometry, grid, partitions,
               (int)(deathmatch_p-deathmatchstarts), players[0].viewz, iquehead, iquetail);
    }
}

static void *save_effect(size_t size, actionf_p1 action)
{
    thinker_t *t = Z_Malloc(size, PU_LEVEL, NULL);
    memset(t, 0, size);
    t->function.acp1 = action;
    P_AddThinker(t);
    return t;
}

static void saves(void)
{
    savegamedir = "save/";
    printf("slots %s %s\n", P_TempSaveGameFile(), P_SaveGameFile(1));
    printf("slot %s\n", P_SaveGameFile(123));
    leveltime = 0xabc123;
    player_t *p = &players[0];
    p->cmd = (ticcmd_t){.forwardmove = -7, .sidemove = 16, .angleturn = -3001,
                        .chatchar = 200, .buttons = 224, .consistancy = 192};
    p->ammo[0] = 42;
    p->damagecount = 99;
    p->didsecret = 1;
    p->message = "vanilla";
    p->attacker = p->mo;
    p->mo->tracer = p->mo;
    p->mo->momz = -112233;
    p->psprites[1].state = &states[345];
    p->psprites[1].sx = -123456;
    sectors[0].floorheight = -33*FRACUNIT;
    sides[0].textureoffset = -13*FRACUNIT;
    lines[0].tag = -88;

    ceiling_t *moving = save_effect(sizeof(*moving), (actionf_p1)T_MoveCeiling);
    moving->sector = &sectors[1];
    moving->olddirection = -1;
    ceiling_t *paused_ceiling = save_effect(sizeof(*paused_ceiling), NULL);
    paused_ceiling->sector = &sectors[2];
    paused_ceiling->speed = 12;
    P_AddActiveCeiling(paused_ceiling);
    vldoor_t *door = save_effect(sizeof(*door), (actionf_p1)T_VerticalDoor);
    door->sector = &sectors[3];
    door->topcountdown = 87;
    floormove_t *floor = save_effect(sizeof(*floor), (actionf_p1)T_MoveFloor);
    floor->sector = &sectors[4];
    floor->texture = -33;
    floor->floordestheight = 123;
    plat_t *lift = save_effect(sizeof(*lift), (actionf_p1)T_PlatRaise);
    lift->sector = &sectors[5];
    lift->wait = -34;
    lightflash_t *flash = save_effect(sizeof(*flash), (actionf_p1)T_LightFlash);
    flash->sector = &sectors[6];
    flash->maxtime = 234;
    strobe_t *strobe = save_effect(sizeof(*strobe), (actionf_p1)T_StrobeFlash);
    strobe->sector = &sectors[7];
    strobe->darktime = 321;
    glow_t *glow = save_effect(sizeof(*glow), (actionf_p1)T_Glow);
    glow->sector = &sectors[8];
    glow->direction = -1;

    control_stream = tmpfile();
    save_stream = tmpfile();
    if (!save_stream || !control_stream) exit(26);
    savegame_error = false;
    ControlHeader("a test");
    ControlPlayers();
    ControlWorld();
    ControlThinkers();
    ControlSpecials();
    ControlEOF();
    P_WriteSaveGameHeader("a test");
    P_ArchivePlayers();
    P_ArchiveWorld();
    P_ArchiveThinkers();
    P_ArchiveSpecials();
    P_WriteSaveGameEOF();
    long n = ftell(control_stream);
    if (n != ftell(save_stream) || savegame_error || control_error) exit(26);
    rewind(control_stream);
    rewind(save_stream);
    for (long i = 0; i < n; ++i) {
        int expected = fgetc(control_stream), actual = fgetc(save_stream);
        if (expected != actual) {
            fprintf(stderr, "Save byte %ld was %d, expected %d\n", i, actual, expected);
            exit(26);
        }
    }
    printf("save-bytes %d\n", (int)n);
    rewind(save_stream);
    fseek(save_stream, SAVESTRINGSIZE, SEEK_SET);
    fputc('?', save_stream);
    rewind(save_stream);
    if (P_ReadSaveGameHeader()) exit(26);
    fclose(save_stream);
    save_stream = control_stream;
    rewind(save_stream);
    leveltime = 0;
    if (!P_ReadSaveGameHeader()) exit(26);
    memset(p, 0, sizeof(*p));
    P_UnArchivePlayers();
    if (p->mo || p->message || p->attacker) exit(26);
    printf("save-player %d %d %d %d %d %d %d %d %d %d %d %d %d\n",
           leveltime, p->cmd.forwardmove, p->cmd.sidemove, p->cmd.angleturn, p->cmd.chatchar,
           p->cmd.consistancy, p->cmd.buttons, p->ammo[0], p->damagecount, p->didsecret,
           (int)(p->psprites[1].state-states), p->psprites[1].sx, p->health);
    sectors[0].floorheight = sides[0].textureoffset = lines[0].tag = 0;
    memset(activeceilings, 0, sizeof(activeceilings));
    memset(activeplats, 0, sizeof(activeplats));
    P_UnArchiveWorld();
    printf("save-geometry %d %d %d\n", sectors[0].floorheight, sides[0].textureoffset, lines[0].tag);
    P_UnArchiveThinkers();
    if (!p->mo || p->mo->player != p || p->mo->tracer || p->mo->target) exit(26);
    actor_state("saved", p->mo);
    P_UnArchiveSpecials();
    if (!P_ReadSaveGameEOF() || savegame_error || ftell(save_stream) != n) exit(26);
    moving = sectors[1].specialdata;
    paused_ceiling = sectors[2].specialdata;
    door = sectors[3].specialdata;
    floor = sectors[4].specialdata;
    lift = sectors[5].specialdata;
    glow = (glow_t *)thinkercap.prev;
    strobe = (strobe_t *)glow->thinker.prev;
    flash = (lightflash_t *)strobe->thinker.prev;
    printf("save-effects %d %d %d %d %d %d %d %d %d %d %d %d\n",
           moving->olddirection, paused_ceiling->speed, !paused_ceiling->thinker.function.acp1,
           door->topcountdown, floor->texture, floor->floordestheight, lift->wait,
           flash->maxtime, strobe->darktime, glow->direction, activeplats[0] == lift,
           activeceilings[0] == moving);
    fclose(save_stream);
    save_stream = control_stream = NULL;
}

extern boolean levelTimer;
extern int levelTimeCount;
extern short numlinespecials;
extern line_t *linespeciallist[];

static void specials(int port)
{
    _Static_assert(MT_BRUISERSHOT==16 && MT_TROOPSHOT==31 && MT_BFG==35 &&
                   pw_ironfeet==3 && donutRaise==11 && FASTDARK==15, "special constants");
    sector_t rooms[4] = {
        {.floorheight=90*FRACUNIT,.ceilingheight=128*FRACUNIT,.tag=83,.lightlevel=120},
        {.floorheight=-3*FRACUNIT,.ceilingheight=100*FRACUNIT,.lightlevel=66},
        {.floorheight=50*FRACUNIT,.ceilingheight=144*FRACUNIT,.lightlevel=34,.floorpic=5},
        {.floorheight=12*FRACUNIT,.ceilingheight=80*FRACUNIT,.lightlevel=50}
    };
    side_t faces[6] = {0};
    line_t walls[3] = {0};
    line_t *links[3] = {walls,walls+1,walls+2};
    sectors = rooms;
    numsectors = 4;
    sides = faces;
    numsides = 6;
    lines = walls;
    numlines = 3;
    rooms[0].lines = links;
    rooms[0].linecount = 1;
    rooms[1].lines = links;
    rooms[1].linecount = 3;
    for (int i = 0; i < 3; ++i) {
        walls[i].flags = ML_TWOSIDED;
        walls[i].sidenum[0] = i*2;
        walls[i].sidenum[1] = i*2+1;
        walls[i].frontsector = faces[2*i].sector = &rooms[1];
        walls[i].backsector = faces[2*i+1].sector = &rooms[i ? i+1 : 0];
        printf("neighbor %d %d %d %d\n", i, twoSided(1,i), (int)(getSide(1,i,0)-faces),
               (int)(getSector(1,i,1)-rooms));
    }
    for (int i = 0; i < 4; ++i) {
        sector_t *s = &rooms[i];
        printf("heights %d %d %d %d %d %d %d %d\n", i, P_FindLowestFloorSurrounding(s),
               P_FindHighestFloorSurrounding(s), P_FindLowestCeilingSurrounding(s),
               P_FindHighestCeilingSurrounding(s), P_FindMinSurroundingLight(s,99),
               P_FindNextHighestFloor(s,0), P_FindNextHighestFloor(s,20*FRACUNIT));
    }
    P_InitThinkers();
    walls[0].tag = 83;
    if (!EV_DoDonut(walls)) exit(27);
    for (int i = 0; i < 2; ++i) {
        floormove_t *f = rooms[i].specialdata;
        printf("donut %d %d %d %d %d %d\n", f->type, f->direction, f->speed,
               f->floordestheight, f->crush, i ? f->texture : -1);
        rooms[i].specialdata = NULL;
    }
    P_InitThinkers();
    int kinds[] = {MT_PLAYER,MT_TROOP,MT_BRUISERSHOT,MT_ROCKET};
    subsector_t leaf = {.sector=&rooms[1]};
    mobj_t actor = {.subsector=&leaf,.z=rooms[1].floorheight};
    player_t *p = &players[0];
    p->mo = &actor;
    gamemode = retail;
    walls[0].tag = 300;
    for (int i = 0; i < 4; i++) {
        actor.type = kinds[i];
        actor.player = i ? NULL : p;
        for (int j = 0; j <= 141; ++j) {
            walls[0].special = j;
            gameaction = ga_nothing;
            P_CrossSpecialLine(0,1,&actor);
            printf("cross %d %d %d %d\n", i, j, walls[0].special, gameaction);
        }
        for (int j = 24; j <= 47; j++) {
            memset(buttonlist,0,sizeof(buttonlist));
            faces[0].toptexture = switchlist[0];
            walls[0].special = j;
            P_ShootSpecialLine(&actor, walls);
            printf("shot %d %d %d %d %d\n", i,j,walls[0].special,faces[0].toptexture,
                   buttonlist[0].btimer);
        }
    }
    actor.player = p;
    actor.type = MT_PLAYER;
    actor.info = &mobjinfo[MT_PLAYER];
    actor.state = &states[S_PLAY];
    const int hazards[] = {4,5,7,9,11,16};
    for (int i = 0; i < 6; ++i) {
        for (int pass = 0; pass < 3; ++pass) {
            M_ClearRandom();
            memset(p,0,sizeof(*p));
            p->mo = &actor;
            actor.flags = MF_SHOOTABLE;
            actor.z = rooms[1].floorheight + (pass==2);
            actor.health = p->health = 150;
            p->powers[pw_ironfeet] = pass==1;
            if (i==4) p->cheats = CF_GODMODE;
            rooms[1].special = hazards[i];
            for (leveltime = 0; leveltime < 70 && rooms[1].special; ++leveltime)
                P_PlayerInSpecialSector(p);
            printf("hazard %d %d %d %d %d %d %d\n", i, pass, p->health, p->secretcount,
                   rooms[1].special, p->cheats, prndindex);
        }
    }
    if (port) {
        int previous = showMessages;
        actor.z = rooms[1].floorheight;
        desktop = 1;
        for (int i = 0; i < 3; ++i) {
            showMessages = i != 0;
            rooms[1].special = 9;
            p->message = i == 2 ? "Alert" : NULL;
            int count = p->secretcount;
            P_PlayerInSpecialSector(p);
            if (rooms[1].special || p->secretcount != count+1) abort();
            if (!i && p->message) abort();
            if (i && (!p->message || strcmp(p->message, i == 2 ? "Alert" : "A secret is revealed!"))) abort();
        }
        desktop = 0;
        p->message = NULL;
        showMessages = previous;
    }
    rooms[1].special = 9;
    totalsecret = 0;
    deathmatch = 1;
    timelimit = 3;
    walls[0].special = walls[1].special = 48;
    P_SpawnSpecials();
    printf("time %d %d %d %d %d\n", levelTimer, levelTimeCount, totalsecret, numlinespecials,
           linespeciallist[1] == &walls[1]);
    levelTimeCount = 22;
    gameaction = ga_nothing;
    for (int i = 0; i < 3; ++i) P_StartButton(&walls[i],i,77+i,1+3*i);
    for (leveltime = 0; leveltime < 80; ++leveltime) {
        P_UpdateSpecials();
        printf("animate %d %d %d %d %d %d %d %d %u %u\n", leveltime,levelTimeCount,
               gameaction,faces[0].textureoffset,faces[2].textureoffset,faces[0].toptexture,
               faces[2].midtexture,faces[4].bottomtexture,
               pixel_hash(texturetranslation,numtextures*4),pixel_hash(flattranslation,numflats*4));
    }
    playeringame[0] = deathmatch = timelimit = 0;
    p->mo = NULL;
    sides = NULL; lines = NULL; sectors = NULL;
    numsides = numlines = numsectors = 0;
    P_SpawnSpecials();
}

extern void P_Ticker(void);
extern boolean P_CheckMeleeRange(mobj_t *), P_CheckMissileRange(mobj_t *);
extern boolean P_LookForPlayers(mobj_t *, boolean), P_Move(mobj_t *);
extern void P_NewChaseDir(mobj_t *), A_FaceTarget(mobj_t *);
extern void A_Tracer(mobj_t *), A_SkullAttack(mobj_t *);
extern void A_BossDeath(mobj_t *), A_FatAttack1(mobj_t *), A_FatAttack2(mobj_t *);
extern void A_FatAttack3(mobj_t *), A_VileTarget(mobj_t *), A_VileAttack(mobj_t *);
extern void A_PainAttack(mobj_t *), A_BrainAwake(mobj_t *), A_BrainSpit(mobj_t *);

static void enemies(void)
{
    gamemode = retail;
    gamemission = doom;
    gameversion = exe_ultimate;
    netgame = deathmatch = demoplayback = demorecording = 0;
    consoleplayer = displayplayer = 0;
    memset(players, 0, sizeof(players));
    memset(playeringame, 0, sizeof(playeringame));
    playeringame[0] = true;
    players[0].playerstate = PST_REBORN;
    gameepisode = gamemap = 1;
    gameskill = sk_medium;
    precache = fastparm = paused = menuactive = 0;
    M_ClearRandom();
    P_SetupLevel(1, 1, 1, gameskill);
    mobj_t *hero = players[0].mo;
    players[0].cheats |= CF_GODMODE;
    P_NoiseAlert(hero, hero);
    for (int i = 0; i < numsectors; i++)
        printf("noise %d %d %d\n", i, sectors[i].soundtarget == hero, sectors[i].soundtraversed);
    for (int tic = 0; tic < 120; tic++) {
        gametic = tic;
        P_Ticker();
        unsigned hash = 0;
        int active = 0;
        for (thinker_t *t = thinkercap.next; t != &thinkercap; t = t->next) {
            if (t->function.acp1 != (actionf_p1)P_MobjThinker) continue;
            mobj_t *m = (mobj_t *)t;
            if (m->target) ++active;
            int fields[] = {m->x,m->y,m->z,m->angle,m->health,m->flags,m->movedir,
                            m->movecount,m->threshold,m->reactiontime,m->tics,m->lastlook};
            hash = hash*31 + pixel_hash(fields,sizeof(fields));
        }
        printf("hunt %d %d %d %u\n", tic, active, prndindex, hash);
    }
    mobj_t *hunter = P_SpawnMobj(hero->x+48*FRACUNIT,hero->y,hero->z,MT_TROOP);
    for (int i=0; i<64; i++) {
        hunter->target = NULL;
        hunter->lastlook = i % 4;
        hunter->angle = (unsigned)i << 26;
        int saw = P_LookForPlayers(hunter, (i/4)%2);
        hunter->target = hero;
        hunter->reactiontime = i%3;
        if (i%5 == 0) hunter->flags |= MF_JUSTHIT;
        if (i & 1) hero->flags |= MF_SHADOW;
        else hero->flags &= ~MF_SHADOW;
        A_FaceTarget(hunter);
        int close = P_CheckMeleeRange(hunter);
        int fire = P_CheckMissileRange(hunter);
        P_NewChaseDir(hunter);
        printf("track %d %d %d %d %d %d %d %u %d %d %d\n",i,saw,hunter->lastlook,
               close,fire,hunter->movedir,hunter->movecount,hunter->angle,hunter->x,hunter->y,prndindex);
    }
    hero->flags &= ~MF_SHADOW;
    mobj_t *rocket = P_SpawnMobj(hunter->x,hunter->y,hero->z+32*FRACUNIT,MT_TRACER);
    rocket->tracer = hero;
    for (gametic=0; gametic<80; gametic++) {
        rocket->angle = (unsigned)gametic*0x391e2345u;
        A_Tracer(rocket);
        actor_state("homing",rocket);
    }
    hunter->info = &mobjinfo[MT_SKULL];
    A_SkullAttack(hunter);
    actor_state("charge",hunter);
    A_FatAttack1(hunter); A_FatAttack2(hunter); A_FatAttack3(hunter);
    A_PainAttack(hunter);
    A_VileTarget(hunter);
    actor_state("flame",hunter->tracer);
    A_VileAttack(hunter);
    actor_state("lifted",hero);
    P_SpawnMobj(hero->x,hero->y+256*FRACUNIT,hero->z,MT_BOSSTARGET);
    A_BrainAwake(hunter);
    A_BrainSpit(hunter);
    for (thinker_t *t = thinkercap.next; t != &thinkercap; t = t->next) {
        if (t->function.acp1 != (actionf_p1)P_MobjThinker) continue;
        mobj_t *m = (mobj_t *)t;
        if (m->flags & MF_MISSILE || m->type == MT_SKULL) actor_state("salvo",m);
    }
    for (gameepisode=1; gameepisode<=4; gameepisode++)
        for (gamemap=6; gamemap<=8; gamemap++)
            for (int type=MT_TROOP; type<=MT_CYBORG; type++) {
                mobj_t boss = {.type=type,.info=&mobjinfo[type]};
                gameaction = ga_nothing;
                A_BossDeath(&boss);
                printf("boss %d %d %d %d\n",gameepisode,gamemap,type,gameaction);
            }
}

typedef struct { int x1,y1,x2,y2; } stroke_t;
extern boolean AM_clipMline(stroke_t *, stroke_t *);
extern void AM_drawFline(stroke_t *, int);
extern void AM_updateLightLev(void);
extern void AM_getIslope(stroke_t *, int *);

static void map_key(int type, int key, int ch, int ticks)
{
    event_t e = {type, key, ch, 0, 0};
    int used = AM_Responder(&e);
    for (int i = 0; i < ticks; ++i) AM_Ticker();
    AM_Drawer();
    printf("map-key %d %d %d %d %d %d %d %s %08x\n",type,key,ch,used,
           automapactive,viewactive,(int)cheat_amap.chars_read,
           players[0].message ? players[0].message : "-", pixel_hash(screen,sizeof(screen)));
}

static void automap(void)
{
    gamemap = gameepisode = 1;
    netgame = deathmatch = singledemo = 0;
    viewactive = true;
    automapactive = false;
    players[0].message = NULL;
    players[0].powers[pw_allmap] = 0;
    mobj_t *hero = players[0].mo;
    for (int i=0; i<numlines; i++) {
        if (i%3) lines[i].flags |= ML_MAPPED;
        if (i%23 == 0) lines[i].flags |= ML_DONTDRAW;
    }
    I_VideoBuffer = screen;
    V_RestoreBuffer();
    memset(screen,31,sizeof(screen));
    map_key(ev_keyup,key_map_toggle,0,0);
    map_key(ev_keydown,key_map_toggle,0,1);
    map_key(ev_keydown,key_map_east,0,3);
    players[0].powers[pw_allmap] = 1;
    map_key(ev_mouse,0,0,2);
    map_key(ev_keydown,key_map_grid,0,3);
    map_key(ev_keydown,key_map_follow,0,1);
    int keys[] = {key_map_east,key_map_north,key_map_west,key_map_south};
    for (int i=0; i<13; i++) {
        map_key(ev_keydown,keys[i%4],0,i+1);
        map_key(ev_keydown,key_map_mark,0,1);
        map_key(ev_keyup,keys[i%4],0,1);
    }
    for (int i=0; i<2; i++) {
        int key = i ? key_map_zoomin : key_map_zoomout;
        map_key(ev_keydown,key,0,12);
        map_key(ev_mouse,0,0,400);
        map_key(ev_keyup,key,0,1);
        map_key(ev_keydown,key_map_maxzoom,0,1);
        map_key(ev_keydown,key_map_maxzoom,0,1);
    }
    map_key(ev_keydown,key_map_follow,0,1);
    map_key(ev_keydown,key_map_clearmark,0,0);
    map_key(ev_keydown,key_map_maxzoom,0,0);
    for (int mode=0; mode<3; mode++) {
        for (const char *c="iddt"; *c; c++) map_key(ev_keydown,*c,*c,1);
        for (int j=0; j<17; j++) {
            hero->angle += 0x0f0f0f0fu;
            hero->x += FRACUNIT/2;
            AM_updateLightLev();
            map_key(ev_mouse,0,0,7);
        }
    }
    netgame = true;
    players[1].mo = hero;
    playeringame[1] = true;
    players[1].powers[pw_invisibility] = 1;
    for (int i=0; i<4; i++) {
        deathmatch = i&1;
        singledemo = i>>1;
        map_key(ev_mouse,0,0,1);
    }
    playeringame[1] = netgame = deathmatch = singledemo = 0;
    players[1].mo = NULL;
    memset(screen,0,sizeof(screen));
    for (int i=0; i<512; i++) {
        stroke_t line = {hero->x + (i%19-9)*401*FRACUNIT, hero->y + (i%13-6)*521*FRACUNIT,
                         hero->x + (i%23-11)*299*FRACUNIT, hero->y + (i%17-8)*433*FRACUNIT};
        if (!(i%9)) line.x1=line.x2;
        if (!(i%7)) line.y1=line.y2;
        int slope[2];
        AM_getIslope(&line,slope);
        stroke_t out={0};
        int visible = AM_clipMline(&line,&out);
        if (visible) AM_drawFline(&out,i);
        printf("clip %d %d %d %d %d %d %d %d\n", i,slope[0],slope[1],visible,
               out.x1,out.y1,out.x2,out.y2);
    }
    frame("raster");
    map_key(ev_keydown,key_map_toggle,0,0);
    map_key(ev_keydown,key_map_toggle,0,1);
    AM_Stop();
}

extern void ST_Stop(void), ST_unloadData(void), ST_loadData(void);
extern int ST_calcPainOffset(void);

static void status_code(const char *s)
{
    player_t *p=&players[0];
    p->message=NULL;
    gameaction=ga_nothing;
    int used=0;
    for (const char *ch=s; *ch; ch++) {
        event_t e={ev_keydown, *ch, *ch, 0, 0};
        used+=ST_Responder(&e);
    }
    printf("status-code %s %d %d %d %d %d %d %d %d %u %u %u %u %s\n",
           s,used,gameaction,p->health,p->mo->health,p->armorpoints,p->armortype,p->cheats,
           p->mo->flags,pixel_hash(p->weaponowned,sizeof(p->weaponowned)),
           pixel_hash(p->cards,sizeof(p->cards)),pixel_hash(p->ammo,sizeof(p->ammo)),
           pixel_hash(p->powers,sizeof(p->powers)),p->message ? p->message : "-");
}

static void status_display(void)
{
    player_t *p=&players[0];
    mobj_t threat={0};
    memset(screen,19,sizeof(screen));
    I_VideoBuffer=screen;
    V_RestoreBuffer();
    gameversion=exe_ultimate;
    gamemode=retail;
    gamemission=doom;
    netgame=deathmatch=automapactive=0;
    gameskill=sk_medium;
    M_ClearRandom();
    p->readyweapon=wp_pistol;
    p->cheats=0;
    p->health=p->mo->health=71;
    memset(p->powers,0,sizeof(p->powers));
    memset(p->cards,0,sizeof(p->cards));
    ST_Start();
    const char *codes[] = {
        "iddqd","iddqd","idfa","idkfa","idmus11","idmus99","idspispopd","idspispopd",
        "idbehold","idbeholdv","idbeholds","idbeholdi","idbeholdr","idbeholda","idbeholdl",
        "idbeholdv","idbeholds","idbeholdi","idchoppers","idmypos","idclev00","idclev49","idclev51"
    };
    for (size_t i = 0; i < sizeof(codes)/sizeof(*codes);i++) status_code(codes[i]);
    gamemission=doom2; gamemode=commercial;
    status_code("idclip"); status_code("idclip"); status_code("idclev40"); status_code("idclev41");
    netgame=true;
    status_code("iddqd"); status_code("idclev11");
    netgame=false; gameskill=sk_nightmare;
    status_code("idkfa"); status_code("idclev11");
    gameskill=sk_medium; gamemission=doom; gamemode=retail; gameaction=ga_nothing;
    memset(p->powers,0,sizeof(p->powers));
    for (int i=0; i<720; ++i) {
        if (i==360) {
            netgame=deathmatch=1;
            ST_Stop(); ST_unloadData(); ST_loadData(); ST_Start();
        }
        gameversion=i>=600 ? exe_chex : exe_ultimate;
        p->health=i%151;
        p->armorpoints=(i*23)%201;
        p->readyweapon=i%NUMWEAPONS;
        p->damagecount=i%127<54 ? i%90 : 0;
        p->bonuscount=i%137<43 ? i%52 : 0;
        p->powers[pw_strength]=i%101<12 ? i : 0;
        p->powers[pw_ironfeet]=i%193;
        p->cheats=i%171>155 ? CF_GODMODE : 0;
        p->attackdown=(i%210)>12;
        p->attacker=(i%6)==0 ? p->mo : &threat;
        threat.x=p->mo->x+(i%31-15)*FRACUNIT;
        threat.y=p->mo->y+(i%19-9)*FRACUNIT;
        p->mo->angle+=0x31572fffu;
        if (i%73==0) p->weaponowned[i%NUMWEAPONS]^=1;
        if (i%11==0) p->cards[i%6]^=1;
        for (int j=0; j<4; j++) {
            p->frags[j]=(i*(j+3))%19-7;
            p->ammo[j]=(i*7+j)%120;
        }
        automapactive=(i%13)==0;
        ST_Ticker();
        ST_Drawer(i%7==0,i%37==0);
        unsigned colors[512];
        byte ramp[256];
        for (int j=0;j<256;j++) ramp[j]=j;
        memset(colors,0,sizeof(colors));
        cmap_to_fb((byte *)colors,ramp,256);
        printf("status %d %d %d %u %u %u\n", i,ST_calcPainOffset(),rndindex,
               pixel_hash(screen,sizeof(screen)),pixel_hash(st_backing_screen,320*32),
               pixel_hash(colors,sizeof(colors)));
    }
    p->attacker=NULL;
    ST_Stop(); ST_Stop();
    netgame=deathmatch=automapactive=0;
    gameversion=exe_ultimate;
}

static void intermissions(void)
{
    M_ClearRandom();
    for (int pass=0; pass<9; pass++) {
        wbstartstruct_t wb={0};
        netgame=pass>=4;
        deathmatch=pass>=7;
        gameaction=ga_nothing;
        wb.epsd=pass%4;
        wb.pnum=netgame ? 2 : 0;
        wb.last=pass==2 ? 8 : pass%7;
        wb.next=wb.epsd==1 ? 8 : pass%7+1;
        wb.didsecret=wb.last==8;
        wb.maxkills=10;
        wb.maxitems=17;
        wb.maxsecret=pass==0 ? 0 : 3;
        wb.partime=75*TICRATE;
        for (int i=0;i<4;i++) {
            playeringame[i]=i==0 || (netgame && i!=1);
            players[i].cmd.buttons=0;
            players[i].usedown=players[i].attackdown=0;
            wbplayerstruct_t *p=&wb.plyr[i];
            p->in=playeringame[i];
            p->skills=i+5; p->sitems=9-i;
            p->ssecret=pass==0 ? 0 : 3-i;
            p->stime=(pass==3 ? 3601 : 127)*TICRATE+19;
            if (pass>4) {
                p->frags[0]=i+5;
                p->frags[2]=-i;
                p->frags[3]=pass==8 ? 109 : 4;
            }
        }
        WI_Start(&wb);
        int skip=(pass==1 || pass==3 || pass==6) ? 3 : 365;
        for (int t=0; t<550; t++) {
            players[wb.pnum].cmd.buttons=t>=skip && t<skip+5 ? BT_ATTACK :
                t==skip+10 || (pass%2==0 && t==skip+45) ? BT_USE : 0;
            WI_Ticker();
            if (t%3==0 || gameaction==ga_worlddone) {
                WI_Drawer();
                printf("intermission %d %d %d %d %d %d %d %u\n",pass,t,gameaction,rndindex,
                       wb.maxsecret,players[wb.pnum].attackdown,players[wb.pnum].usedown,
                       pixel_hash(screen,sizeof(screen)));
            }
            if (gameaction==ga_worlddone) break;
        }
        if (gameaction!=ga_worlddone) abort();
        WI_End();
    }
    netgame=deathmatch=0;
    playeringame[2]=playeringame[3]=0;
    gameaction=ga_nothing;
}

extern boolean inhelpscreens, sendsave;
extern int quickSaveSlot;

static void menu_event(int kind, int code, int a, int b)
{
    event_t e={kind,code,a,b,0};
    ticks+=510;
    int used=M_Responder(&e);
    M_Ticker();
    memset(screen,35,sizeof(screen));
    M_Drawer();
    const char *msg=players[consoleplayer].message;
    printf("menu %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %d %u %u\n",
           kind,code,a,b,used,menuactive,inhelpscreens,gameaction,sendsave,quickSaveSlot,
           screenblocks,detailLevel,mouseSensitivity,showMessages,sfxVolume,musicVolume,
           usegamma,message_dontfuckwithme,msg ? pixel_hash(msg,strlen(msg)) : 0,
           pixel_hash(screen,sizeof(screen)));
}

static void menu_key(int key)
{
    menu_event(ev_keydown,key,key>=32 && key<127 ? key : 0,0);
}

static void menus(void)
{
    savegamedir="";
    char desc[SAVESTRINGSIZE]="SLOT FOUR";
    FILE *slot=fopen(P_SaveGameFile(3),"wb");
    if (!slot) abort();
    fwrite(desc,1,sizeof(desc),slot);
    fclose(slot);
    gameaction=ga_nothing;
    players[0].message=NULL;
    chat_on=automapactive=devparm=demoplayback=netgame=sendsave=testcontrols=0;
    usergame=1;
    gamestate=GS_LEVEL;
    gamemode=retail;
    gameversion=exe_ultimate;
    gamemission=doom;
    joybmenu=3;
    mouseSensitivity=5;
    sfxVolume=musicVolume=8;
    usegamma=detailLevel=0;
    screenblocks=10;
    showMessages=1;
    M_Init();
    int keys[]={
        KEY_ESCAPE,'o',KEY_ENTER,KEY_DOWNARROW,KEY_ENTER,KEY_DOWNARROW,KEY_ENTER,
        KEY_DOWNARROW,KEY_LEFTARROW,KEY_RIGHTARROW,KEY_DOWNARROW,KEY_RIGHTARROW,
        KEY_LEFTARROW,KEY_DOWNARROW,KEY_ENTER,KEY_RIGHTARROW,KEY_DOWNARROW,
        KEY_LEFTARROW,KEY_UPARROW,KEY_ENTER,KEY_BACKSPACE,KEY_BACKSPACE,
        'n',KEY_ENTER,'t','t',KEY_ENTER,'n',KEY_ENTER,'x','n',
        KEY_F1,KEY_ENTER,KEY_ESCAPE,KEY_F4,KEY_RIGHTARROW,KEY_ESCAPE,
        KEY_F5,KEY_F8,KEY_F9,' ',KEY_F10,'n','-','=',KEY_F7,'n',
        KEY_F6,'2',KEY_ENTER,'a','b','c',KEY_BACKSPACE,'d',' ','e',KEY_ENTER,
        KEY_F6,'n',KEY_F6,'y',KEY_F9,'n',KEY_F9,'y',
        KEY_F2,'4',KEY_ENTER,'a',KEY_ESCAPE,KEY_ESCAPE,
        KEY_F3,'1',KEY_ENTER,'4',KEY_ENTER
    };
    for (size_t i = 0; i < sizeof(keys)/sizeof(*keys);i++) menu_key(keys[i]);
    for (int i=0;i<6;i++) menu_key(key_menu_gamma);
    gameaction=ga_nothing;
    menu_event(ev_quit,0,0,0); menu_key('n');
    menu_event(ev_joystick,8,0,0);
    menu_event(ev_joystick,0,0,1);
    menu_event(ev_joystick,0,0,-1);
    menu_event(ev_mouse,0,0,-45);
    menu_event(ev_mouse,0,0,64);
    menu_event(ev_mouse,1,0,0);
    menu_event(ev_mouse,2,0,0);
    menu_key(KEY_ESCAPE);
    netgame=1;
    menu_key(KEY_F3); menu_key(' ');
    menu_key(KEY_F9); menu_key(' ');
    menu_key(KEY_F7); menu_key(' ');
    netgame=0; usergame=0;
    menu_key(KEY_F2); menu_key(' '); menu_key(KEY_F6);
    usergame=1; devparm=1;
    menu_key(KEY_F1);
    devparm=0; gameaction=ga_nothing;
    menu_key(KEY_ESCAPE); menu_key('n'); menu_key(KEY_ENTER);
    menu_key(KEY_ENTER); menu_key('n'); menu_key(KEY_ENTER); menu_key('y');
    gameaction=ga_nothing;
    menu_key(KEY_F7); menu_key('y');
    gameaction=ga_nothing;
    gamemode=commercial; gamemission=doom2;
    M_Init();
    menu_key(KEY_ESCAPE); menu_key('q'); menu_key(KEY_ENTER); menu_key('n');
    menu_key(KEY_ESCAPE); menu_key('n'); menu_key(KEY_ENTER); menu_key(KEY_BACKSPACE);
    menu_key(KEY_ESCAPE);
    remove(P_SaveGameFile(3));
}

extern void G_WriteDemoTiccmd(ticcmd_t *cmd), G_ReadDemoTiccmd(ticcmd_t *cmd);
extern void G_DoPlayDemo(void);
extern void G_DoCompleted(void), G_DoWorldDone(void), G_DoSaveGame(void);
extern int G_CmdChecksum(ticcmd_t *cmd);
extern byte *demobuffer, *demo_p, *demoend;
extern boolean lowres_turn, longtics, sendpause;

static void demo_codec(void)
{
    int argc=myargc;
    char **argv=myargv, *args[]={"doom","-maxdemo","1","-longtics",NULL};
    myargv=args;
    for (int pass=0;pass<2;pass++) {
        myargc=3+pass;
        vanilla_demo_limit=0;
        G_RecordDemo("roundtrip");
        G_BeginRecording();
        for (int i=0;i<640;i++) {
            ticcmd_t cmd = {.forwardmove = i%101 - 50, .sidemove = 50 - i%101,
                            .angleturn = (short)(i*7919), .buttons = i};
            G_WriteDemoTiccmd(&cmd);
            if (i%13==0) printf("encoded %d %d %d %d %d %d\n",pass,i,cmd.forwardmove,
                                cmd.sidemove,cmd.angleturn,cmd.buttons);
        }
        printf("recorded %d %d %d %ld %ld %u\n",pass,longtics,lowres_turn,
               (long)(demo_p-demobuffer),(long)(demoend-demobuffer),
               pixel_hash(demobuffer,demo_p-demobuffer));
        demo_p=demobuffer+13;
        for (int i=0;i<640;i++) {
            ticcmd_t cmd={0};
            G_ReadDemoTiccmd(&cmd);
            if (i%17==0) printf("decoded %d %d %d %d %d %d\n",pass,i,cmd.forwardmove,
                                cmd.sidemove,cmd.angleturn,cmd.buttons);
        }
        demorecording=false;
        Z_Free(demobuffer);
    }
    myargc=argc; myargv=argv;
    demobuffer=demo_p=demoend=NULL;
    longtics=lowres_turn=0;
    vanilla_demo_limit=1;
}

static void save_key(int code)
{
    event_t e = {ev_keydown, code, code < 128 ? code : 0, 0, 0};
    if (!M_Responder(&e)) abort();
}

static void save_menu_tests(player_t *p)
{
    desktop = 1;
    M_Init();
    byte *before, *after;
    int size = M_ReadFile(P_SaveGameFile(2), &before);
    if (size < SAVESTRINGSIZE || !M_WriteFile(P_SaveGameFile(1), before, SAVESTRINGSIZE-1)) abort();

    // A death between queuing and committing must preserve the old slot.
    G_SaveGame(2, "TOO LATE");
    sendsave = 0;
    gameaction = ga_savegame;
    p->health = 0;
    G_DoSaveGame();
    if (gameaction != ga_nothing || M_ReadFile(P_SaveGameFile(2), &after) != size ||
        memcmp(before, after, size)) abort();
    Z_Free(before);
    Z_Free(after);
    p->playerstate = PST_DEAD;
    save_key(KEY_F2); save_key(KEY_ENTER); save_key(KEY_F6);
    if (menuactive || sendsave) abort();

    // Both a short title and a complete-looking file rejected by the
    // campaign validator remain unselectable. Cancelling F9 binds nothing.
    save_key(KEY_F9); save_key('2'); save_key(KEY_ENTER);
    if (!menuactive || gameaction != ga_nothing) abort();
    save_key(KEY_ESCAPE);
    reject_save = 1;
    save_key(KEY_F3); save_key('3'); save_key(KEY_ENTER);
    if (!menuactive || gameaction != ga_nothing) abort();
    save_key(KEY_ESCAPE);
    reject_save = 0;
    save_key(KEY_F3); save_key('3'); save_key(KEY_ENTER);
    if (gameaction != ga_loadgame) abort();
    G_DoLoadGame();
    if (quickSaveSlot != -1 || p->health <= 0) abort();

    // F9 after a restart chooses the slot only once the load succeeds.
    p->playerstate = PST_DEAD;
    save_key(KEY_F9); save_key('3'); save_key(KEY_ENTER);
    if (gameaction != ga_loadgame || quickSaveSlot != -1) abort();
    G_DoLoadGame();
    if (quickSaveSlot != 2 || p->playerstate != PST_LIVE) abort();
    p->playerstate = PST_DEAD;
    save_key(KEY_F6);
    if (menuactive || sendsave) abort();
    save_key(KEY_F9); save_key('y');
    if (gameaction != ga_loadgame) abort();
    G_DoLoadGame();

    // Invalid entries remain writable, with no stale title in the editor.
    save_key(KEY_F2); save_key('2'); save_key(KEY_ENTER);
    save_key('x'); save_key(KEY_ENTER);
    if (!sendsave) abort();
    G_DoSaveGame();
    if (M_ReadFile(P_SaveGameFile(1), &after) < SAVESTRINGSIZE || after[0] != 'X' || after[1]) abort();
    Z_Free(after);
    remove(P_SaveGameFile(1));
    desktop = 0;
}

// Exercise extra episodes with only Phase 1 artwork. No WIMAP or WILV
// graphics exist for these slots. Keep these checks outside the C transcript.
static void extra_episodes(void)
{
    gamemode = retail;
    gameversion = exe_ultimate;
    for (int ep = 5; ep <= 7; ++ep) {
        gameepisode = ep;
        gamemap = 1;
        G_ExitLevel();
        G_DoCompleted();
        if (gamestate != GS_INTERMISSION || wminfo.next != 1) abort();
        WI_Drawer();
        players[0].attackdown = players[0].usedown = 0;
        for (int t = 0; t < 30; ++t) {
            players[0].cmd.buttons = t == 1 ? BT_ATTACK : t == 3 ? BT_USE : 0;
            WI_Ticker();
        }
        WI_Drawer();
        WI_End();

        gamemap = 9;
        G_ExitLevel();
        G_DoCompleted();
        if (wminfo.next != (ep == 5 ? 6 : ep == 6 ? 3 : 7)) abort();
        WI_End();

        gamemap = 8;
        G_ExitLevel();
        G_DoCompleted();
        if (gamestate != GS_DEMOSCREEN || gameaction != ga_nothing || usergame) abort();
    }
}

static void gameplay(int port)
{
    static ticcmd_t cmds[MAXPLAYERS];
    netcmds=cmds;
    ticdup=1;
    gametic=1;
    gamemission=doom; gamemode=retail; gameversion=exe_ultimate;
    playeringame[0]=1;
    consoleplayer=displayplayer=0;
    netgame=deathmatch=respawnparm=fastparm=nomonsters=precache=0;
    menuactive=gameaction=testcontrols=0;
    G_InitNew(sk_medium,1,1);
    player_t *p=&players[0];
    for (int i=0;i<NUMWEAPONS;i++) p->weaponowned[i]=true;
    key_prevweapon='['; key_nextweapon=']'; mousebprevweapon=3; mousebnextweapon=4;
    joybprevweapon=4; joybnextweapon=5;
    mousebforward=2; mousebstrafe=1; mousebfire=0; dclick_use=1;
    int keys[]={key_up,key_down,key_left,key_right,key_speed,key_strafe,
                key_strafeleft,key_straferight,key_fire,key_use,'[',']','3',key_pause,key_spy};
    for (int i=0;i<384;i++) {
        int k=keys[(i/5)%15];
        ticdup=i/128+1;
        lowres_turn=(i/31)%2;
        testcontrols=(i/64)%2;
        event_t e={i%5==4 ? ev_keyup : ev_keydown,k,0,0,0};
        event_t mouse={ev_mouse,(i*17)%32,i%83-41,30-i%61,0};
        event_t joy={ev_joystick,i%13 ? i%8 : i%64,(i/6)%3-1,i%3-1,(i/7)%3-1};
        int a=G_Responder(&e), b=G_Responder(&mouse), c=G_Responder(&joy);
        if (i%67==0) G_SaveGame(i%6,"test");
        G_BuildTiccmd(cmds,i);
        printf("input %d %d %d %d %d %d %d %d %d %d %d %d\n",i,a,b,c,cmds[0].forwardmove,
               cmds[0].sidemove,cmds[0].angleturn,cmds[0].buttons,cmds[0].chatchar,
               testcontrols_mousespeed,displayplayer,G_CmdChecksum(cmds));
    }
    demo_codec();
    ticdup=1;
    testcontrols=0;
    for (int i=0;i<3;i++) {
        G_InitNew(i==1 ? sk_nightmare : sk_medium,1,1);
        printf("speed %d %d %d %d %d %d %d\n",i,respawnmonsters,states[S_SARG_RUN1].tics,
               mobjinfo[MT_BRUISERSHOT].speed,mobjinfo[MT_HEADSHOT].speed,
               mobjinfo[MT_TROOPSHOT].speed,p->health);
    }
    memset(cmds,0,sizeof(cmds));
    for (int i=0;i<48;i++,gametic++) {
        cmds[0].forwardmove=i%9;
        cmds[0].angleturn=i*64;
        cmds[0].buttons=(i==8 || i==12) ? BT_SPECIAL|BTS_PAUSE : 0;
        G_Ticker();
        printf("playing %d %d %d %d %d %d %d %d\n",i,paused,leveltime,
               p->mo->x,p->mo->y,p->health,gameaction,gamestate);
    }
    savegamedir="";
    M_MakeDirectory("save");
    vanilla_savegame_limit=0;
    G_SaveGame(2,"LEVEL TEST"); G_DoSaveGame();
    if (port) save_menu_tests(p);
    p->health=1;
    G_LoadGame(P_SaveGameFile(2)); G_DoLoadGame();
    printf("loaded %d %d %d %d %d\n",gamestate,leveltime,p->mo->x,p->mo->y,p->health);
    remove(P_SaveGameFile(2));
    for (int ep=1;ep<=4;ep++) {
        gameepisode=ep;
        for (int i=0;i<3;i++) {
            gamemap=i==2 ? 9 : 2;
            if (i==1) G_SecretExitLevel(); else G_ExitLevel();
            G_DoCompleted();
            printf("route %d %d %d %d %d %d %d\n",ep,i,wminfo.last,wminfo.next,
                   wminfo.didsecret,wminfo.partime,wminfo.plyr[0].stime);
            WI_End();
        }
    }
    gameepisode=1; wminfo.next=1;
    G_WorldDone(); G_DoWorldDone();
    printf("next-level %d %d %d %d %d\n",gameepisode,gamemap,gameaction,gamestate,viewactive);
}

extern boolean advancedemo, storedemo;
extern int demosequence, pagetic;
extern char *pagename;
extern boolean D_GrabMouseCallback(void);
extern void D_IdentifyVersion(void);
extern void D_SetGameDescription(void);
extern void D_BindVariables(void);
extern void PrintGameVersion(void);

static void startup(void)
{
    char **argv=myargv;
    int argc=myargc;
    char *args[]={"doom","-pack","doom2",NULL};
    myargv=args; myargc=1;
    gamemission=none;
    D_IdentifyVersion();
    D_SetGameDescription();
    printf("iwad %d %d %s\n",gamemission,gamemode,gamedescription);
    myargc=3;
    char *packs[]={"doom2","TNT","Plutonia"};
    for(int i=0;i<3;i++) {
        args[2]=packs[i]; gamemission=doom2;
        D_IdentifyVersion(); D_SetGameDescription();
        printf("mission %s %d %d %s\n",args[2],gamemission,gamemode,gamedescription);
    }
    myargc=argc; myargv=argv;
    D_BindVariables();
    printf("chat-keys %d %d %d %d\n",key_multi_msgplayer[0],key_multi_msgplayer[1],
           key_multi_msgplayer[2],key_multi_msgplayer[3]);
    for(int i=0;i<128;i++) {
        drone=i&1; menuactive=(i>>1)&1; paused=(i>>2)&1;
        demoplayback=(i>>3)&1; advancedemo=(i>>4)&1; gamestate=i>>5;
        printf("mouse-grab %d %d\n",i,D_GrabMouseCallback());
    }
    drone=menuactive=paused=demoplayback=advancedemo=false;
    event_t e={ev_keydown,KEY_PAUSE,0,0,0};
    while (D_PopEvent()) {}
    gamestate=GS_LEVEL; gameaction=ga_nothing; sendpause=false;
    D_PostEvent(&e); storedemo=true; D_ProcessEvents();
    printf("store-demo %d\n",sendpause);
    storedemo=false; D_ProcessEvents();
    printf("store-demo %d\n",sendpause);
    S_music[mus_dm2ttl].lumpnum=W_GetNumForName("D_E1M1");
    for (int i=1;i<=9;i++) {
        gameversion=i;
        PrintGameVersion();
        gamemode=i==6 ? retail : i%2 ? commercial : registered;
        gamemission=gamemode==commercial ? doom2 : doom;
        bfgedition=i==8;
        D_StartTitle();
        for(int j=0;j<9;j++) {
            D_DoAdvanceDemo();
            printf("title %d %d %d %d %d %d %d %s\n",i,j,demosequence,gamestate,
                   gameaction,pagetic,players[consoleplayer].playerstate,pagename);
            pagetic=1;
            D_PageTicker();
            int before=advancedemo;
            D_PageTicker();
            printf("page %d %d %d\n",before,advancedemo,pagetic);
        }
    }
}

// Only the ports support multiple flat ranges. Exercise the real WAD loader,
// precache, animation and span source without changing the control transcript.
static byte sampled_flat(int pic)
{
    R_ClearPlanes();
    R_CheckPlane(R_FindPlane(0, pic, 0), 0, 0);
    R_DrawPlanes();
    return ds_source[0];
}

static int flat_test(char *wad)
{
    Z_Init();
    if (!W_AddFile(wad)) return 31;
    R_InitTextures();
    R_InitFlats();
    int old_count = numflats;
    int floor = R_FlatNumForName("FLOOR4_8");
    int cycle = R_FlatNumForName("NUKAGE1");
    if (!W_AddFile("flats.wad") || !W_AddFile("more.wad")) return 32;
    W_GenerateHashTable();
    R_InitFlats();
    int added = R_FlatNumForName("EXTRA123");
    if (numflats != old_count+2 || added != old_count ||
        R_FlatNumForName("FLOOR4_8") != floor || R_FlatNumForName("NUKAGE2") != cycle+1)
        return 33;

    sector_t room = {.floorpic=cycle+1, .ceilingpic=added};
    sectors = &room;
    numsectors = 1;
    skytexture = R_TextureNumForName("SKY1");
    skyflatnum = R_FlatNumForName("F_SKY1");
    P_InitThinkers();
    R_PrecacheLevel();
    if (flatmemory != 8192 || !lumpinfo[W_GetNumForName("NUKAGE2")].cache ||
        lumpinfo[W_GetNumForName("EXTRA123")].cache) return 34;

    save_stream = tmpfile();
    if (!save_stream) return 26;
    P_ArchiveWorld();
    room.floorpic = room.ceilingpic = 0;
    rewind(save_stream);
    P_UnArchiveWorld();
    fclose(save_stream);
    if (savegame_error || room.floorpic != cycle+1 || room.ceilingpic != added) return 26;

    viewwidth = 320;
    centerxfrac = 160*FRACUNIT;
    if (sampled_flat(added) != 42 || sampled_flat(cycle+1) != 77) return 35;
    I_VideoBuffer = screen;
    finaletext = "";
    finaleflat = "EXTRA123";
    F_Drawer();
    if (screen[0] != 42 || screen[sizeof(screen)-1] != 42) return 35;
    P_InitPicAnims();
    for (leveltime = 0; leveltime < 24; leveltime += 8) {
        P_UpdateSpecials();
        int frame = cycle+(cycle+leveltime/8)%3;
        if (flattranslation[cycle] != frame) return 36;
        if (frame == cycle+1 && sampled_flat(cycle) != 77) return 37;
    }
    return 0;
}

static void first_hook(void) { puts("first"); }
static void second_hook(void) { puts("second"); }
static void third_hook(void) { puts("third"); }

static int system_test(void)
{
    I_AtExit(first_hook, true);
    I_AtExit(second_hook, false);
    I_AtExit(third_hook, true);
    if (M_ParmExists("--port") && M_ParmExists("-plane-limit")) {
        viewwidth = 1280;
        for (int i = 0; i < 512; ++i)
            if (R_FindPlane(i, 1, 0) != &visplanes[i]) return 38;
        if (lastvisplane != visplanes+512 || R_FindPlane(128, 1, 0) != &visplanes[128]) return 39;
        puts("512 planes");
        R_FindPlane(512, 1, 0);
        return 40;
    }
    if (M_ParmExists("--port") && M_ParmExists("-flat-error")) {
        Z_Init();
        if (!W_AddFile("flats.wad")) return 41;
        R_InitFlats();
        skyflatnum = 99;
        centerxfrac = 160*FRACUNIT;
        if (M_ParmExists("-missing")) R_FlatNumForName("OUTSIDE");
        if (M_ParmExists("-short")) sampled_flat(R_FlatNumForName("SHORT"));
        if (M_ParmExists("-index")) sampled_flat(-1);
        if (M_ParmExists("-precache")) {
            sector_t room = {.ceilingpic=-1};
            sectors = &room;
            numsectors = 1;
            R_PrecacheLevel();
        }
        if (M_ParmExists("-animate")) {
            flattranslation[0] = numflats;
            sampled_flat(0);
        }
        return 42;
    }
    if (M_ParmExists("--port") && M_ParmExists("-bad-demo")) {
        Z_Init();
        byte data[13]={109,2,1,1,0,0,0,0,4,1,0,0,0};
        int n=M_ParmExists("-short") ? 8 : 13;
        M_WriteFile("bad.lmp",data,n);
        W_AddFile("bad.lmp");
        gameversion=exe_ultimate;
        G_DeferedPlayDemo("bad");
        G_DoPlayDemo();
    }
    if (M_ParmExists("--port") && M_ParmExists("-maxdemo")) {
        Z_Init();
        G_RecordDemo("bad");
    }
    if (M_ParmExists("--port") && M_ParmExists("-short-command")) {
        byte data[3]={0};
        ticcmd_t cmd={0};
        demo_p=demobuffer=data; demoend=data+3;
        G_ReadDemoTiccmd(&cmd);
    }
    if (M_ParmExists("-fatal")) I_Error("exit test %d", 42);
    if (M_ParmExists("-unknown")) M_GetIntVariable("no_such_setting");
    if (M_ParmExists("-invalid-volume")) S_SetSfxVolume(128);
    if (M_ParmExists("-unknown-thing")) {
        mapthing_t bad = {-123, 456, 0, 32000, 7};
        gameskill = sk_medium;
        P_SpawnMapThing(&bad);
    }
    if (M_ParmExists("-invalid-thinker") || M_ParmExists("-invalid-effect")) {
        save_stream = tmpfile();
        if (!save_stream) exit(26);
        fputc(195, save_stream);
        rewind(save_stream);
        P_InitThinkers();
        if (M_ParmExists("-invalid-thinker")) P_UnArchiveThinkers();
        else P_UnArchiveSpecials();
    }
    if (M_ParmExists("-bad-direction")) {
        mobj_t bad = {.movedir = 9};
        P_Move(&bad);
    }
    if (M_ParmExists("-no-target")) {
        mobj_t bad = {0};
        P_NewChaseDir(&bad);
    }
    if (M_ParmExists("-scroll-limit")) {
        line_t scrolling[65] = {0};
        for (int i = 0; i < 65; i++) scrolling[i].special = 48;
        lines = scrolling;
        numlines = 65;
        numsectors = 0;
        P_SpawnSpecials();
    }
    if (M_ParmExists("-floor-limit")) {
        line_t edges[23] = {0};
        line_t *refs[23];
        sector_t adjacent[23] = {0};
        sector_t origin = {.lines=refs, .linecount=23};
        for (int i = 0; i < 23; ++i) {
            refs[i] = &edges[i];
            edges[i].frontsector = &origin;
            edges[i].backsector = &adjacent[i];
            edges[i].flags = ML_TWOSIDED;
            adjacent[i].floorheight = (i+1)*FRACUNIT;
        }
        P_FindNextHighestFloor(&origin,0);
    }
    if (M_ParmExists("-missing-file")) {
        byte *data;
        M_ReadFile("absent.bin", &data);
    }
    if (M_ParmExists("-iwad")) {
        GameMission_t mission;
        D_FindIWAD(IWAD_MASK_DOOM, &mission);
    }
    int bytes;
    if (!I_ZoneBase(&bytes) || bytes != 2*1024*1024) return 16;
    for (int size = 1; size <= 4; size *= 2) {
        for (int i = 0; i + size <= 10; ++i) {
            unsigned value = 0;
            if (!I_GetMemoryValue(i, &value, size)) return 16;
            printf("mem %d %d %u\n", size, i, value);
        }
    }
    unsigned dummy;
    if (I_GetMemoryValue(1, &dummy, 3)) return 16;
    if (M_ParmExists("--port") && I_GetMemoryValue(9, &dummy, 2)) return 16;
    I_Quit();
    return 0;
}

int main(int argc, char **argv)
{
    int port = argc == 3 && strcmp(argv[2], "--port") == 0;
    if (port) --argc;
    DoomInitTables();
    myargc = argc;
    myargv = argv;
    if (argc > 1 && !strcmp(argv[1], "--system")) return system_test();
    if (argc == 3 && !strcmp(argv[1], "--flats")) return flat_test(argv[2]);
    Z_Init();
    fixed();
    definitions();
    I_PrintStartupBanner("Freedoom");
    I_PrintBanner("This line is deliberately wider than a seventy-column startup banner in DOOM.");
    printf("console %d\n", I_ConsoleStdout());
    I_Tactile(1, 2, 3);
    lookup_tables();
    messages();
    sound_tables();
    keyboard();
    allocator();
    input();
    modes();
    render();
    ticker();
    wad_io(argv[1]);
    memory_io();
    transitions();
    paths();
    teleports();
    lighting();
    visibility();
    arguments();
    digests();
    directory();
    movers();
    floors();
    devices();
    headless_audio();
    status_bar(argv[1]);
    R_InitFlats();
    hud_text();
    player_commands();
    doors();
    catalog(argv[1]);
    switches();
    bsp();
    planes();
    camera();
    wall_ranges(port);
    materials();
    sprite_render();
    canvas(port);
    scaling();
    files_and_strings(port);
    statistics();
    framebuffer();
    sessions();
    game_loop();
    mixer();
    discover_games();
    controls();
    configuration();
    hud();
    finale(port);
    weapons();
    pickups();
    consoleplayer = 0;
    ST_Init();
    actors();
    levels();
    saves();
    specials(port);
    enemies();
    automap();
    status_display();
    intermissions();
    menus();
    gameplay(port);
    if (port) extra_episodes();
    startup();
    for (int i = 0; i < NUMWEAPONS; i++) {
        weaponinfo_t *w = &weaponinfo[i];
        printf("weapon %d %d %d %d %d %d %d\n", i, w->ammo, w->upstate, w->downstate,
               w->readystate, w->atkstate, w->flashstate);
    }
    return 0;
}
