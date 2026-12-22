// SPDX-License-Identifier: GPL-2.0-or-later
module doom::music;

extern fn int option(char* arg) @cname("M_CheckParm");
extern fn int lookup(char* name) @cname("W_CheckNumForName");
extern fn int length(int id) @cname("W_LumpLength");
extern fn char* cache(int id, int tag) @cname("W_CacheLumpNum");
extern fn void release(int id) @cname("W_ReleaseLumpNum");

const int RATE = 22050;
const int MAX_EVENTS = 32768;
const int POLYPHONY = 48;

struct Reader { char* data; int pos, limit; }
struct Event { int time, status, a, b; }
struct Track { int first, limit; }

Event[MAX_EVENTS] events;
int[MAX_EVENTS] order;
int count, duration, cursor, frame;
int bias_left, bias_right;
bool active, paused, looping;
int volume = 64;
int bank_id = -1;
char* bank;

// MIDI uses big-endian sizes and variable-length deltas. Reject values that
// would overflow a signed offset before advancing the track cursor.
fn int take(Reader* r, int n)
{
    if (n > r.limit-r.pos) return -1;
    int x = 0;
    for (int i = 0; i < n; ++i)
    {
        if (x >= 8388608) return -1;
        x = x*256 + r.data[r.pos++];
    }
    return x;
}

fn int variable(Reader* r)
{
    int x = 0;
    for (int i = 0; i < 4; ++i)
    {
        int b = take(r, 1);
        if (b < 0) return -1;
        x = x*128 + (b & 127);
        if (b < 128) return x;
    }
    return -1;
}

fn bool parse_track(Reader* r)
{
    int tick = 0;
    int running = 0;
    while (r.pos < r.limit)
    {
        int delta = variable(r);
        if (delta < 0 || delta > 16000000-tick || count == MAX_EVENTS) return false;
        tick += delta;
        int st = take(r, 1);
        if (st < 0) return false;
        int a = 0;
        int b = 0;
        if (st >= 240)
        {
            if (st != 255 && st != 240 && st != 247) return false;
            int tag = st == 255 ? take(r, 1) : 0;
            int n = variable(r);
            if (tag < 0 || n < 0 || n > r.limit-r.pos) return false;
            if (tag == 81)
            {
                if (n != 3) return false;
                a = take(r, 3);
                if (a <= 0) return false;
            }
            else { r.pos += n; }
            running = st = 0;
            if (tag == 47)
            {
                if (n) return false;
                r.pos = r.limit;
            }
        }
        else
        {
            if (st < 128)
            {
                if (!running) return false;
                a = st;
                st = running;
            }
            else
            {
                running = st;
                a = take(r, 1);
            }
            if (st < 192 || st >= 224) b = take(r, 1);
            if (a < 0 || a > 127 || b < 0 || b > 127) return false;
        }
        events[count++] = { tick, st, a, b };
    }
    return true;
}

// MUS header fields are little-endian. The instrument list may be padded.
fn int mus_word(char* data, int pos) => (int)data[pos] + 256*(int)data[pos+1];

fn bool decode_mus(char* data, int size)
{
    const int[15] CONTROLS = { 0,32,1,7,10,11,91,93,64,67,120,123,126,127,121 };
    if (size < 16) return false;
    int span = mus_word(data, 4);
    int start = mus_word(data, 6);
    if (start < 16 + 2*mus_word(data, 12) || start > size || span > size-start) return false;
    if (mus_word(data, 8) > 15 || mus_word(data, 10) > 15) return false;
    Reader r = { data, start, start+span };
    int[16] velocities;
    for (int i = 0; i < 16; ++i) velocities[i] = 127;
    long ticks = 0;
    count = duration = 0;
    while (r.pos < r.limit)
    {
        int desc = take(&r, 1);
        int kind = (desc >> 4) & 7;
        if (kind == 6) return count && duration;
        if (count == MAX_EVENTS) return false;
        int src = desc & 15;
        int ch = src == 15 ? 9 : src >= 9 ? src+1 : src;
        int a = take(&r, 1);
        int b = 0;
        int status = 0;
        if (a < 0) return false;
        switch (kind)
        {
            case 0:
                if (a > 127) return false;
                status = 0x80;
            case 1:
                if (a & 128)
                {
                    int v = take(&r, 1);
                    if (v < 0 || v > 127) return false;
                    velocities[ch] = v;
                    a &= 127;
                }
                b = velocities[ch];
                status = 0x90;
            case 2:
                b = a >> 1;
                a = (a & 1)*64;
                status = 0xe0;
            case 3:
                if (a < 10 || a > 14) return false;
                a = CONTROLS[a];
                status = 0xb0;
            case 4:
                int value = take(&r, 1);
                if (a > 9 || value < 0) return false;
                if (!a)
                {
                    if (value > 127) return false;
                    a = value;
                    status = 0xc0;
                }
                else
                {
                    a = CONTROLS[a];
                    b = value > 127 ? 127 : value;
                    status = 0xb0;
                }
            default: return false;
        }
        events[count] = { duration, status+ch, a, b };
        order[count] = count;
        ++count;
        // Only the last event in a group carries a delay. Convert absolute
        // ticks to samples to keep the half-sample remainder across groups.
        if (desc & 128)
        {
            int delta = variable(&r);
            if (delta < 0) return false;
            ticks += delta;
            long stamp = ticks*RATE/140;
            if (stamp > 2000000000) return false;
            duration = (int)stamp;
        }
    }
    return false;
}

