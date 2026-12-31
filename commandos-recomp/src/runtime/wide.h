/* A wide picture in the place of the games' fourth size, 1024x768: see wide.c. */
#pragma once
extern int g_wide_w, g_wide_h;      /* 0: the game's own 1024x768 */
extern int g_wide_first;            /* 1: the game starts in it, whatever size its own settings have */
void wide_kept(void);               /* the host's, called when the game has written its settings, its size among them */
/* Once the image is mapped, before the game starts. archive: its WARGAME.DIR or
 * WAR_MP.DIR. out: a folder of ours for the two files made from it. */
void wide_start(const char* archive, const char* out);
extern int g_net_w, g_net_h;        /* the size of a network mission; 0: the lobby's 640x480 */
void wide_net(int w, int h);        /* sets it, and makes its files; after wide_start */
