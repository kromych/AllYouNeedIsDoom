// Copyright (C) 1993-1996 Id Software, Inc., 2005-2014 Simon Howard
// SPDX-License-Identifier: GPL-2.0-or-later
module doom::materials;

const int STATIC = 1;
const int CACHE = 8;
struct Patch { short x, y; int lump; }
struct Texture
{
    char[8] name;
    short width, height;
    int index;
    Texture* next;
    short count;
    Patch first;
}
struct Frame { int rotate; short[8] lumps; char[8] flips; }
struct Sprite { int count; Frame* frames; }
struct Node { Node* prev; Node* next; void* action; }
struct Actor { Node links; int[3] pos; usz[2] chain; uint angle; int sprite; }
struct Origin { void*[3] thinker; int x, y, z; }
struct Sector
{
    int[2] heights;
    short floor, ceiling;
    short[3] data;
    int heard;
    void* target;
    int[4] bounds;
    Origin origin;
    int valid;
    void* things;
    void* action;
    int count;
    void* lines;
}
struct Side { int[2] origin; short top, bottom, middle; Sector* area; }

int firstflat @export("firstflat");
int lastflat @export("lastflat");
int numflats @export("numflats");
int firstspritelump @export("firstspritelump");
int lastspritelump @export("lastspritelump");
int numspritelumps @export("numspritelumps");
int numtextures @export("numtextures");
int* texturewidthmask @export("texturewidthmask");
int* textureheight @export("textureheight");
int* texturecompositesize @export("texturecompositesize");
short** texturecolumnlump @export("texturecolumnlump");
ushort** texturecolumnofs @export("texturecolumnofs");
int* texturetranslation @export("texturetranslation");
int* flattranslation @export("flattranslation");
int* spritewidth @export("spritewidth");
int* spriteoffset @export("spriteoffset");
int* spritetopoffset @export("spritetopoffset");
char* colormaps @export("colormaps");
int flatmemory @export("flatmemory");
int texturememory @export("texturememory");
int spritememory @export("spritememory");
Texture** textures;
Texture** buckets;
char** cache;

extern int demoplayback;
extern int skytexture;
extern int numsectors;
extern Sector* sectors;
extern int numsides;
extern Side* sides;
extern int numsprites;
extern Sprite* sprites;
extern Node thinkercap;
extern fn void tick(Actor* m) @cname("P_MobjThinker");
extern fn int length(int id) @cname("W_LumpLength");
extern fn int require_lump(char* s) @cname("W_GetNumForName");
extern fn int lookup(char* s) @cname("W_CheckNumForName");
extern fn uint hash(char* s) @cname("W_LumpNameHash");
extern fn char* load(int id, int tag) @cname("W_CacheLumpNum");
extern fn void drop(int id) @cname("W_ReleaseLumpNum");
extern fn void* zone(int n, int tag, void** owner) @cname("Z_Malloc");
extern fn void release(void* p) @cname("Z_Free");
extern fn void retag(void* p, int tag, char* file, int line) @cname("Z_ChangeTag2");
extern fn void fail(char* msg, ...) @cname("I_Error");
extern fn void error_text(char* fmt, char* value) @cname("DoomErrorText");
extern fn int console() @cname("I_ConsoleStdout");
extern fn int strncasecmp(char* a, char* b, usz n);
extern fn int putchar(int c);
extern fn int puts(char* s);
extern fn void* memset(void* p, int value, usz n);
extern fn void* memcpy(void* dst, void* src, usz n);

fn void* alloc(int n) => zone(n, STATIC, null);
fn void* zeroes(int n) => memset(alloc(n), 0, (usz)n);
fn int min(int a, int b) => a < b ? a : b;
fn int max(int a, int b) => a > b ? a : b;

fn int read16(char* p) => (short)(p[0] | ((int)p[1] << 8));
fn int read32(char* p) => (read16(p) & 65535) | (read16(p+2) << 16);

fn void paint(char* src, char* dst, int y, int height) @export("R_DrawColumnInCache")
{
    while (src[0] != 255)
    {
        int pos = y+src[0];
        int n = src[1];
        int first = max(0, pos);
        int end = min(height, pos+n);
        // A clipped post still starts at its first source pixel.
        if (end > first) memcpy(dst+first, src+3, (usz)(end-first));
        src += (sz)(n+4);
    }
}

