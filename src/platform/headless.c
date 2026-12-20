/* Headless doomgeneric backend: no window, no sound, no input, simulated clock.
 *
 * Options (DOOM ignores parameters it does not know):
 *   -hl-frames N       exit after N frames (default 3000)
 *   -hl-out FILE       per-frame lines: index, hash, game state (default hashes.txt)
 *   -hl-ppm A,B,...    also write frame_<index>.ppm for these frame indices
 *   -hl-nohash         write no hashes (for timing the game alone)
 *
 * The clock counts 1/35 ms units and advances one tic per drawn frame and by the
 * requested amount per sleep, so the sequence of reported times depends only on the
 * sequence of calls the game makes. */

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "doomgeneric.h"
#include "doomstat.h"

extern int gametic;
extern int demosequence;

#define FRAME_PIXELS (DOOMGENERIC_RESX * DOOMGENERIC_RESY)
#define MAX_PPM 64

static uint64_t clock_units = 1000u * 35u;
long hl_frame_index;
static long frame_limit = 3000;
static const char *hash_path = "hashes.txt";
static long ppm_frames[MAX_PPM];
static int ppm_count;
static FILE *hash_file;
static int no_hash;

int DoomDesktop(void) { return 0; }
int DoomCheckFile(FILE *f) { (void)f; return 1; }

static uint64_t hash_frame(const uint32_t *px)
{
    uint64_t h = 0xcbf29ce484222325ull;
    for (long i = 0; i < FRAME_PIXELS; i++) {
        h ^= px[i];
        h *= 0x100000001b3ull;
    }
    return h;
}

static void write_ppm(long index, const uint32_t *px)
{
    char name[64];
    snprintf(name, sizeof name, "frame_%05ld.ppm", index);
    FILE *f = fopen(name, "wb");
    if (!f) {
        perror(name);
        exit(2);
    }
    fprintf(f, "P6\n%d %d\n255\n", DOOMGENERIC_RESX, DOOMGENERIC_RESY);
    for (long i = 0; i < FRAME_PIXELS; i++) {
        unsigned char rgb[3] = {(unsigned char)(px[i] >> 16), (unsigned char)(px[i] >> 8),
                                (unsigned char)px[i]};
        fwrite(rgb, 1, 3, f);
    }
    fclose(f);
}

void DG_Init(void)
{
    memset(DG_ScreenBuffer, 0, FRAME_PIXELS * sizeof(uint32_t));
    hash_file = fopen(hash_path, "wb");
    if (!hash_file) {
        perror(hash_path);
        exit(2);
    }
}

void DG_DrawFrame(void)
{
    const uint32_t *px = (const uint32_t *)DG_ScreenBuffer;
    if (!no_hash)
        fprintf(hash_file, "%ld %016llx gs=%d demo=%d seq=%d e%dm%d tic=%d\n", hl_frame_index,
                (unsigned long long)hash_frame(px), (int)gamestate, (int)demoplayback,
                demosequence, gameepisode, gamemap, gametic);
    for (int i = 0; i < ppm_count; i++)
        if (ppm_frames[i] == hl_frame_index)
            write_ppm(hl_frame_index, px);
    clock_units += 1000;
    if (++hl_frame_index >= frame_limit) {
        fclose(hash_file);
        fflush(stdout);
        exit(0);
    }
}

void DG_SleepMs(uint32_t ms)
{
    clock_units += (uint64_t)ms * 35u;
}

uint32_t DG_GetTicksMs(void)
{
    return (uint32_t)((clock_units + 34u) / 35u);
}

int DG_GetKey(int *pressed, unsigned char *key)
{
    (void)pressed;
    (void)key;
    return 0;
}

void DG_SetWindowTitle(const char *title)
{
    (void)title;
}

extern void DoomInitTables(void);

int main(int argc, char **argv)
{
    for (int i = 1; i < argc; i++)
        if (!strcmp(argv[i], "-hl-nohash"))
            no_hash = 1;
    for (int i = 1; i + 1 < argc; i++) {
        if (!strcmp(argv[i], "-hl-frames")) {
            frame_limit = strtol(argv[i + 1], NULL, 10);
        } else if (!strcmp(argv[i], "-hl-out")) {
            hash_path = argv[i + 1];
        } else if (!strcmp(argv[i], "-hl-ppm")) {
            char *p = argv[i + 1];
            while (*p && ppm_count < MAX_PPM) {
                ppm_frames[ppm_count++] = strtol(p, &p, 10);
                if (*p == ',')
                    p++;
            }
        }
    }
    DoomInitTables();
    doomgeneric_Create(argc, argv);
    for (;;)
        doomgeneric_Tick();
}