fn bool decode(char* data, int size)
{
    Reader r = { data, 0, size };
    int magic = take(&r, 4);
    if (magic == 0x4d55531a) return decode_mus(data, size);
    if (magic != 0x4d546864) return false;
    int header = take(&r, 4);
    if (header < 6 || header > size-8) return false;
    int format = take(&r, 2);
    int tracks = take(&r, 2);
    int division = take(&r, 2);
    if (format > 1 || tracks < 1 || tracks > 64 || division < 1 || division > 32767) return false;
    r.pos = 8 + header;
    Track[64] parts;
    count = 0;
    for (int i = 0; i < tracks; ++i)
    {
        if (take(&r, 4) != 0x4d54726b) return false;
        int span = take(&r, 4);
        if (span < 0 || span > size-r.pos) return false;
        r.limit = r.pos + span;
        parts[i].first = count;
        if (!parse_track(&r)) return false;
        parts[i].limit = count;
        r.limit = size;
    }
    // Merge tracks in file order, accumulating fractional samples across tempos.
    long elapsed = 0;
    long tempo = 500000;
    int last = 0;
    for (int i = 0; i < count; ++i)
    {
        int first = -1;
        int tick = 16000001;
        for (int j = 0; j < tracks; ++j)
        {
            int k = parts[j].first;
            if (k < parts[j].limit && events[k].time < tick)
            {
                first = j;
                tick = events[k].time;
            }
        }
        if (first < 0) return false;
        int k = parts[first].first++;
        order[i] = k;
        elapsed += (long)(tick-last)*tempo;
        last = tick;
        long stamp = elapsed*RATE / ((long)division*1000000);
        if (stamp > 2000000000) return false;
        duration = (int)stamp;
        events[k].time = duration;
        if (!events[k].status && events[k].a) tempo = events[k].a;
    }
    return count && duration;
}

struct Operator
{
    int phase, step, multiple, flags, wave, gain;
    int env, attack, decay, sustain, tail;
}
struct Voice
{
    int state, channel, key, velocity, pitch, age;
    Operator modulator, carrier;
    int feedback, prior;
    bool additive;
}
struct Channel
{
    int program, level, pan, expression, bend, range, rpn;
    bool pedal;
    int vibrato;
}

Channel[16] channels;
Voice[POLYPHONY] voices;
int[1024] sine;
const int[16] MULT = { 1,2,4,6,8,10,12,14,16,18,20,20,24,24,30,30 };
const int[8] GAINS = { 4096,3756,3444,3158,2896,2656,2435,2233 };
const int[12] OCTAVE = { 199063,210900,223441,236728,250804,265718,
                         281518,298258,315993,334783,354691,375782 };

fn int frequency(int k) => (OCTAVE[k%12]*2) >> (10-k/12);

fn void tune(Voice* v)
{
    Channel* c = &channels[v.channel];
    int p = v.pitch + c.bend*c.range/64;
    if (p < 0) p = 0;
    if (p > 16256) p = 16256;
    int a = frequency(p/128);
    int step = a + (frequency(p/128+1)-a)*(p%128)/128;
    v.modulator.step = step*v.modulator.multiple/2;
    v.carrier.step = step*v.carrier.multiple/2;
}

