/* Inspect the C engine's private capture buffer in the test executable.
 * The game executable still links the unmodified statdump object. */
#include "statdump.c"

const wbstartstruct_t *DoomStatAt(unsigned index)
{
    return index < (unsigned) num_captured_stats ? &captured_stats[index] : NULL;
}
