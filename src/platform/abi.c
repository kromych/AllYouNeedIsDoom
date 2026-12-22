/* SPDX-License-Identifier: GPL-2.0-or-later
 * Keep platform constants on the C side of the engine ABI. */
#include "doomtype.h"
int DoomPathSeparator(void) { return DIR_SEPARATOR; }

#include <stdio.h>

/* Keep variadic diagnostics on the host side of the ABI. */
void DoomVideoLog(int bits, int scale, int manual)
{
    printf("I_InitGraphics: framebuffer: x_res: 640, y_res: 400, x_virtual: 640, y_virtual: 400, bpp: %d\n", bits);
    if (bits == 16)
        puts("I_InitGraphics: framebuffer: RGBA: 5650, red_off: 0, green_off: 5, blue_off: 11, transp_off: 16");
    else
        puts("I_InitGraphics: framebuffer: RGBA: 8888, red_off: 16, green_off: 8, blue_off: 0, transp_off: 24");
    puts("I_InitGraphics: DOOM screen size: w x h: 320 x 200");
    printf("I_InitGraphics: %s factor: %d\n", manual ? "Scaling" : "Auto-scaling", scale);
}

void DoomPlayerLog(int skill, int mode, int map, int episode, int player, int count)
{
    printf("startskill %i  deathmatch: %i  startmap: %i  startepisode: %i\n",
           skill, mode, map, episode);
    printf("player %i of %i (%i nodes)\n", player, count, count);
}

void DoomTimeLimitLog(int minutes)
{
    printf("Levels will end after %d minute%s.\n", minutes, minutes > 1 ? "s" : "");
}

/* Adapt the screenshot formatter to a fixed signature for all ports. */
void DoomShotName(char *out, const char *format, int index, const char *extension)
{
    snprintf(out, 16, format, index, extension);
    out[15] = '\0';
}
