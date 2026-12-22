/* SPDX-License-Identifier: GPL-2.0-or-later
 * Modula-2 fills these arrays once during module initialization.
 * The C declarations used by the rest of the engine are read-only. */
int finetangent[4096], finesine[10240];
const int *finecosine = finesine + 2048;
unsigned tantoangle[2049];
unsigned char gammatable[5][256];

struct lookup_storage {
    int *tangents, *sines;
    unsigned *angles;
    unsigned char *gamma;
};

void LookupStorage(struct lookup_storage *tables)
{
    *tables = (struct lookup_storage){finetangent, finesine, tantoangle, gammatable[0]};
}
