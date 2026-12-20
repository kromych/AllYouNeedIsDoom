/* SPDX-License-Identifier: GPL-2.0-or-later
 * Exercise one desktop sequencer in isolation. The game never links this
 * test driver. Only the WAD and command line callbacks are substituted. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

void I_InitMusic(void);
void I_ShutdownMusic(void);
void I_SetMusicVolume(int);
void *I_RegisterSong(void *, int);
void I_UnRegisterSong(void *);
void I_PlaySong(void *, int);
void I_StopSong(void);
void I_PauseSong(void);
void I_ResumeSong(void);
int I_MusicIsPlaying(void);
void DoomMusicFrame(int *, int *);

/* The checked array hooks and startup routine share Hare's runtime object. */
void D_InitQuitMessages(void) {}
void D_InitSounds(void) {}
void D_InitActors(void) {}

#define CHECK(test) do { if (!(test)) { \
    fprintf(stderr, "Music check failed at line %d: %s\n", __LINE__, #test); \
    exit(1); \
} } while (0)

static unsigned char data[1048576], bank[16384];
static int bank_size, pinned;
static const char *option;
int M_CheckParm(const char *arg) { return option && !strcmp(arg, option); }
int W_CheckNumForName(const char *name) { return !strcmp(name, "GENMIDI") ? 7 : -1; }
int W_LumpLength(int id) { CHECK(id == 7); return bank_size; }
void *W_CacheLumpNum(int id, int tag)
{
    CHECK(id == 7 && tag == 1 && !pinned);
    pinned = 1;
    return bank;
}
void W_ReleaseLumpNum(int id) { CHECK(id == 7 && pinned); pinned = 0; }

static int chunk(FILE *f, unsigned char *dst, size_t limit)
{
    unsigned n;
    CHECK(fread(&n, sizeof(n), 1, f) == 1);
    CHECK(n && n <= limit && fread(dst, 1, n, f) == n);
    return (int)n;
}

static void silence(void)
{
    int l = -1, r = -1;
    DoomMusicFrame(&l, &r);
    CHECK(l == 0 && r == 0);
}

/* A format 0 song. Ten ticks at 120 bpm, twenty ticks at 240 bpm.
 * Its duration at 22050 Hz is exactly 2205 frames. */
static unsigned char song[] = {
    'M','T','h','d',0,0,0,6,0,0,0,1,0,100,
    'M','T','r','k',0,0,0,29,
    0,0xc0,0, 0,0xb0,10,0, 0,0x90,60,110, 0,64,88,
    10,255,81,3,3,208,144, 10,0xb0,64,127, 10,255,47,0
};

static void controls(void)
{
    int l, r, peak = 0;
    static int first[2205][2];
    CHECK(!I_RegisterSong(NULL, sizeof(song)));
    CHECK(!I_RegisterSong(song, -1));
    CHECK(!I_RegisterSong(song, 16777217));
    for (int i = 0; i < (int)sizeof(song); ++i)
        CHECK(!I_RegisterSong(song, i));
    unsigned char malformed[sizeof(song)];
    for (int i = 0; i < 10; ++i) {
        memcpy(malformed, song, sizeof(song));
        if (i == 0) malformed[0] = 0;
        if (i == 1) malformed[13] = 0;
        if (i == 2) malformed[11] = 65;
        if (i == 3) memset(malformed + 22, 0x80, 4);
        if (i == 4) malformed[23] = 60;
        if (i == 5) malformed[18] = 255;
        if (i == 6) malformed[9] = 2;
        if (i == 7) malformed[12] = 128;
        if (i == 8) malformed[39] = 2;
        if (i == 9) malformed[31] = 255;
        CHECK(!I_RegisterSong(malformed, sizeof(song)));
    }
    void *h = I_RegisterSong(song, sizeof(song));
    CHECK(h != NULL && !I_MusicIsPlaying());
    I_SetMusicVolume(100);
    I_PlaySong(h, 0);
    for (int i = 0; i < 2205; ++i) {
        CHECK(I_MusicIsPlaying());
        DoomMusicFrame(&l, &r);
        CHECK(r == 0);
        if (l > peak) peak = l;
        first[i][0] = l;
        first[i][1] = r;
    }
    CHECK(peak > 50 && !I_MusicIsPlaying());
    silence();
    I_PlaySong(h, 1);
    for (int i = 0; i < 4410; ++i) {
        if (i == 113) {
            I_PauseSong();
            for (int j = 0; j < 64; ++j) silence();
            I_ResumeSong();
        }
        DoomMusicFrame(&l, &r);
        CHECK(l == first[i % 2205][0] && r == first[i % 2205][1]);
    }
    CHECK(I_MusicIsPlaying());
    I_SetMusicVolume(0);
    for (int i = 0; i < 256; ++i) silence();
    I_SetMusicVolume(100);
    DoomMusicFrame(&l, &r);
    CHECK(l == first[256][0] && r == 0);
    I_StopSong();
    CHECK(!I_MusicIsPlaying());
    silence();
    I_UnRegisterSong(h);
}