fn void index_columns(int id) @export("R_GenerateLookup")
{
    Texture* t = textures[id];
    cache[id] = null;
    texturecompositesize[id] = 0;
    char* counts = zeroes(t.width);
    Patch* parts = &t.first;
    for (int i = 0; i < t.count; ++i)
    {
        Patch p = parts[i];
        char* image = load(p.lump, CACHE);
        int end = min(t.width, p.x+read16(image));
        for (int x = max(0,p.x); x < end; ++x)
        {
            ++counts[x];
            texturecolumnlump[id][x] = (short)p.lump;
            texturecolumnofs[id][x] = (ushort)(read32(image+8+4*(x-p.x))+3);
        }
    }
    for (int x = 0; x < t.width; ++x)
    {
        if (!counts[x])
        {
            puts("R_GenerateLookup: column without a patch");
            break;
        }
        if (counts[x] == 1) continue;
        texturecolumnlump[id][x] = -1;
        texturecolumnofs[id][x] = (ushort)texturecompositesize[id];
        texturecompositesize[id] += t.height;
        if (texturecompositesize[id] > 65536) fail("R_GenerateLookup: texture exceeds 64k");
    }
    release(counts);
}

fn void compose(int id) @export("R_GenerateComposite")
{
    Texture* t = textures[id];
    char* block = zone(texturecompositesize[id], STATIC, (void**)&cache[id]);
    Patch* parts = &t.first;
    for (int i = 0; i < t.count; ++i)
    {
        Patch p = parts[i];
        char* image = load(p.lump, CACHE);
        int end = min(t.width, p.x+read16(image));
        for (int x = max(0,p.x); x < end; ++x)
        {
            if (texturecolumnlump[id][x] >= 0) continue;
            char* col = image+read32(image+8+4*(x-p.x));
            paint(col, block+texturecolumnofs[id][x], p.y, t.height);
        }
    }
    retag(block, CACHE, "r_data.c3", 0);
}

fn char* column(int id, int x) @export("R_GetColumn")
{
    x &= texturewidthmask[id];
    int lump = texturecolumnlump[id][x];
    int pos = texturecolumnofs[id][x];
    if (lump > 0) return load(lump, CACHE)+pos;
    if (!cache[id]) compose(id);
    return cache[id]+pos;
}

fn uint bucket(char* name) => hash(name) % (uint)numtextures;

fn void index_names()
{
    buckets = zeroes(numtextures*(int)usz::size);
    // Insert in reverse so the first occurrence wins.
    for (int i = numtextures-1; i >= 0; --i)
    {
        Texture* t = textures[i];
        uint key = bucket(&t.name[0]);
        t.index = i;
        t.next = buckets[key];
        buckets[key] = t;
    }
}

fn int* identity(int n)
{
    int* table = alloc((n+1)*4);
    for (int i = 0; i < n; ++i) table[i] = i;
    return table;
}

fn int* patch_names(int* count)
{
    int id = require_lump("PNAMES");
    char* src = load(id, STATIC);
    *count = read32(src);
    int* list = alloc(*count*4);
    char[9] name;
    name[8] = 0;
    for (int i = 0; i < *count; ++i)
    {
        memcpy(&name[0], src+4+8*i, 8);
        list[i] = lookup(&name[0]);
    }
    drop(id);
    return list;
}

fn void parse(int id, char* src, int available, int* list, int count)
{
    int n = read16(src+20);
    int width = read16(src+12);
    int height = read16(src+14);
    if (n < 1 || n > (available-22)/10 || width < 1 || height < 1)
    {
        fail("R_InitTextures: invalid dimensions or patch count");
    }
    Texture* t = alloc((int)Texture::size+(n-1)*(int)Patch::size);
    textures[id] = t;
    t.width = (short)width;
    t.height = (short)height;
    t.count = (short)n;
    memcpy(&t.name[0], src, 8);
    Patch* parts = &t.first;
    for (int j = 0; j < n; ++j)
    {
        char* p = src+22+10*j;
        int ref = read16(p+4);
        if (ref < 0 || ref >= count || list[ref] < 0) fail("R_InitTextures: missing patch in texture");
        parts[j] = { (short)read16(p), (short)read16(p+2), list[ref] };
    }
    texturecolumnlump[id] = alloc(width*2);
    texturecolumnofs[id] = alloc(width*2);
    int power = 1;
    while (power*2 <= width) power *= 2;
    texturewidthmask[id] = power-1;
    textureheight[id] = height << 16;
}

