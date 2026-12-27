/*
 * The Commandos network server (mpserver.exe, "tcpserver.exe" to its author),
 * natively on macOS (and Linux), on pcrecomp's win32hle
 * (runtime/win32hle/apphost.h). Both games come with the same file, and players
 * of either connect to it: it listens on TCP ports 4321 and 4322 and passes
 * messages between them.
 *
 * It is a console program: what it prints (its address, who joins and leaves)
 * goes to the terminal, the host's own messages to stderr. Ctrl-C ends it.
 */
#include "apphost.h"

static const apphost_game server = {
    .title = "Commandos network server",
    .id = "mpserver",
    .exe = "mpserver.exe",
    .console = 1,
};

int main(int argc, char **argv) { return apphost_main(&server, argc, argv); }
