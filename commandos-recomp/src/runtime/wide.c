/*
 * wide.c - a wide picture for both Commandos games.
 *
 * The games know four sizes (512x384, 640x480, 800x600, 1024x768), written into
 * their code, and store the choice as a number from 1 to 4. But a mission lays
 * itself out for whatever size the display has, so the fourth can be another one.
 * That much was found long ago by others (Ferdinand; Steven of modelrail.otenko.com,
 * "Commandos Resolution Fix"), who patch the exe and unpack the game's archive.
 * Nothing of theirs is used here, and no file of the game is changed:
 *
 *   - every change of size goes through one method (WIDE_MODE, commandos.cmake;
 *     thiscall, width, height, bits): 1024x768 becomes ours there. The menus of
 *     a network game ask for 640x480 and get it.
 *   - for its size the game opens <W>X<H>.WAD, the frame around a mission, and
 *     MENU<W>.BMP, the menu's background. Both are made here, from the user's own
 *     archive, into a folder of ours (Windows: beside the program; a Mac: with the
 *     saves). The game reads only the archive
 *     while it has one, but a file it opens to write (flags 1 or 2) is always on the
 *     disk: its open (WIDE_OPEN; thiscall, path, flags) gets our path that way.
 *   - the name of the size in the Video menu is a cached string (WIDE_NAME, with
 *     its "read already" bit in WIDE_NAME_FLAGS): ours is put there first.
 *   - which of the four it starts in the game keeps in COMANDO.CFG, and would not know
 *     ours there (WIDE_SAVE, WIDE_READ, WIDE_PICK; at the end of this file).
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "recomp_types.h"
#include "wide.h"

#define PASTE2(a, b) a##b
#define PASTE(a, b) PASTE2(a, b)
#define MODE_SHIM PASTE(sub_, WIDE_MODE)
#define MODE_LIFTED PASTE(lifted_sub_, WIDE_MODE)
#define OPEN_SHIM PASTE(sub_, WIDE_OPEN)
#define OPEN_LIFTED PASTE(lifted_sub_, WIDE_OPEN)
#define GO_SHIM PASTE(sub_, WIDE_GO)
#define GO_LIFTED PASTE(lifted_sub_, WIDE_GO)
#define STEP_SHIM PASTE(sub_, WIDE_STEP)
#define STEP_LIFTED PASTE(lifted_sub_, WIDE_STEP)
#define VIEW_SHIM PASTE(sub_, WIDE_VIEW)
#define VIEW_LIFTED PASTE(lifted_sub_, WIDE_VIEW)
#define SAVE_SHIM PASTE(sub_, WIDE_SAVE)
#define SAVE_LIFTED PASTE(lifted_sub_, WIDE_SAVE)
#define READ_SHIM PASTE(sub_, WIDE_READ)
#define READ_LIFTED PASTE(lifted_sub_, WIDE_READ)
#define PICK_SHIM PASTE(sub_, WIDE_PICK)
#define PICK_LIFTED PASTE(lifted_sub_, WIDE_PICK)

int g_wide_w, g_wide_h, g_net_w, g_net_h, g_wide_first;

static uint32_t s_now_w, s_now_h;          /* the size last asked for */
void MODE_LIFTED(void);
void MODE_SHIM(void) {
    if (g_wide_w && MEM32(g_esp + 4) == 1024 && MEM32(g_esp + 8) == 768) {
        MEM32(g_esp + 4) = (uint32_t)g_wide_w;
        MEM32(g_esp + 8) = (uint32_t)g_wide_h;
    }
    s_now_w = MEM32(g_esp + 4), s_now_h = MEM32(g_esp + 8);
    MODE_LIFTED();
}

/* What the systems do differently. What the game is handed is an address: on Windows
 * it shares our memory and our paths; on win32hle (a Mac) it has a memory and drives of
 * its own, so a text is copied into the first and a path said in terms of the second. */
