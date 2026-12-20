/* Write a second file with the pinned savegame implementation, in the
 * same process. The legacy format includes low words of live pointers. */
#define specials_e control_specials
#define save_stream control_stream
#define savegame_error control_error
#define savegamelength control_length
#define P_SaveGameFile ControlSlot
#define P_TempSaveGameFile ControlTemp
#define P_WriteSaveGameHeader ControlHeader
#define P_ReadSaveGameHeader ControlReadHeader
#define P_ReadSaveGameEOF ControlReadEOF
#define P_WriteSaveGameEOF ControlEOF
#define P_ArchivePlayers ControlPlayers
#define P_UnArchivePlayers ControlReadPlayers
#define P_ArchiveWorld ControlWorld
#define P_UnArchiveWorld ControlReadWorld
#define P_ArchiveThinkers ControlThinkers
#define P_UnArchiveThinkers ControlReadThinkers
#define P_ArchiveSpecials ControlSpecials
#define P_UnArchiveSpecials ControlReadSpecials
#include "p_saveg.c"
#undef specials_e
#undef save_stream
#undef savegame_error
#undef savegamelength
#undef P_SaveGameFile
#undef P_TempSaveGameFile
#undef P_WriteSaveGameHeader
#undef P_ReadSaveGameHeader
#undef P_ReadSaveGameEOF
#undef P_WriteSaveGameEOF
#undef P_ArchivePlayers
#undef P_UnArchivePlayers
#undef P_ArchiveWorld
#undef P_UnArchiveWorld
#undef P_ArchiveThinkers
#undef P_UnArchiveThinkers
#undef P_ArchiveSpecials
#undef P_UnArchiveSpecials
