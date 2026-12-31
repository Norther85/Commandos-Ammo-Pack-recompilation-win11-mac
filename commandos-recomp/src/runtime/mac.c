/*
 * mac.c - what the Mac hosts of both games share (bel/mac/port.c, btcod/mac/port.c), as
 * host.c has it for Windows: which wide picture takes the place of 1024x768, chosen in
 * the settings menu (Cmd+comma, or Picture in the top bar) and kept in <id>.window; that the
 * game starts in it; and the size of a network mission, which the server says. The picture
 * itself is wide.c's.
 */
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <netinet/in.h>
#include <poll.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>
#include "mac.h"
#include "wide.h"

/* The sizes and their names in the menu are host.c's: 1280x720 when nothing was chosen,
 * the bigger ones show more than a narrow map has. Every width divides by 8. */
static const char* const g_wides[] = { "off", "1280x720", "1360x768", "1600x900", "1920x1080" };
#define WIDES ((int)(sizeof g_wides / sizeof *g_wides))
#define WIDE_DEFAULT 1
static hle_menu_item_t g_items[WIDES] = {
    { "Off (1024x768)", NULL, APPHOST_MENU }, { "1280x720", NULL, APPHOST_MENU + 1 },
    { "1360x768 (experimental)", NULL, APPHOST_MENU + 2 }, { "1600x900 (experimental)", NULL, APPHOST_MENU + 3 },
    { "1920x1080 (experimental)", NULL, APPHOST_MENU + 4 },
};
hle_menu_item_t mac_menu[1] = {
    { "Wide picture, in place of 1024x768 (from the next start)", NULL, 0, 0, g_items, WIDES },
};
static void check(const char* size) {
    for (int i = 0; i < WIDES; i++) g_items[i].checked = !strcmp(size, g_wides[i]);
}
/* start=wide, or no such line: the game's next start is in the wide picture, whatever size it
 * kept itself. Once it has written its settings after such a start they have the size, and
 * start=game leaves it to them: another size, chosen in the game's Video menu, then stays. */
static int g_next;                           /* chosen in this run, so for the next start */
void wide_kept(void) {
    const char* start = apphost_setting("start");
    if (!g_next && (!start || strcmp(start, "game"))) apphost_set("start", "game");
}
void mac_menu_chosen(int id) {
    const char* size = g_wides[id - APPHOST_MENU];
    char note[64];
    apphost_set("wide", size);
    apphost_set("start", "wide"), g_next = 1;
    check(size);
    snprintf(note, sizeof note, "wide picture %s from the next start", size);
    apphost_note(note);
    fprintf(stderr, "[wide] chosen for the next start: %s\n", size);
}

static const char* g_option;
int mac_option(int argc, char** argv, int i) {
    if (strcmp(argv[i], "--wide") || i + 1 >= argc) return 0;
    g_option = argv[i + 1];
    return 2;
}

/* The server's size: it answers whoever connects to 4323 with one line, "COMMANDOS
 * 1280x720" (server/mac/port.c, server/win/server.c), and only a size of our own list
 * is taken. Asked once the game has reached the server, so a Mac's question about the
 * local network, which holds the first connection up, is behind us. No answer within a
 * second, as from the original server on a PC: the lobby's 640x480. */
#define SERVER_PORT 4321
#define SIZE_PORT 4323
static void ask_size(uint32_t ip, unsigned port) {
    if (port != SERVER_PORT) return;
    char line[64] = "", want[64];
    int got = 0, w = 0, h = 0, s = socket(AF_INET, SOCK_STREAM, 0);
    if (s < 0) return;
    struct sockaddr_in a = { 0 };
    a.sin_family = AF_INET, a.sin_port = htons(SIZE_PORT), a.sin_addr.s_addr = ip;
    fcntl(s, F_SETFL, O_NONBLOCK);
    hle_block_begin();                       /* the game's other threads go on */
    uint32_t end = hle_ticks_ms() + 1000;
    if (!connect(s, (struct sockaddr*)&a, sizeof a) || errno == EINPROGRESS)
        while (got < (int)sizeof line - 1 && !strchr(line, '\n')) {
            struct pollfd p = { s, POLLIN, 0 };
            int left = (int)(end - hle_ticks_ms());
            if (left <= 0 || poll(&p, 1, left) != 1) break;
            ssize_t n = recv(s, line + got, sizeof line - 1 - (size_t)got, 0);
            if (n <= 0) break;
            line[got += (int)n] = 0;
        }
    close(s);
    hle_block_end();
    for (int i = 1; i < WIDES; i++) {
        snprintf(want, sizeof want, "COMMANDOS %s\n", g_wides[i]);
        if (!strcmp(line, want)) sscanf(g_wides[i], "%dx%d", &w, &h);
    }
    if (w != g_net_w || h != g_net_h) wide_net(w, h);
}

void mac_setup(void) {
    char archive[1024], out[1100];
    const char *kept = apphost_setting("wide"), *start = apphost_setting("start");
    int w = 0, h = 0;
    g_wide_first = !start || strcmp(start, "game") != 0;
    if (!kept) kept = g_wides[WIDE_DEFAULT];
    check(kept);
    if (g_option) kept = g_option;
    /* The game tells its sizes apart by the width: ours has to be wider than 800x600's.
     * A width that 8 does not divide comes out slanted. */
    if (sscanf(kept, "%dx%d", &w, &h) == 2) {
        if (w < 1024 || w > 3840 || h < 700 || h > 2160) fprintf(stderr, "[wide] %s refused: 1024x700 to 3840x2160\n", kept);
        else g_wide_w = w & ~7, g_wide_h = h;
    }
    hle_host_path("C:\\" ARCHIVE, archive, sizeof archive);
    snprintf(out, sizeof out, "%s/wide", apphost_own_dir);
    wide_start(archive, out);
    hle_ws_connect_hook = ask_size;
}
