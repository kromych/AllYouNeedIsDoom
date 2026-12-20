/* Test the game's own distance and panning calculations before the
 * headless driver discards the resulting audio parameters. */
#include "s_sound.c"

int DoomSpatial(mobj_t *listener, mobj_t *source, int *volume, int *pan)
{
    return S_AdjustSoundParams(listener, source, volume, pan);
}