fn void configure(Operator* op, int p)
{
    int ad = bank[p+1];
    int sr = bank[p+2];
    int level = bank[p+5] & 63;
    op.flags = bank[p];
    op.multiple = MULT[op.flags & 15];
    op.wave = bank[p+3] & 3;
    op.gain = GAINS[level%8] >> (level/8);
    op.env = op.phase = 0;
    op.attack = 1 << (ad/16);
    op.decay = ad%16 == 0 ? 0 : 1 << (ad%16);
    op.sustain = sr/16 == 15 ? 0 : (GAINS[(sr/16%2)*4]*8) >> (sr/32);
    op.tail = sr%16 < 4 ? 16 : 1 << (sr%16);
}

// Advance one envelope and its 20-bit phase. One full cycle is 1024 table entries.
fn int oscillator(Operator* op, int shift, bool off, int lfo, int depth)
{
    if (!off && op.attack)
    {
        op.env += op.attack;
        if (op.env >= 32768)
        {
            op.env = 32768;
            op.attack = 0;
        }
    }
    else
    {
        int speed = op.decay;
        if (off || (op.env <= op.sustain && !(op.flags & 32))) { speed = op.tail; }
        else if (op.env <= op.sustain) { speed = 0; }
        op.env -= (op.env*speed + 262143)/262144;
    }
    int step = op.step;
    if ((op.flags & 64) || depth) step += step/2048*lfo;
    op.phase = (op.phase+step) & 1048575;
    int x = (op.phase/1024 + shift) & 1023;
    int y = sine[x];
    if (op.wave == 1 && y < 0) y = 0;
    if (op.wave >= 2 && y < 0) y = -y;
    if (op.wave == 3 && (x & 256)) y = 0;
    if (op.flags & 128) y = y*(240+lfo)/256;
    return y*(op.env*op.gain/32768)/4096;
}

fn Voice* allocate_voice()
{
    Voice* v = &voices[0];
    for (int i = 0; i < POLYPHONY; ++i)
    {
        Voice* slot = &voices[i];
        if (!slot.state) return slot;
        if (slot.state > v.state || (slot.state == v.state && slot.age < v.age)) v = slot;
    }
    return v;
}

fn void note(int ch, int key, int velocity)
{
    int patch = channels[ch].program;
    if (ch == 9)
    {
        if (key < 35 || key > 81) return;
        patch = 128 + key-35;
    }
    int base = 8 + 36*patch;
    int flags = bank[base];
    int layers = (flags & 4) ? 2 : 1;
    for (int layer = 0; layer < layers; ++layer)
    {
        Voice* v = allocate_voice();
        int p = base + 4 + layer*16;
        int shift = (short)((int)bank[p+14] + 256*(int)bank[p+15]);
        int pitch = (flags & 1) ? (int)bank[base+3] : key+shift;
        v.state = 1;
        v.age = frame;
        v.channel = ch;
        v.key = key;
        v.velocity = velocity;
        v.pitch = (pitch+12)*128;
        if (layer) v.pitch += ((int)bank[base+2]-128)/2;
        v.prior = 0;
        v.additive = (bank[p+6] & 1) != 0;
        v.feedback = 1 << (((int)bank[p+6]/2) & 7);
        configure(&v.modulator, p);
        configure(&v.carrier, p+7);
        tune(v);
    }
}

fn void reset_channel(Channel* c)
{
    *c = { 0, 100, 64, 127, 0, 2, 16383, false, 0 };
}

