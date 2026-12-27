/*
 * The Commandos network server (mpserver.exe, "tcpserver.exe" to its author),
 * natively on macOS (and Linux), on pcrecomp's win32hle
 * (runtime/win32hle/apphost.h). Both games come with the same file, and players
 * of either connect to it: it listens on TCP ports 4321 and 4322 and passes
 * messages between them.
 *
 * It is a console program: what it prints (its address, who joins and leaves)
 * goes to the terminal, the host's own messages to stderr. Ctrl-C ends it.
 *
 * The games play a network mission at 640x480 whatever a player chose. The
 * recompiled ones can play it at another size (src/runtime/wide.c), and all
 * players should have the same one, so it is the server's to say (--size). The
 * lifted server knows nothing of this: beside it, a thread answers whoever connects
 * to port 4323 with one line, "COMMANDOS 1280x720", as commandos-server.exe does on
 * Windows (server/win/server.c). It reads nothing from the network.
 */
#include <netinet/in.h>
#include <pthread.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>
#include "apphost.h"

#define PORT 4323
static const char *const sizes[] = { "640x480", "1280x720", "1920x1080" };
static const char *size = "640x480";

static int option(int argc, char **argv, int i) {
    if (strcmp(argv[i], "--size") || i + 1 >= argc) return 0;
    for (size_t k = 0; k < sizeof sizes / sizeof *sizes; k++)
        if (!strcmp(argv[i + 1], sizes[k])) { size = sizes[k]; return 2; }
    fprintf(stderr, "--size %s: 640x480, 1280x720 or 1920x1080\n", argv[i + 1]);
    exit(64);
}

static void *answer(void *arg) {
    int l = (int)(intptr_t)arg;
    char line[64];
    int n = snprintf(line, sizeof line, "COMMANDOS %s\n", size);
    for (;;) {
        int s = accept(l, NULL, NULL);
        if (s < 0) { usleep(100000); continue; }
        send(s, line, (size_t)n, 0);
        shutdown(s, SHUT_WR);
        usleep(20000);
        close(s);
    }
    return NULL;
}

static void setup(int argc, char **argv) {
    (void)argc, (void)argv;
    struct sockaddr_in a = { 0 };
    int l = socket(AF_INET, SOCK_STREAM, 0), one = 1;
    pthread_t t;
    a.sin_family = AF_INET, a.sin_port = htons(PORT);
    signal(SIGPIPE, SIG_IGN);              /* a player who hung up before the answer */
    setsockopt(l, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one);   /* right after the last one ended */
    if (l < 0 || bind(l, (struct sockaddr *)&a, sizeof a) || listen(l, 8)) {
        printf("Port %d is in use.\n", PORT);
        exit(255);                         /* as the server itself when 4321 or 4322 is */
    }
    pthread_create(&t, NULL, answer, (void *)(intptr_t)l), pthread_detach(t);
    printf("Missions are %s.\n", size);
}

static const apphost_game server = {
    .title = "Commandos network server",
    .id = "mpserver",
    .exe = "mpserver.exe",
    .setup = setup,
    .option = option,
    .usage = "  --size WxH        the size of the missions for every player: 640x480, 1280x720 or 1920x1080",
    .console = 1,
};

int main(int argc, char **argv) { return apphost_main(&server, argc, argv); }
