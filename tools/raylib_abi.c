/* Pointer forms of raylib calls for compilers with different conventions
 * for returning and passing C records by value. This file belongs to the
 * library. It has no engine headers, state, event loop or callbacks. */
#include "raylib.h"

void rlGetMouseDelta(Vector2 *delta) { *delta = GetMouseDelta(); }
void rlGetMouseWheelMove(Vector2 *delta) { *delta = GetMouseWheelMoveV(); }
void rlLoadImageTexture(Texture2D *out, const Image *src) { *out = LoadTextureFromImage(*src); }
void rlRefreshTexture(const Texture2D *tex, const void *data) { UpdateTexture(*tex, data); }
void rlReleaseTexture(const Texture2D *tex) { UnloadTexture(*tex); }
void rlDrawImageTexture(const Texture2D *tex, const Rectangle *src, const Rectangle *dst)
{
    DrawTexturePro(*tex, *src, *dst, (Vector2){0, 0}, 0.0f, WHITE);
}
void rlClearToBlack(void) { ClearBackground(BLACK); }
Color *rlImageColors(const Image *src) { return LoadImageColors(*src); }

void rlLoadStream(AudioStream *out, unsigned rate, unsigned bits, unsigned channels)
{
    *out = LoadAudioStream(rate, bits, channels);
}
int rlStreamReady(const AudioStream *s) { return IsAudioStreamValid(*s); }
int rlStreamProcessed(const AudioStream *s) { return IsAudioStreamProcessed(*s); }
void rlStartStream(const AudioStream *s) { PlayAudioStream(*s); }
void rlSubmitStream(const AudioStream *s, const void *data, int frames)
{
    UpdateAudioStream(*s, data, frames);
}
void rlReleaseStream(const AudioStream *s) { UnloadAudioStream(*s); }