static int fixture(const char *name)
{
    FILE *f = fopen(name, "rb");
    CHECK(f);
    size_t n = fread(data, 1, sizeof(data), f);
    CHECK(n > 0 && feof(f) && !ferror(f));
    fclose(f);
    return (int)n;
}

static void mus_playback(void)
{
    static int expected[22050][2];
    int n = fixture("reference.mid");
    void *h = I_RegisterSong(data, n);
    CHECK(h);
    I_SetMusicVolume(64);
    I_PlaySong(h, 0);
    for (int i = 0; i < 22050; ++i) {
        CHECK(I_MusicIsPlaying());
        DoomMusicFrame(expected[i], expected[i] + 1);
    }
    CHECK(!I_MusicIsPlaying());
    I_UnRegisterSong(h);

    n = fixture("test.mus");
    for (int i = 0; i < n; ++i) CHECK(!I_RegisterSong(data, i));
    /* Damaged header, truncated score, unknown commands and invalid controls. */
    const int changes[][2] = {
        {0,0}, {4,1}, {6,15}, {7,255}, {8,16}, {12,4},
        {23,0x50}, {23,0x70}, {23,0x30}, {24,10}, {25,128}
    };
    for (unsigned i = 0; i < sizeof(changes)/sizeof(changes[0]); ++i) {
        int at = changes[i][0];
        unsigned char old = data[at];
        data[at] = (unsigned char)changes[i][1];
        CHECK(!I_RegisterSong(data, n));
        data[at] = old;
    }
    data[n-1] = 0x80;
    CHECK(!I_RegisterSong(data, n));
    data[n-1] = 0x60;
    data[n-2] = 0x81;
    CHECK(!I_RegisterSong(data, n));
    data[n-2] = 1;

    h = I_RegisterSong(data, n);
    CHECK(h);
    for (int pass = 0; pass < 2; ++pass) {
        I_PlaySong(h, pass);
        for (int i = 0; i < (pass+1)*22050; ++i) {
            int l, r;
            CHECK(I_MusicIsPlaying());
            if (i == 158) {
                I_PauseSong();
                silence();
                I_ResumeSong();
            }
            DoomMusicFrame(&l, &r);
            CHECK(l == expected[i%22050][0] && r == expected[i%22050][1]);
        }
        CHECK(I_MusicIsPlaying() == pass);
    }
    I_UnRegisterSong(h);
    silence();
    puts("MUS matched MIDI for 22050 frames and two loops");
}

int main(void)
{
    FILE *f = fopen("tracks.bin", "rb");
    CHECK(f);
    bank_size = chunk(f, bank, sizeof(bank));
    int full_size = bank_size;
    bank_size = 6307;
    I_InitMusic();
    CHECK(!pinned && !I_RegisterSong(song, sizeof(song)));
    bank_size = full_size;
    option = "-nosound";
    I_InitMusic();
    CHECK(!pinned && !I_RegisterSong(song, sizeof(song)));
    option = "-nomusic";
    I_InitMusic();
    CHECK(!pinned && !I_RegisterSong(song, sizeof(song)));
    option = NULL;
    bank[0] ^= 1;
    I_InitMusic();
    CHECK(!pinned && !I_RegisterSong(song, sizeof(song)));
    bank[0] ^= 1;
    I_InitMusic();
    CHECK(pinned);
    I_InitMusic();
    CHECK(pinned);
    controls();
    mus_playback();
    FILE *out = fopen("scores.pcm", "wb");
    CHECK(out);
    I_SetMusicVolume(64);
    for (int i = 0; i < 41; ++i) {
        int n = chunk(f, data, sizeof(data));
        void *h = I_RegisterSong(data, n);
        if (!h) fprintf(stderr, "Rejected MIDI track %d\n", i);
        CHECK(h);
        I_PlaySong(h, 0);
        int peak = 0;
        /* D_INTRO is index 38 in the sorted directory. Its final tick
         * lands at sample 153391 at 22050 Hz. */
        int frames = i == 38 ? 153391 : 4096;
        for (int j = 0; j < frames; ++j) {
            int pair[2];
            CHECK(I_MusicIsPlaying());
            DoomMusicFrame(pair, pair + 1);
            if (pair[0] > peak) peak = pair[0];
            CHECK(fwrite(pair, sizeof(pair), 1, out) == 1);
        }
        CHECK(I_MusicIsPlaying() == (i != 38));
        if (peak <= 10) fprintf(stderr, "Silent MIDI track %d\n", i);
        CHECK(peak > 10);
        I_UnRegisterSong(h);
        CHECK(!I_MusicIsPlaying());
    }
    CHECK(fgetc(f) == EOF);
    fclose(f);
    CHECK(fclose(out) == 0);
    I_ShutdownMusic();
    CHECK(!pinned);
    I_ShutdownMusic();
    CHECK(!pinned);
    puts("Music controls and 41 MIDI tracks passed");
    return 0;
}