#ifdef _WIN32
#include <windows.h>
#define SEP "\\"
#define same_name(a, b) (!_stricmp(a, b))
#define same_start(a, b, n) (!_strnicmp(a, b, n))
#define process_id() ((unsigned long)GetCurrentProcessId())
static void make_folder(const char* path) { CreateDirectoryA(path, NULL); }
static int put_in_place(const char* own, const char* to) {
    int ok = MoveFileExA(own, to, MOVEFILE_REPLACE_EXISTING) || GetFileAttributesA(to) != INVALID_FILE_ATTRIBUTES;
    DeleteFileA(own);
    return ok;
}
static const char* game_text(uint32_t at) { return (const char*)(uintptr_t)at; }
static uint32_t text_for_game(const char* s) { return (uint32_t)(uintptr_t)s; }
static void path_for_game(uint32_t* at, const char* path) { *at = text_for_game(path); }
#else
#include <strings.h>
#include <sys/stat.h>
#include <unistd.h>
#include "win32hle.h"
#define SEP "/"
#define same_name(a, b) (!strcasecmp(a, b))
#define same_start(a, b, n) (!strncasecmp(a, b, n))
#define process_id() ((unsigned long)getpid())
static void make_folder(const char* path) { mkdir(path, 0755); }
static int put_in_place(const char* own, const char* to) {
    int ok = !rename(own, to) || !access(to, R_OK);
    unlink(own);
    hle_path_changed();
    return ok;
}
static const char* game_text(uint32_t at) { return (const char*)hle_ptr(at); }
static uint32_t text_for_game(const char* s) { return hle_guest_strdup(s); }
static void path_for_game(uint32_t* at, const char* path) {
    if (!*at) *at = hle_va(hle_alloc(600));
    hle_guest_path(path, (char*)hle_ptr(*at), 600);
}
#endif

typedef struct { char wad[600], bmp[600], wad_name[32], bmp_name[32]; uint32_t wad_at, bmp_at; } files;
static files g_files[2];                   /* the wide picture's, a network mission's */
static char g_archive[512], g_out[512];
static int s_w, s_h;                       /* the size being made */

static uint32_t rd32(const uint8_t* p) { uint32_t v; memcpy(&v, p, 4); return v; }

/* A file of the archive: directories of 44-byte entries (name 32, kind, size,
 * offset), kind 1 a directory, 0xFF its end. */
static uint8_t* archive_file(FILE* f, const char* path, uint32_t* size) {
    uint32_t at = 0;
    while (*path) {
        size_t n = strcspn(path, "\\");
        uint8_t e[44];
        for (;; at += 44) {
            if (fseek(f, (long)at, SEEK_SET) || fread(e, 1, 44, f) != 44 || e[32] == 0xFF) return NULL;
            e[31] = 0;
            if (strlen((char*)e) == n && same_start((char*)e, path, n)) break;
        }
        at = rd32(e + 40);
        path += n + (path[n] == '\\');
        if (*path) continue;
        *size = rd32(e + 36);
        if (e[32] == 1 || *size > 64u << 20) return NULL;
        uint8_t* b = (uint8_t*)malloc(*size);
        if (b && (fseek(f, (long)at, SEEK_SET) || fread(b, 1, *size, f) != *size)) free(b), b = NULL;
        return b;
    }
    return NULL;
}

/* Row or column i of a bar made longer: its middle is said again. */
static uint32_t longer(uint32_t i, uint32_t n, uint32_t want) {
    uint32_t head = n / 4, mid = n / 2, tail = n - head - mid;
    if (i < head) return i;
    if (i >= want - tail) return n - (want - i);
    return head + (i - head) % mid;
}

/* The frame's file: 100 numbers, the palettes (count; 512 bytes and a 13-byte name
 * each), the pictures (count). A picture: name 32, data size, palette size, 2
 * numbers, width, height, 1 number, packed; the data; if packed the size of its
 * column table and the table (magic, height, width, where each column starts in
 * the data); its palette; the palette's number. All lie on their
 * side: 1024x768 has the top bar in BARRA01 (337) and BARRA02 (633, then the eye,
 * 54), and the right bar in BARS0000 (337) and BARS0001 (386, under the top's 45). */