fn void dispatch(Event* e)
{
    int cmd = e.status/16;
    int ch = e.status%16;
    int a = e.a;
    int b = e.b;
    Channel* c = &channels[ch];
    if (cmd == 9 && b)
    {
        note(ch, a, b);
        return;
    }
    if (cmd == 12) c.program = a;
    if (cmd == 14) c.bend = a + b*128 - 8192;
    if (cmd == 11)
    {
        switch (a)
        {
            case 1: c.vibrato = b;
            case 7: c.level = b;
            case 10: c.pan = b;
            case 11: c.expression = b;
            case 64: c.pedal = b >= 64;
            case 100: c.rpn = c.rpn/128*128 + b;
            case 101: c.rpn = b*128 + c.rpn%128;
            case 6: if (!c.rpn) c.range = b;
            case 121:
                int patch = c.program;
                reset_channel(c);
                c.program = patch;
            default: break;
        }
    }
    for (int i = 0; i < POLYPHONY; ++i)
    {
        Voice* v = &voices[i];
        if (!v.state || v.channel != ch) continue;
        if (((cmd == 8 || cmd == 9) && a == v.key) || (cmd == 11 && a == 123))
        {
            v.state = c.pedal ? 2 : 3;
        }
        if (v.state == 2 && !c.pedal) v.state = 3;
        if (cmd == 11 && a == 120) v.state = 0;
        if (cmd == 14 || (cmd == 11 && (a == 6 || a == 121))) tune(v);
    }
}

fn void rewind_song()
{
    cursor = frame = 0;
    bias_left = bias_right = 0;
    for (int i = 0; i < 16; ++i) reset_channel(&channels[i]);
    for (int i = 0; i < POLYPHONY; ++i) voices[i].state = 0;
}

fn void render(int* left, int* right) @export("DoomMusicFrame")
{
    *left = *right = 0;
    if (!active || paused) return;
    while (cursor < count && events[order[cursor]].time <= frame)
    {
        dispatch(&events[order[cursor++]]);
    }
    int lfo = (frame/128)%64;
    if (lfo > 32) lfo = 64-lfo;
    lfo -= 16;
    for (int i = 0; i < POLYPHONY; ++i)
    {
        Voice* v = &voices[i];
        if (!v.state) continue;
        Channel* c = &channels[v.channel];
        int m = oscillator(&v.modulator, v.prior*v.feedback/1024, v.state == 3, lfo, c.vibrato);
        v.prior = m;
        int y = oscillator(&v.carrier, v.additive ? 0 : m/4, v.state == 3, lfo, c.vibrato);
        if (v.additive) y += m;
        if (!v.carrier.env && (!v.additive || !v.modulator.env)) v.state = 0;
        y = (y*v.velocity*c.level/16384)*c.expression/128;
        *left += y*(127-c.pan)/64;
        *right += y*c.pan/64;
    }
    // Rectified waves carry DC. Remove it before the final volume control.
    *left -= bias_left/256;
    *right -= bias_right/256;
    bias_left += *left;
    bias_right += *right;
    *left = *left*volume/128;
    *right = *right*volume/128;
    if (++frame >= duration)
    {
        if (looping) { rewind_song(); }
        else { active = false; }
    }
}

fn void init_music() @export("I_InitMusic")
{
    if (bank_id >= 0) return;
    if (option("-nosound") || option("-nomusic")) return;
    int id = lookup("GENMIDI");
    if (id < 0 || length(id) < 6308) return;
    bank = cache(id, 1);
    char* magic = "#OPL_II#";
    for (int i = 0; i < 8; ++i)
    {
        if (bank[i] != magic[i])
        {
            release(id);
            return;
        }
    }
    bank_id = id;
    for (int i = 0; i < 1024; ++i)
    {
        int x = i%512;
        int y = x*(512-x)/4;
        int amp = (y - y*(16384-y)/72818)/4;
        sine[i] = i < 512 ? amp : -amp;
    }
}

fn void shutdown_music() @export("I_ShutdownMusic")
{
    active = false;
    if (bank_id >= 0) release(bank_id);
    bank_id = -1;
}

fn void music_volume(int n) @export("I_SetMusicVolume")
{
    if (n >= 0 && n <= 127) volume = n;
}

fn void pause() @export("I_PauseSong") { paused = true; }
fn void resume() @export("I_ResumeSong") { paused = false; }

fn void* song(void* data, int n) @export("I_RegisterSong")
{
    active = false;
    if (bank_id < 0 || !data || n < 14 || n > 16777216 || !decode(data, n)) return null;
    return &events;
}

fn void discard(void* handle) @export("I_UnRegisterSong")
{
    active = false;
    count = 0;
}

fn void play(void* handle, int loop) @export("I_PlaySong")
{
    if (!handle || !count || bank_id < 0) return;
    rewind_song();
    paused = false;
    looping = loop != 0;
    active = true;
}

fn void stop_music() @export("I_StopSong") { active = false; }
fn int music_playing() @export("I_MusicIsPlaying") => (int)active;
