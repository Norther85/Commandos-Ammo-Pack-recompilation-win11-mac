# Commandos: Beyond the Call of Duty: see ../commandos.cmake
cmake_minimum_required(VERSION 3.20)
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")
project(commandos_mp C)
include(../commandos.cmake)
commandos_game(commandos_mp EXE "coman_mp.exe" TITLE "Commandos: Beyond the Call of Duty" REG "1.0MP"
  ARCHIVE "WAR_MP.DIR" WIDE "0051F400,00617090,00614140,0x007253B8u,0x00725404u,0x40000u,00528290,0x52Cu,0xdu,0x10u,0051EBE0,0055CB40,0055D1F0,0x00731034u,0x20u,0x264u,0054BC50,0x26u")
