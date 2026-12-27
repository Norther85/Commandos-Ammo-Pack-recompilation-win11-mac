/*
 * Commandos: Beyond the Call of Duty, natively on macOS (and Linux): the
 * port's whole host, on pcrecomp's win32hle (runtime/win32hle/apphost.h). Made
 * from Behind Enemy Lines' (../../bel/mac/port.c), whose engine it shares.
 *
 * C:\ is the game's folder. The registry key is the expansion's own, 1.0MP:
 * without DirCd and DirIns the game stops at start-up with "DIRECTX 5 NOT
 * FOUND". Both are the game's folder, as the Windows host has them.
 */
#include "apphost.h"
#include "mac.h"

static const apphost_reg registry[] = {
    { APPHOST_HKLM, "SOFTWARE\\Pyro\\Commandos\\1.0MP", "DirCd", "$GAME" },
    { APPHOST_HKLM, "SOFTWARE\\Pyro\\Commandos\\1.0MP", "DirIns", "$GAME" },
    { 0, NULL, NULL, NULL },
};

/* waveOut only, as for Behind Enemy Lines: with DirectSound open the engine
 * reaches into Miles' own sample and driver structures. */
static void setup(int argc, char **argv) {
    (void)argc, (void)argv;
    hle_mss_waveout_only = 1;
    mac_setup();
}

static const apphost_game game = {
    .title = "Commandos: Beyond the Call of Duty",
    .id = "commandos_mp",
    .exe = "coman_mp.exe",
    .registry = registry,
    .setup = setup,
    MAC_GAME,
};

int main(int argc, char **argv) { return apphost_main(&game, argc, argv); }