static int make_wad(const uint8_t* b, uint32_t size, const char* to) {
    uint32_t p = 400, n, grown = 0;
    FILE* o = fopen(to, "wb");
    if (!o) return 0;
#define NEED(k) do { if ((k) > size || p > size - (k)) goto bad; } while (0)
    NEED(4);
    n = rd32(b + p);
    if (n > 64) goto bad;
    p += 4;
    NEED(n * 525 + 4);
    p += n * 525;
    n = rd32(b + p), p += 4;
    fwrite(b, 1, p, o);
    while (n--) {
        uint8_t h[64];
        NEED(64);
        memcpy(h, b + p, 64);
        uint32_t len = rd32(h + 32), pal = rd32(h + 36), w = rd32(h + 48), ht = rd32(h + 52), packed = rd32(h + 60);
        const uint8_t* data = b + p + 64;
        uint32_t start = p;
        p += 64;
        NEED(len);
        p += len;
        uint32_t rows = 0;
        const uint8_t* table = NULL;
        if (packed) { NEED(4); rows = rd32(b + p); p += 4; table = b + p; NEED(rows); p += rows; }
        NEED(pal);
        p += pal;
        NEED(4);
        p += 4;
        if (!strcmp((char*)h, "BARRA02.BMP") && !packed && w < 4096 && ht < 4096 && w * ht <= len) {
            uint32_t want = ht + s_w - 1024;
            uint32_t nl = len + w * (want - ht);
            memcpy(h + 32, &nl, 4), memcpy(h + 52, &want, 4);
            fwrite(h, 1, 64, o);
            for (uint32_t y = 0; y < want; y++) fwrite(data + w * longer(y, ht, want), 1, w, o);
            fwrite(data + w * ht, 1, len - w * ht, o);
            fwrite(data + len, 1, b + p - (data + len), o);
            grown |= 1;
        } else if (!strcmp((char*)h, "BARS0001.RLE") && packed && w < 4096 && rows == 12 + 4 * w) {
            uint32_t want = w + s_h - 768, nr = 12 + 4 * want, nl = 0;
            uint32_t* t = (uint32_t*)malloc(nr);
            if (!t) goto bad;
            memcpy(t, table, 12);
            t[2] = want;
            for (uint32_t x = 0; x < want; x++) {
                uint32_t s = longer(x, w, want), a = rd32(table + 12 + 4 * s), z = s + 1 < w ? rd32(table + 16 + 4 * s) : len;
                if (a > z || z > len) { free(t); goto bad; }
                t[3 + x] = nl, nl += z - a;
            }
            memcpy(h + 32, &nl, 4), memcpy(h + 48, &want, 4);
            fwrite(h, 1, 64, o);
            for (uint32_t x = 0; x < want; x++) {
                uint32_t s = longer(x, w, want), a = rd32(table + 12 + 4 * s), z = s + 1 < w ? rd32(table + 16 + 4 * s) : len;
                fwrite(data + a, 1, z - a, o);
            }
            fwrite(&nr, 1, 4, o);
            fwrite(t, 1, nr, o);
            free(t);
            fwrite(table + rows, 1, b + p - (table + rows), o);
            grown |= 2;
        } else
            fwrite(b + start, 1, p - start, o);
    }
#undef NEED
    if (!fclose(o) && grown == 3) return 1;
    return 0;
bad:
    fclose(o);
    return 0;
}

/* The menu's background: MENU1024.BMP (256 colors) as wide as the picture, its
 * top and bottom cut off equally. */
static int make_bmp(const uint8_t* b, uint32_t size, const char* to) {
    if (size < 1078 || b[0] != 'B' || b[1] != 'M') return 0;
    uint32_t bits = rd32(b + 10), w = rd32(b + 18), h = rd32(b + 22), depth = rd32(b + 28) & 0xFFFF;
    uint32_t pitch = (w + 3) & ~3u, W = (uint32_t)s_w, H = (uint32_t)s_h, P = (W + 3) & ~3u;
    if (depth != 8 || rd32(b + 30) || w > 4096 || h > 4096 || bits > size || pitch * h > size - bits) return 0;
    uint8_t* head = (uint8_t*)malloc(bits);
    uint8_t* row = (uint8_t*)calloc(1, P);
    FILE* o = head && row ? fopen(to, "wb") : NULL;
    if (!o) { free(head), free(row); return 0; }
    memcpy(head, b, bits);
    uint32_t image = P * H, all = bits + image;
    memcpy(head + 2, &all, 4), memcpy(head + 18, &W, 4), memcpy(head + 22, &H, 4), memcpy(head + 34, &image, 4);
    fwrite(head, 1, bits, o);
    uint32_t seen = H * w / W;                /* the rows of the original that fit */
    if (seen > h) seen = h;
    for (uint32_t y = 0; y < H; y++) {
        const uint8_t* s = b + bits + pitch * ((h - seen) / 2 + y * seen / H);
        for (uint32_t x = 0; x < W; x++) row[x] = s[x * w / W];
        fwrite(row, 1, P, o);
    }
    free(head), free(row);
    return !fclose(o);
}

