// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::mixer;

const int CLOSE = 200 << 16;
const int LIMIT = 1200 << 16;
const int CENTER = 128;

struct Actor
{
    void*[3] thinker;
    int x, y, z;
    void* next, prev;
    uint angle;
}
struct Layer { void* state; int[3] values; }
struct Player
{
    Actor* body;
    int[55] stats;
    char* message;
    int[2] counts;
    void* attacker;
    int[3] colors;
    Layer[2] layers;
    int secret;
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
struct Song { char* name; int lump; void* data, handle; }
struct Channel { Effect* sound; Actor* origin; int handle; }
alias Hook = fn void();

int sfx_volume @export("sfxVolume") = 8;
int music_volume @export("musicVolume") = 8;
int snd_channels @export("snd_channels") = 8;
Channel* channels;
int master;
bool paused;
Song* track;

extern Effect[109] effects @cname("S_sfx");
extern Song[68] songs @cname("S_music");
extern Player[4] players;
extern int consoleplayer;
extern int gamemode;
extern int gameepisode;
extern int gamemap;
extern int snd_musicdevice;
extern int[10240] finesine;
extern fn Channel* zone(int n, int tag, void* owner) @cname("Z_Malloc");
extern fn void on_exit(Hook run, int on_error) @cname("I_AtExit");
extern fn void report_int(char* format, int value) @cname("DoomErrorInt");
extern fn void preload(Effect* sounds, int count) @cname("I_PrecacheSounds");
extern fn int play(Effect* s, int index, int volume, int pan) @cname("I_StartSound");
extern fn void stop(int handle) @cname("I_StopSound");
extern fn int active(int handle) @cname("I_SoundIsPlaying");
extern fn void pump() @cname("I_UpdateSound");
extern fn void adjust(int handle, int volume, int pan) @cname("I_UpdateSoundParams");
extern fn int effect_lump(Effect* s) @cname("I_GetSfxLumpNum");
extern fn void close_effects() @cname("I_ShutdownSound");
extern fn void close_music() @cname("I_ShutdownMusic");
extern fn void music_level(int n) @cname("I_SetMusicVolume");
extern fn void pause_song() @cname("I_PauseSong");
extern fn void resume_song() @cname("I_ResumeSong");
extern fn void stop_song() @cname("I_StopSong");
extern fn void* register_song(void* data, int n) @cname("I_RegisterSong");
extern fn void discard(void* handle) @cname("I_UnRegisterSong");
extern fn void play_song(void* handle, int looping) @cname("I_PlaySong");
extern fn int music_active() @cname("I_MusicIsPlaying");
extern fn int find(char* name) @cname("W_GetNumForName");
extern fn void* cache(int lump, int tag) @cname("W_CacheLumpNum");
extern fn int length(int lump) @cname("W_LumpLength");
extern fn void release(int lump) @cname("W_ReleaseLumpNum");
extern fn uint bearing(int x, int y, int x2, int y2) @cname("R_PointToAngle2");
extern fn int mul(int a, int b) @cname("FixedMul");
extern fn int abs(int n);

fn void set_effects(int n) @export("S_SetSfxVolume")
{
    if (n < 0 || n > 127) report_int("Attempt to set sfx volume at %d", n);
    master = n;
}

fn void set_music(int n) @export("S_SetMusicVolume")
{
    if (n < 0 || n > 127) report_int("Attempt to set music volume at %d", n);
    music_level(n);
}

fn void shutdown() @export("S_Shutdown")
{
    close_effects();
    close_music();
}

fn void init(int fx, int music) @export("S_Init")
{
    preload(&effects[0], effects.len);
    set_effects(fx);
    set_music(music);
    channels = zone(snd_channels * (int)Channel::size, 1, null);
    for (int i = 0; i < snd_channels; ++i) channels[i].sound = null;
    paused = false;
    for (int i = 1; i < effects.len; ++i)
    {
        effects[i].lump = -1;
        effects[i].usefulness = -1;
    }
    on_exit(&shutdown, 1);
}

fn void Channel.clear(&self)
{
    if (!self.sound) return;
    if (active(self.handle)) stop(self.handle);
    --self.sound.usefulness;
    self.sound = null;
}

fn void stop_sound(Actor* origin) @export("S_StopSound")
{
    for (int i = 0; i < snd_channels; ++i)
    {
        Channel* c = &channels[i];
        if (c.sound && c.origin == origin)
        {
            c.clear();
            return;
        }
    }
}

fn int choose(Actor* origin, int priority)
{
    for (int i = 0; i < snd_channels; ++i)
    {
        Channel* c = &channels[i];
        if (!c.sound || (origin && c.origin == origin)) return i;
    }
    for (int i = 0; i < snd_channels; ++i)
    {
        if (channels[i].sound.priority >= priority) return i;
    }
    return -1;
}

// Map eight keeps a minimum volume beyond the usual clipping distance.
fn int spatial(Actor* ear, Actor* src, int* vol, int* pan) @export("DoomSpatial")
{
    int dx = abs(ear.x-src.x);
    int dy = abs(ear.y-src.y);
    int distance = dx + dy - ((dx < dy ? dx : dy) >> 1);
    if (gamemap != 8 && distance > LIMIT) return 0;
    uint angle = bearing(ear.x, ear.y, src.x, src.y);
    angle = angle > ear.angle ? angle-ear.angle : angle+(0xffffffffu-ear.angle);
    *pan = CENTER - (mul(96 << 16, finesine[angle >> 19]) >> 16);
    if (distance < CLOSE)
    {
        *vol = master;
    }
    else
    {
        if (distance > LIMIT) distance = LIMIT;
        int minimum = gamemap == 8 ? 15 : 0;
        *vol = minimum + (master-minimum)*((LIMIT-distance) >> 16)/1000;
    }
    return *vol > 0 ? 1 : 0;
}

fn int Effect.level(&self)
{
    if (!self.link) return master;
    int v = master+self.volume;
    if (v < 1) return -1;
    return v < master ? v : master;
}

fn void start_sound(Actor* origin, int id) @export("S_StartSound")
{
    if (id < 1 || id >= effects.len) report_int("Bad sfx #: %d", id);
    Effect* sound = &effects[id];
    int vol = sound.level();
    int pan = CENTER;
    if (vol < 0) return;
    if (origin && origin != players[consoleplayer].body)
    {
        Actor* ear = players[consoleplayer].body;
        if (!spatial(ear, origin, &vol, &pan)) return;
        if (origin.x == ear.x && origin.y == ear.y) pan = CENTER;
    }
    stop_sound(origin);
    int index = choose(origin, sound.priority);
    if (index < 0) return;
    Channel* c = &channels[index];
    c.clear();
    c.sound = sound;
    c.origin = origin;
    sound.usefulness = sound.usefulness < 0 ? 1 : sound.usefulness + 1;
    if (sound.lump < 0) sound.lump = effect_lump(sound);
    c.handle = play(sound, index, vol, pan);
}

fn void update(Actor* ear) @export("S_UpdateSounds")
{
    pump();
    for (int i = 0; i < snd_channels; ++i)
    {
        Channel* c = &channels[i];
        if (!c.sound) continue;
        int vol = c.sound.level();
        int pan = CENTER;
        if (!active(c.handle) || vol < 0)
        {
            c.clear();
        }
        else if (c.origin && c.origin != ear)
        {
            if (spatial(ear, c.origin, &vol, &pan)) { adjust(c.handle, vol, pan); }
            else { c.clear(); }
        }
    }
}

fn void pause() @export("S_PauseSound")
{
    if (track && !paused)
    {
        pause_song();
        paused = true;
    }
}

fn void resume() @export("S_ResumeSound")
{
    if (track && paused)
    {
        resume_song();
        paused = false;
    }
}

fn int playing() @export("S_MusicPlaying") => music_active();

fn void stop_music() @export("S_StopMusic")
{
    if (!track) return;
    if (paused) resume_song();
    stop_song();
    discard(track.handle);
    release(track.lump);
    track.data = null;
    track = null;
}

fn void change(int id, int looping) @export("S_ChangeMusic")
{
    if (id == 29 && (snd_musicdevice == 2 || snd_musicdevice == 3)) id = 32;
    if (id <= 0 || id >= songs.len) report_int("Bad music number %d", id);
    Song* next = &songs[id];
    if (track == next) return;
    stop_music();
    if (!next.lump)
    {
        char[9] key = { 'd', '_', 0, 0, 0, 0, 0, 0, 0 };
        for (int i = 0; i < 6 && next.name[i]; ++i) key[i+2] = next.name[i];
        next.lump = find(&key[0]);
    }
    next.data = cache(next.lump, 1);
    next.handle = register_song(next.data, length(next.lump));
    play_song(next.handle, looping);
    track = next;
}

fn void start_music(int id) @export("S_StartMusic") => change(id, 0);

fn void start() @export("S_Start")
{
    for (int i = 0; i < snd_channels; ++i) channels[i].clear();
    paused = false;
    int[9] fourth = { 22, 20, 21, 5, 16, 13, 15, 14, 9 };
    int id = gamemode == 2 ? 32 + gamemap :
             gameepisode < 4 ? (gameepisode-1)*9 + gamemap : fourth[gamemap-1];
    change(id, 1);
}
