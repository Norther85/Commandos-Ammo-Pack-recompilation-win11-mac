# Commandos: Behind Enemy Lines: see ../commandos.cmake
cmake_minimum_required(VERSION 3.20)
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")
project(commandos C)
include(../commandos.cmake)
commandos_game(commandos EXE "Comandos.exe" TITLE "Commandos: Behind Enemy Lines" REG "1.0" TICK 0x0060F444u
  ARCHIVE "WARGAME.DIR" WIDE "0059B260,0062B060,0061CE20,0x007AF484u,0x007AF4C8u,0x10000u,0059BF40,0x108u,0xbu,0xeu,00593870,005BA540,005BAA90,0x007B72E4u,0x2Cu,0x260u,005A1730,0x24u")