/* Made under a name of this process, then put in place whole: a second copy of the
 * game (a network game on one PC) may be reading the file the first one made. If
 * it has it open at this moment, that one stays: both make the same. */
static int make_file(int (*make)(const uint8_t*, uint32_t, const char*), const uint8_t* b, uint32_t n, const char* to) {
    char own[640];
    snprintf(own, sizeof own, "%s.%lu", to, process_id());
    if (make(b, n, own)) return put_in_place(own, to);
    remove(own);
    return 0;
}

/* The two files for a size. */
static int make_files(files* o, int w, int h) {
    int ok = 0;
    snprintf(o->wad_name, sizeof o->wad_name, "%dX%d.WAD", w, h);
    snprintf(o->bmp_name, sizeof o->bmp_name, "MENU%d.BMP", w);
    snprintf(o->wad, sizeof o->wad, "%s" SEP "%s", g_out, o->wad_name);
    snprintf(o->bmp, sizeof o->bmp, "%s" SEP "%s", g_out, o->bmp_name);
    s_w = w, s_h = h;
    make_folder(g_out);
    FILE* f = fopen(g_archive, "rb");
    if (f) {
        uint32_t n = 0, m = 0;
        uint8_t* wad = archive_file(f, "DATOS\\RECURSOS\\BMPS\\SYSTEM\\GLOBAL\\1024X768.WAD", &n);
        uint8_t* bmp = archive_file(f, "DATOS\\RECURSOS\\BMPS\\SYSTEM\\MISC\\MENU1024.BMP", &m);
        ok = wad && bmp && make_file(make_wad, wad, n, o->wad) && make_file(make_bmp, bmp, m, o->bmp);
        free(wad), free(bmp);
        fclose(f);
    }
    path_for_game(&o->wad_at, o->wad), path_for_game(&o->bmp_at, o->bmp);
    /* without them the game would stop: its own size then */
    if (!ok) fprintf(stderr, "[wide] could not make the files for %dx%d from %s: the game's own size stays\n", w, h, g_archive);
    return ok;
}

void wide_start(const char* archive, const char* out) {
    static char name[32];
    snprintf(g_archive, sizeof g_archive, "%s", archive);
    snprintf(g_out, sizeof g_out, "%s", out);
    if (!g_wide_w) return;
    if (!make_files(&g_files[0], g_wide_w, g_wide_h)) { g_wide_w = g_wide_h = 0; return; }
    snprintf(name, sizeof name, "%d X %d", g_wide_w, g_wide_h);
    MEM32(WIDE_NAME) = text_for_game(name);
    MEM32(WIDE_NAME_FLAGS) |= WIDE_NAME_BIT;
    fprintf(stderr, "[wide] 1024x768 is %dx%d\n", g_wide_w, g_wide_h);
}

void wide_net(int w, int h) {
    g_net_w = g_net_h = 0;
    if (w && make_files(&g_files[1], w, h)) g_net_w = w, g_net_h = h;
    fprintf(stderr, "[wide] network missions are %dx%d\n", g_net_w ? g_net_w : 640, g_net_w ? g_net_h : 480);
}

static uint32_t wide_file(const char* path) {
    if (!path) return 0;
    const char* s = strrchr(path, '\\');
    s = s ? s + 1 : path;
    for (int i = 0; i < 2; i++) {
        if (i ? !g_net_w : !g_wide_w) continue;
        if (same_name(s, g_files[i].wad_name)) return g_files[i].wad_at;
        if (same_name(s, g_files[i].bmp_name)) return g_files[i].bmp_at;
    }
    return 0;
}

void OPEN_LIFTED(void);
void OPEN_SHIM(void) {
    uint32_t ours = wide_file(game_text(MEM32(g_esp + 4)));
    if (ours) {
        MEM32(g_esp + 4) = ours;
        MEM32(g_esp + 8) |= 2;
    }
    OPEN_LIFTED();
}

