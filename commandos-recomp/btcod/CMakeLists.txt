# Commandos: Beyond the Call of Duty: see ../commandos.cmake
cmake_minimum_required(VERSION 3.20)
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")
project(commandos_mp C)
include(../commandos.cmake)
commandos_game(commandos_mp EXE "coman_mp.exe" TITLE "Commandos: Beyond the Call of Duty" REG "1.0MP")
