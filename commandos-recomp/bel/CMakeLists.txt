# Commandos: Behind Enemy Lines: see ../commandos.cmake
cmake_minimum_required(VERSION 3.20)
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")
project(commandos C)
include(../commandos.cmake)
commandos_game(commandos EXE "Comandos.exe" TITLE "Commandos: Behind Enemy Lines" REG "1.0" TICK 0x0060F444u)