fn void directory(char* src, int limit, int first, int count, int* list, int names)
{
    if (count < 0 || count > (limit-4)/4) fail("R_InitTextures: bad directory size");
    for (int i = 0; i < count; ++i)
    {
        if (!((first+i) & 63)) putchar('.');
        int pos = read32(src+4+4*i);
        if (pos < 0 || pos > limit-22) fail("R_InitTextures: bad texture directory");
        parse(first+i, src+pos, limit-pos, list, names);
    }
}

fn void init_textures() @export("R_InitTextures")
{
    int names;
    int* list = patch_names(&names);
    int id = require_lump("TEXTURE1");
    char* first = load(id, STATIC);
    int n = read32(first);
    int other = lookup("TEXTURE2");
    char* second = other < 0 ? null : load(other, STATIC);
    int m = second ? read32(second) : 0;
    numtextures = n+m;
    textures = alloc(numtextures*(int)usz::size);
    texturecolumnlump = alloc(numtextures*(int)usz::size);
    texturecolumnofs = alloc(numtextures*(int)usz::size);
    cache = alloc(numtextures*(int)usz::size);
    texturecompositesize = alloc(numtextures*4);
    texturewidthmask = alloc(numtextures*4);
    textureheight = alloc(numtextures*4);
    int total = require_lump("S_END") - require_lump("S_START") - 1;
    if (console())
    {
        int slots = (total+63)/64 + (numtextures+63)/64 + 9;
        putchar('[');
        for (int i = 0; i < slots; ++i) putchar(' ');
        putchar(']');
        for (int i = 0; i <= slots; ++i) putchar(8);
    }
    directory(first, length(id), 0, n, list, names);
    if (second) directory(second, length(other), n, m, list, names);
    release(list);
    drop(id);
    if (second) drop(other);
    for (int i = 0; i < numtextures; ++i) index_columns(i);
    texturetranslation = identity(numtextures);
    index_names();
}

struct Entry
{
    char[8] name;
    void* file;
    uint position, length;
    void* cache;
    Entry* next;
}
extern uint numlumps;
extern Entry* lumpinfo;

// Sectors and saves carry signed 16-bit slots. Preserve the first range,
// including markers. Later ranges replace the artwork in place.
struct Slot { int lump, next; }
Slot[32768] slots;
int[1024] heads;

fn int find_flat(char* name) @export("R_CheckFlatNumForName")
{
    if (!numflats) return -1;
    for (int i = heads[hash(name) % heads.len]; i >= 0; i = slots[i].next)
    {
        if (strncasecmp(&lumpinfo[slots[i].lump].name[0], name, 8) == 0) return i;
    }
    return -1;
}

fn void init_flats() @export("R_InitFlats")
{
    for (int i = 0; i < heads.len; ++i) heads[i] = -1;
    numflats = 0;
    int start = -1;
    for (int i = 0; i < (int)numlumps; ++i)
    {
        Entry* e = &lumpinfo[i];
        if (i && e.file != lumpinfo[i-1].file) start = -1;
        if (!strncasecmp(&e.name[0], "F_START", 8) || !strncasecmp(&e.name[0], "FF_START", 8))
        {
            start = i+1;
        }
        if (start < 0 || (strncasecmp(&e.name[0], "F_END", 8) && strncasecmp(&e.name[0], "FF_END", 8)))
        {
            continue;
        }

        firstflat = start;
        lastflat = i-1;
        bool base = numflats == 0;
        for (int k = start; k < i; ++k)
        {
            char* name = &lumpinfo[k].name[0];
            int id = base ? -1 : find_flat(name);
            if (id < 0)
            {
                if (numflats == slots.len) fail("Too many flats");
                id = numflats++;
                uint key = hash(name) % heads.len;
                slots[id].next = heads[key];
                heads[key] = id;
            }
            slots[id].lump = k;
        }
        start = -1;
    }
    if (!numflats) fail("No flats found");
    flattranslation = identity(numflats);
}

fn int checked(int id)
{
    if (id < 0 || id >= numflats) fail("Invalid flat number");
    return id;
}

fn int artwork_lump(int id)
{
    int lump = slots[id].lump;
    if (length(lump) < 4096) error_text("Incomplete flat %.8s", &lumpinfo[lump].name[0]);
    return lump;
}

