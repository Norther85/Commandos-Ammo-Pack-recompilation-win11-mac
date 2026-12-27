/*
 * commandos-server.exe - the games' own network server, with a size for the missions.
 *
 * The games play a network mission at 640x480 whatever a player chose. The recompiled
 * ones can play it at another size (src/runtime/wide.c), and all players should have the
 * same one, so it is the server's to say. The games' mpserver.exe knows nothing of this
 * and is not changed: this program starts it, and beside it answers whoever connects to
 * port 4323 with one line, "COMMANDOS 1280x720". A recompiled game asks there as it
 * joins (host.c); with no answer, as from mpserver.exe alone, it stays at 640x480.
 *
 *     commandos-server.exe [640x480 | 1280x720 | 1920x1080]     with none it asks
 *
 * It reads nothing from the network.
 */
#include <winsock2.h>
#include <windows.h>
#include <stdio.h>
#include <string.h>

#define PORT 4323
static const struct { const char *size, *what; } g_sizes[] = {
    { "640x480", "the original" }, { "1280x720", "wide" }, { "1920x1080", "wide, experimental" },
};
#define SIZES (int)(sizeof g_sizes / sizeof *g_sizes)

static char g_line[64];
static DWORD WINAPI answer(void* arg) {
    SOCKET l = (SOCKET)arg;
    for (;;) {
        SOCKET s = accept(l, NULL, NULL);
        if (s == INVALID_SOCKET) { Sleep(100); continue; }
        send(s, g_line, (int)strlen(g_line), 0);
        shutdown(s, SD_SEND);
        Sleep(20);
        closesocket(s);
    }
}

static int fail(const char* what) {
    fprintf(stderr, "\n%s\n\nPress Enter to close.\n", what);
    getchar();
    return 1;
}

int main(int argc, char** argv) {
    int pick = -1;
    char dir[MAX_PATH], exe[MAX_PATH], line[32];
    for (int i = 0; argc > 1 && i < SIZES; i++) if (!strcmp(argv[1], g_sizes[i].size)) pick = i;
    if (argc > 1 && pick < 0) {
        fprintf(stderr, "usage: commandos-server.exe [640x480 | 1280x720 | 1920x1080]\n");
        return 2;
    }
    GetModuleFileNameA(NULL, dir, sizeof dir);
    *strrchr(dir, '\\') = 0;
    snprintf(exe, sizeof exe, "%s\\..\\game\\mpserver.exe", dir);
    SetConsoleTitleA("Commandos network server");
    if (GetFileAttributesA(exe) == INVALID_FILE_ATTRIBUTES) return fail("The game's own mpserver.exe is not there: build the game first (build.cmd).");

    while (pick < 0) {
        printf("Commandos network server. The size of the missions, for every player:\n\n");
        for (int i = 0; i < SIZES; i++) printf("  %d  %-10s %s\n", i + 1, g_sizes[i].size, g_sizes[i].what);
        printf("\nNumber, or Enter for 1: ");
        fflush(stdout);
        if (!fgets(line, sizeof line, stdin)) return 1;
        if (line[0] == '\n') pick = 0;
        else if (line[0] >= '1' && line[0] < '1' + SIZES && line[1] == '\n') pick = line[0] - '1';
        else printf("\n");
    }

    WSADATA wd;
    WSAStartup(MAKEWORD(2, 2), &wd);
    snprintf(g_line, sizeof g_line, "COMMANDOS %s\n", g_sizes[pick].size);
    SOCKET l = socket(AF_INET, SOCK_STREAM, 0);
    struct sockaddr_in a = { 0 };
    a.sin_family = AF_INET, a.sin_port = htons(PORT);
    BOOL own = TRUE;      /* no second program on this port */
    setsockopt(l, SOL_SOCKET, SO_EXCLUSIVEADDRUSE, (char*)&own, sizeof own);
    if (bind(l, (struct sockaddr*)&a, sizeof a) || listen(l, 8))
        return fail("Port 4323 is in use: is another Commandos server running?");
    SetHandleInformation((HANDLE)l, HANDLE_FLAG_INHERIT, 0);   /* mpserver.exe would keep the port */
    CloseHandle(CreateThread(NULL, 0, answer, (void*)l, 0, NULL));
    printf("\nMissions are %s. Close this window to stop the server.\n\n", g_sizes[pick].size);
    fflush(stdout);

    /* mpserver.exe in this console, and gone with this program. */
    HANDLE job = CreateJobObjectA(NULL, NULL);
    JOBOBJECT_EXTENDED_LIMIT_INFORMATION li = { 0 };
    li.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
    SetInformationJobObject(job, JobObjectExtendedLimitInformation, &li, sizeof li);
    STARTUPINFOA si = { sizeof si };
    PROCESS_INFORMATION pi;
    if (!CreateProcessA(exe, NULL, NULL, NULL, TRUE, CREATE_SUSPENDED, NULL, NULL, &si, &pi))
        return fail("mpserver.exe does not start.");
    AssignProcessToJobObject(job, pi.hProcess);
    ResumeThread(pi.hThread);
    WaitForSingleObject(pi.hProcess, INFINITE);
    DWORD code = 0;
    GetExitCodeProcess(pi.hProcess, &code);
    if (argc > 1) return (int)code;
    return fail("The server has ended. If at once: another one may be running.");
}