/* Draws a view of the map (thiscall). It fills the view with black first, but not
 * when +0x80 says that the map covers all of it. That was true up to 1024x768; a
 * wide picture can show more than the whole map, and what lay past its edge was
 * never painted: smears of old pictures. So with a wide picture always fill. */
void VIEW_LIFTED(void);
void VIEW_SHIM(void) {
    uint32_t view = g_ecx, covered = MEM32(view + 0x80);
    if (g_wide_w || g_net_w) MEM32(view + 0x80) = 0;
    VIEW_LIFTED();
    if (g_wide_w || g_net_w) MEM32(view + 0x80) = covered;
}

/* The size of a network mission. The game is a state machine: a network game sets
 * 640x480 for its lobby (the states from WIDE_LOBBY on) and goes from there to the
 * mission (WIDE_NET, a state of its own) without the size of the Video menu, which
 * only a single mission's loading (state 3) sets. */
static void set_mode(uint32_t self, uint32_t w, uint32_t h) {
    if (w == s_now_w && h == s_now_h) return;
    g_esp -= 16;
    MEM32(g_esp) = 0;                         /* a return address, for the callee to drop */
    MEM32(g_esp + 4) = w;
    MEM32(g_esp + 8) = h;
    MEM32(g_esp + 12) = 16;
    g_ecx = self;
    MODE_SHIM();
    g_ecx = self;
}

/* One step (thiscall; the state is at WIDE_STATE): the way in. */
void STEP_LIFTED(void);
void STEP_SHIM(void) {
    if (g_net_w && MEM32(g_ecx + WIDE_STATE) == WIDE_NET) set_mode(g_ecx, (uint32_t)g_net_w, (uint32_t)g_net_h);
    STEP_LIFTED();
}

/* A change of state asked for (thiscall, the new one): the way back to the lobby, by
 * Esc or at the end. Here and not at the next step: the lobby's screens are drawn for
 * 640x480, but they put their parts in the middle of the size there is when they open,
 * which is right after this. */
void GO_LIFTED(void);
void GO_SHIM(void) {
    uint32_t to = MEM32(g_esp + 4);
    if (g_net_w && MEM32(g_ecx + WIDE_STATE) == WIDE_NET && to >= WIDE_LOBBY && to < WIDE_NET) set_mode(g_ecx, 640, 480);
    GO_LIFTED();
}

/* What a line of the Options does (thiscall, its number): the four sizes of the Video menu are
 * WIDE_PICK_FIRST and the three after it. */
static uint32_t s_picked_w;                /* the width picked there, 1024 for ours; 0: none yet */
void PICK_LIFTED(void);
void PICK_SHIM(void) {
    static const uint32_t w[] = { 512, 640, 800, 1024 };
    uint32_t line = MEM32(g_esp + 4) - WIDE_PICK_FIRST;
    if (line < 4) s_picked_w = w[line];
    PICK_LIFTED();
}

/* The game writes its settings when it is quit (thiscall, the file's name). Which of its
 * four sizes to start in next it tells by the width there is at that moment (WIDE_NOW_W in
 * the object at WIDE_NOW), and it knows 512, 800 and 1024: any other counts as 640. So after a
 * wide picture the next start was at 640x480, each time. The width it sees here is the one picked
 * in the Video menu, or with none picked the one it had read: not that of a film or of a network
 * game's lobby either, which are nobody's choice. */
void SAVE_LIFTED(void);
void SAVE_SHIM(void) {
    uint32_t screen = MEM32(WIDE_NOW), now = MEM32(screen + WIDE_NOW_W);
    uint32_t kept = s_picked_w ? s_picked_w : MEM32(g_ecx + WIDE_KEPT);
    if ((int32_t)kept > 0) MEM32(screen + WIDE_NOW_W) = kept;
    SAVE_LIFTED();
    MEM32(screen + WIDE_NOW_W) = now;
    wide_kept();
}

/* And reads them when it starts (thiscall, the file's name); the size waits at WIDE_KEPT, width and
 * height, until the main menu. The file the game comes with says 800x600, and the ones written
 * before the above was mended say 640x480. */
void READ_LIFTED(void);
void READ_SHIM(void) {
    uint32_t settings = g_ecx;
    READ_LIFTED();
    if (g_wide_w && g_wide_first) MEM32(settings + WIDE_KEPT) = 1024, MEM32(settings + WIDE_KEPT + 4) = 768;
}