fn int flat_lump(int pic) @export("R_FlatLump") =>
    artwork_lump(checked(flattranslation[checked(pic)]));

// Border and finale tiles stay on the named frame.
fn char* cache_flat(char* name) @export("R_CacheFlat") => load(artwork_lump(flat(name)), CACHE);

fn void init_sprites() @export("R_InitSpriteLumps")
{
    firstspritelump = require_lump("S_START")+1;
    lastspritelump = require_lump("S_END")-1;
    numspritelumps = lastspritelump-firstspritelump+1;
    spritewidth = alloc(numspritelumps*4);
    spriteoffset = alloc(numspritelumps*4);
    spritetopoffset = alloc(numspritelumps*4);
    for (int i = 0; i < numspritelumps; ++i)
    {
        if (!(i & 63)) putchar('.');
        char* p = load(firstspritelump+i, CACHE);
        spritewidth[i] = read16(p) << 16;
        spriteoffset[i] = read16(p+4) << 16;
        spritetopoffset[i] = read16(p+6) << 16;
    }
}

fn void init_maps() @export("R_InitColormaps")
{
    colormaps = load(require_lump("COLORMAP"), STATIC);
}

fn void init() @export("R_InitData")
{
    init_textures();
    putchar('.');
    init_flats();
    putchar('.');
    init_sprites();
    putchar('.');
    init_maps();
    init_filter();
}

fn int flat(char* name) @export("R_FlatNumForName")
{
    int id = find_flat(name);
    if (id < 0) error_text("Missing flat %.8s", name);
    return id;
}

fn int find(char* name) @export("R_CheckTextureNumForName")
{
    if (name[0] == '-') return 0;
    for (Texture* t = buckets[bucket(name)]; t; t = t.next)
    {
        if (!strncasecmp(&t.name[0], name, 8)) return t.index;
    }
    return -1;
}

fn int number(char* name) @export("R_TextureNumForName")
{
    int id = find(name);
    if (id < 0) fail("R_TextureNumForName: texture not found");
    return id;
}

fn int fetch(int lump)
{
    load(lump, CACHE);
    return length(lump);
}

fn void preload() @export("R_PrecacheLevel")
{
    if (demoplayback) return;
    char* flats = zeroes(numflats);
    for (int i = 0; i < numsectors; ++i)
    {
        flats[checked(sectors[i].floor)] = 1;
        flats[checked(sectors[i].ceiling)] = 1;
    }
    flatmemory = 0;
    for (int i = 0; i < numflats; ++i)
    {
        if (flats[i]) flatmemory += fetch(slots[i].lump);
    }
    release(flats);

    char* walls = zeroes(numtextures);
    for (int i = 0; i < numsides; ++i)
    {
        walls[sides[i].top] = 1;
        walls[sides[i].middle] = 1;
        walls[sides[i].bottom] = 1;
    }
    walls[skytexture] = 1;
    texturememory = 0;
    for (int i = 0; i < numtextures; ++i)
    {
        if (!walls[i]) continue;
        Texture* t = textures[i];
        Patch* parts = &t.first;
        for (int j = 0; j < t.count; ++j) texturememory += fetch(parts[j].lump);
    }
    release(walls);

    char* things = zeroes(numsprites);
    for (Node* p = thinkercap.next; p != &thinkercap; p = p.next)
    {
        if (p.action == (void*)&tick) things[((Actor*)p).sprite] = 1;
    }
    spritememory = 0;
    for (int i = 0; i < numsprites; ++i)
    {
        if (!things[i]) continue;
        Sprite s = sprites[i];
        for (int j = 0; j < s.count; ++j)
        {
            for (int k = 0; k < 8; ++k) spritememory += fetch(firstspritelump+s.frames[j].lumps[k]);
        }
    }
    release(things);
}

struct Picture { ushort* pixels; int w, h, id, shift; }
extern int art_shift;

// One scale per slot. The wall, sprite and floor tables have independent
// keys, and a collision releases the previous image before replacement.
Picture[12288] pictures;
ushort* flat_pixels @export("flat_pixels");
extern fn void* malloc(usz size);
extern fn void free(void* p);

