# mpserver.exe, the network server both games come with, for the Mac: see
# ../commandos.cmake. Windows runs the original as it is.
cmake_minimum_required(VERSION 3.20)
project(mpserver C)
if(WIN32)
  message(FATAL_ERROR "mpserver.exe runs on Windows as it is: there is nothing to build")
endif()
include(../commandos.cmake)
commandos_game(mpserver)
