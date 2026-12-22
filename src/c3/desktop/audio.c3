// SPDX-License-Identifier: GPL-2.0-or-later
module doom::playback;

struct Effect
{
    void* tag;
    char[9] name;
    int priority;
    Effect* link;
    int pitch, volume, usefulness, lump;
}
struct Header { ushort kind, rate; uint count; }
struct Voice { char* data; int pos, limit, rate, phase, left, right; }
struct Stream { void* buffer, processor; uint rate, bits, channels; }

extern fn int lookup(char* key) @cname("W_CheckNumForName");
extern fn int length(int lump) @cname("W_LumpLength");
extern fn void read_lump(int lump, void* data) @cname("W_ReadLump");
extern fn void* malloc(usz n);
extern fn void free(void* p);
extern fn int option(char* key) @cname("M_CheckParm");
extern fn int smoke() @cname("DesktopSmoke");
extern fn void music(int* left, int* right) @cname("DoomMusicFrame");
extern fn void open_audio() @cname("InitAudioDevice");
extern fn bool ready() @cname("IsAudioDeviceReady");
extern fn void close_audio() @cname("CloseAudioDevice");
extern fn void buffer_size(int n) @cname("SetAudioStreamBufferSizeDefault");
extern fn void load(Stream* s, uint rate, uint bits, uint channels) @cname("rlLoadStream");
extern fn int valid(Stream* s) @cname("rlStreamReady");
extern fn int processed(Stream* s) @cname("rlStreamProcessed");
extern fn void play_stream(Stream* s) @cname("rlStartStream");
extern fn void submit(Stream* s, void* data, int count) @cname("rlSubmitStream");
extern fn void unload(Stream* s) @cname("rlReleaseStream");
extern fn bool save(char* path, void* data, int size) @cname("SaveFileData");

const int RATE = 22050;
Stream output;
Voice[32] voices;
short[2048] samples;
bool enabled, saved, effects;

fn void init(int prefix) @export("I_InitSound")
{
    if (option("-nosound")) return;
    effects = !option("-nosfx");
    if (smoke())
    {
        enabled = true;
        return;
    }
    open_audio();
    if (!ready()) return;
    buffer_size(1024);
    load(&output, RATE, 16, 2);
    if (!valid(&output))
    {
        close_audio();
        return;
    }
    play_stream(&output);
    enabled = true;
}

fn int lump(Effect* s) @export("I_GetSfxLumpNum")
{
    if (s.link) s = s.link;
    char[9] key = { 'D', 'S', 0, 0, 0, 0, 0, 0, 0 };
    for (int i = 0; i < 6; ++i) key[i+2] = s.name[i];
    return lookup(&key[0]);
}

fn void stop(int channel) @export("I_StopSound")
{
    if (channel < 0 || channel >= 32) return;
    free(voices[channel].data);
    voices[channel].data = null;
}

fn int playing(int channel) @export("I_SoundIsPlaying")
{
    return (int)(channel >= 0 && channel < 32 && voices[channel].data != null);
}

fn void params(int channel, int volume, int pan) @export("I_UpdateSoundParams")
{
    if (channel < 0 || channel >= 32) return;
    voices[channel].left = volume*(255-pan)/128;
    voices[channel].right = volume*pan/128;
}

fn int start(Effect* s, int channel, int volume, int pan) @export("I_StartSound")
{
    if (!enabled || !effects || channel < 0 || channel >= 32 || s.lump < 0) return -1;
    stop(channel);
    int n = length(s.lump);
    if (n <= 40) return -1;
    Header* h = malloc((usz)n);
    if (!h) return -1;
    read_lump(s.lump, h);
    if (h.kind != 3 || !h.rate || h.count <= 32 || h.count > (uint)(n-8))
    {
        free(h);
        return -1;
    }
    // The DMX header is followed by 16 guard samples at either end.
    voices[channel] = { (char*)h, 24, (int)h.count-8, h.rate, 0, 0, 0 };
    params(channel, volume, pan);
    return channel;
}

fn short clip(int n) => (short)(n < -32768 ? -32768 : n > 32767 ? 32767 : n);

fn bool mix()
{
    bool audible = false;
    for (int i = 0; i < 1024; ++i)
    {
        int left = 0;
        int right = 0;
        for (int j = 0; j < 32; ++j)
        {
            Voice* v = &voices[j];
            if (!v.data) continue;
            int value = (int)v.data[v.pos] - 128;
            left += value*v.left;
            right += value*v.right;
            v.phase += v.rate;
            v.pos += v.phase / RATE;
            v.phase %= RATE;
            if (v.pos >= v.limit) stop(j);
        }
        int ml, mr;
        music(&ml, &mr);
        if (left || right || (!effects && (ml || mr))) audible = true;
        samples[2*i] = clip(left + ml);
        samples[2*i+1] = clip(right + mr);
    }
    return audible;
}

fn void update() @export("I_UpdateSound")
{
    if (!enabled) return;
    if (smoke())
    {
        if (mix() && !saved) saved = save("sound.pcm", &samples, 4096);
        return;
    }
    for (int i = 0; i < 2 && processed(&output); ++i)
    {
        mix();
        submit(&output, &samples, 1024);
    }
}

fn void shutdown() @export("I_ShutdownSound")
{
    if (!enabled) return;
    enabled = false;
    for (int i = 0; i < 32; ++i) stop(i);
    if (!smoke())
    {
        unload(&output);
        close_audio();
    }
}
fn void preload(void* sounds, int count) @export("I_PrecacheSounds") {}