fn void clear_art() @export("R_ClearArt")
{
    for (int i = 0; i < pictures.len; ++i)
    {
        if (pictures[i].pixels) free(pictures[i].pixels);
        pictures[i].pixels = null;
    }
    flat_pixels = null;
}

fn void resize_art(Picture* img, int w, int h)
{
    if (w <= 0 || h <= 0 || w > 32768 || h > 32768 || w > 67108864/h)
    {
        fail("Invalid artwork size");
    }
    img.pixels = (ushort*)malloc((usz)(2*w*h));
    if (!img.pixels) fail("Out of memory for artwork");
    img.w = w;
    img.h = h;
}

fn Picture* lookup_art(int base, int id, int w, int h)
{
    Picture* img = &pictures[base+(id & 4095)];
    if (img.pixels)
    {
        if (img.id == id && img.shift == art_shift) return img;
        free(img.pixels);
    }
    resize_art(img, w, h);
    img.id = id;
    img.shift = 0;
    for (int i = 0; i < w*h; ++i) img.pixels[i] = 65535;
    return img;
}

// Indexed MMPX, adapted from McGuire and Gagiu (2021).
// https://jcgt.org/published/0010/02/04/
extern fn int filter_preference() @cname("R_GetFilterPreference");
bool mmpx;
ushort[256] brightness;

fn void init_filter()
{
    mmpx = filter_preference() != 0;
    if (!mmpx) return;
    // Compare the base palette before gamma, lighting and damage flashes.
    int id = require_lump("PLAYPAL");
    if (length(id) < 768) fail("Incomplete PLAYPAL");
    char* p = load(id, CACHE);
    for (int i = 0; i < 256; ++i)
    {
        brightness[i] = (ushort)p[3*i] + (ushort)p[3*i+1] + (ushort)p[3*i+2];
    }
}

fn ushort light(ushort c) => c == 65535 ? c : brightness[c];

fn ushort sample(ushort* src, int w, int h, bool tile, int x, int y)
{
    if (x < 0 || y < 0 || x >= w || y >= h)
    {
        if (!tile) return 65535;
        x = (x+3*w) % w;
        y = (y+3*h) % h;
    }
    return src[y*w+x];
}

fn void refine(ushort* src, ushort* dst, int w, int h, bool tile)
{
    // Clockwise from north. Side i connects corners i and j.
    const int[4] DX = {0,1,0,-1};
    const int[4] DY = {-1,0,1,0};
    const int[4] ORDER = {0,2,3,1};
    for (int y = 0; y < h; ++y)
    {
        for (int x = 0; x < w; ++x)
        {
            ushort c = src[y*w+x];
            ushort[4] side, diag, far, quad;
            for (int i = 0; i < 4; ++i)
            {
                int l = (i+3) & 3;
                side[i] = sample(src,w,h,tile,x+DX[i],y+DY[i]);
                diag[i] = sample(src,w,h,tile,x+DX[i]+DX[l],y+DY[i]+DY[l]);
                far[i] = sample(src,w,h,tile,x+2*DX[i],y+2*DY[i]);
                quad[i] = c;
            }
            // Round corners while preserving single pixels.
            for (int i = 0; i < 4; ++i)
            {
                int j = (i+1) & 3;
                int k = (i+2) & 3;
                int l = (i+3) & 3;
                ushort ink = side[i];
                if (ink == c || ink != side[l] || ink == side[j] || ink == side[k]) continue;
                bool darker = light(ink) <= light(c);
                if (c != diag[i] && (!darker || (c != diag[l] && c != diag[j]))) continue;
                if (ink == diag[i] && darker && c == far[l] && c == far[i]) continue;
                quad[i] = ink;
            }
            // Junctions and pointed tips span two corners.
            for (int i = 0; i < 4; ++i)
            {
                int j = (i+1) & 3;
                int k = (i+2) & 3;
                int l = (i+3) & 3;
                ushort ink = side[i];
                if (ink == c || side[k] != c || far[k] != c) continue;
                bool join = diag[i] == c && diag[j] == c && side[l] == ink && side[j] == ink &&
                    sample(src,w,h,tile,x+3*DX[i],y+3*DY[i]) != ink;
                bool tip = light(ink) < light(c) && diag[k] == c && diag[l] == c &&
                    side[l] != c && side[j] != c && diag[i] != c && diag[j] != c;
                if (join || tip)
                {
                    quad[i] = ink;
                    quad[j] = ink;
                }
            }
            // Continue shallow slopes vertically before horizontally.
            for (int t = 0; t < 4; ++t)
            {
                int i = ORDER[t];
                int j = (i+1) & 3;
                int k = (i+2) & 3;
                int l = (i+3) & 3;
                ushort ink = side[i];
                if (ink == c || ink == side[k] || ink == diag[k] || ink == diag[l]) continue;
                if (diag[i] == ink && side[j] == ink && far[j] == ink && side[l] != ink &&
                    sample(src,w,h,tile,x+2*DX[j]-DX[i],y+2*DY[j]-DY[i]) != ink)
                {
                    quad[i] = quad[j];
                }
                else if (diag[j] == ink && side[l] == ink && far[l] == ink && side[j] != ink &&
                         sample(src,w,h,tile,x+2*DX[l]-DX[i],y+2*DY[l]-DY[i]) != ink)
                {
                    quad[j] = quad[i];
                }
            }
            int pos = 4*y*w+2*x;
            dst[pos] = quad[0];
            dst[pos+1] = quad[1];
            dst[pos+2*w] = quad[3];
            dst[pos+2*w+1] = quad[2];
        }
    }
}

