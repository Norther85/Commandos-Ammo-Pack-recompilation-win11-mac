/* What the Mac hosts of both games share: the wide picture's setting and its lines in
 * the settings menu, and the size of a network mission. See mac.c. */
#pragma once
#include "apphost.h"
int  mac_option(int argc, char** argv, int i);   /* --wide */
void mac_setup(void);                            /* in the port's setup */
extern hle_menu_item_t mac_menu[1];
void mac_menu_chosen(int id);
#define MAC_GAME \
    .option = mac_option, .menu = mac_menu, .menu_n = 1, .menu_chosen = mac_menu_chosen, \
    .usage = "  --wide WxH | off  the picture in the place of 1024x768, for this start only"