// Scale2x wraps at tiled edges. Gaps in sprites and pixels outside
// their bounds share a sentinel distinct from every palette index.
fn void scale2x(ushort* src, ushort* dst, int w, int h, bool tile)
{
    for (int y = 0; y < h; ++y)
    {
        for (int x = 0; x < w; ++x)
        {
            int i = y*w+x;
            int j = 4*y*w+2*x;
            ushort c = src[i];
            ushort u = y ? src[i-w] : tile ? src[i+w*(h-1)] : 65535;
            ushort d = y+1 < h ? src[i+w] : tile ? src[x] : 65535;
            ushort l = x ? src[i-1] : tile ? src[i+w-1] : 65535;
            ushort r = x+1 < w ? src[i+1] : tile ? src[i-w+1] : 65535;
            bool edge = u != d && l != r;
            dst[j] = edge && u == l ? u : c;
            dst[j+1] = edge && u == r ? u : c;
            dst[j+2*w] = edge && d == l ? d : c;
            dst[j+2*w+1] = edge && d == r ? d : c;
        }
    }
}

fn void enlarge(Picture* img, bool tile)
{
    for (; img.shift < art_shift; ++img.shift)
    {
        int w = img.w;
        int h = img.h;
        ushort* src = img.pixels;
        resize_art(img, 2*w, 2*h);
        ushort* dst = img.pixels;
        if (mmpx) { refine(src, dst, w, h, tile); }
        else { scale2x(src, dst, w, h, tile); }
        free(src);
    }
}

fn void posts(Picture* img, int x, int origin, char* src)
{
    while (src[0] != 255)
    {
        int n = src[1];
        for (int i = 0; i < n; ++i)
        {
            int y = origin+src[0]+i;
            if (y >= 0 && y < img.h) img.pixels[y*img.w+x] = src[i+3];
        }
        src += (sz)(n+4);
    }
}

fn Picture* wall(int id) @export("R_WallArt")
{
    Texture* t = textures[id];
    Picture* img = lookup_art(0, id, t.width, t.height);
    if (img.shift) return img;
    Patch* parts = &t.first;
    for (int i = 0; i < t.count; ++i)
    {
        Patch p = parts[i];
        char* data = load(p.lump, CACHE);
        int end = min(t.width, p.x+read16(data));
        for (int x = max(0,p.x); x < end; ++x)
        {
            posts(img, x, p.y, data+read32(data+8+4*(x-p.x)));
        }
    }
    enlarge(img, true);
    return img;
}

fn Picture* sprite_art(int id, char* data) @export("R_SpriteArt")
{
    Picture* img = lookup_art(4096, id, read16(data), read16(data+2));
    if (img.shift) return img;
    for (int x = 0; x < img.w; ++x) posts(img, x, 0, data+read32(data+8+4*x));
    enlarge(img, false);
    return img;
}

fn void select_flat(int id, char* data) @export("R_SelectFlat")
{
    Picture* img = lookup_art(8192, id, 64, 64);
    if (!img.shift)
    {
        for (int i = 0; i < 4096; ++i) img.pixels[i] = data[i];
        enlarge(img, true);
    }
    flat_pixels = img.pixels;
}
