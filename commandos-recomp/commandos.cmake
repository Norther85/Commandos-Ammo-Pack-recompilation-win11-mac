# =============================================================================
# The Windows and Mac programs of both games. bel/CMakeLists.txt and
# btcod/CMakeLists.txt are the projects; each calls
#
#   commandos_game(<target> EXE <exe> TITLE <title> REG <1.0|1.0MP> [TICK <address>]
#                  ARCHIVE <file> WIDE <eighteen values, src/runtime/wide.c>)
#
# (the Mac's network server, server/CMakeLists.txt, has no picture and gives neither)
#
# after its lift is made (tools/games.py). build.ps1 (Windows) and build-mac.sh do
# everything from the installers; by hand on Windows: build.cmd bel
# =============================================================================
set(PCRECOMP "${CMAKE_CURRENT_LIST_DIR}/../pcrecomp" CACHE PATH "pcrecomp checkout")
set(COMMANDOS_DIR "${CMAKE_CURRENT_LIST_DIR}")
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE RelWithDebInfo)
endif()
option(COMMANDOS_TRACE "record a ring buffer of lifted function entries" OFF)
if(NOT WIN32)
  # Optimised: a game compiles for two minutes instead of one, and takes 6% of a
  # core in a mission at 1280x720 instead of 52 to 79%; at 1920x1080 12% instead of a
  # whole one (docs/plan.md). build-mac.sh --quick turns it off.
  option(PCRECOMP_GEN_OPT "optimise the generated C" ON)
  include(${PCRECOMP}/cmake/pcrecomp_hle.cmake)   # not in the function: it enables a language
endif()

function(commandos_game target)
  cmake_parse_arguments(G "" "EXE;TITLE;REG;TICK;ARCHIVE;WIDE" "" ${ARGN})
  if(NOT G_TICK)
    set(G_TICK 0u)
  endif()

  set(wide)
  if(G_WIDE)
    string(REPLACE "," ";" G_WIDE "${G_WIDE}")
    list(GET G_WIDE 0 mode)
    list(GET G_WIDE 1 open)
    list(GET G_WIDE 2 view)
    list(GET G_WIDE 3 name)
    list(GET G_WIDE 4 flags)
    list(GET G_WIDE 5 bit)
    list(GET G_WIDE 6 step)
    list(GET G_WIDE 7 state)
    list(GET G_WIDE 8 lobby)
    list(GET G_WIDE 9 net)
    list(GET G_WIDE 10 go)
    list(GET G_WIDE 11 save)
    list(GET G_WIDE 12 read)
    list(GET G_WIDE 13 now)
    list(GET G_WIDE 14 now_w)
    list(GET G_WIDE 15 kept)
    list(GET G_WIDE 16 pick)
    list(GET G_WIDE 17 first)
    set(wide WIDE_MODE=${mode} WIDE_OPEN=${open} WIDE_VIEW=${view} WIDE_NAME=${name} WIDE_NAME_FLAGS=${flags} WIDE_NAME_BIT=${bit} WIDE_STEP=${step} WIDE_STATE=${state} WIDE_LOBBY=${lobby} WIDE_NET=${net} WIDE_GO=${go}
      WIDE_SAVE=${save} WIDE_READ=${read} WIDE_NOW=${now} WIDE_NOW_W=${now_w} WIDE_KEPT=${kept} WIDE_PICK=${pick} WIDE_PICK_FIRST=${first})
  endif()

  if(NOT WIN32)
    # macOS (Apple silicon or Intel) and Linux: the same lifted C on pcrecomp's
    # win32hle, no Windows and no Wine. mac/port.c is the game's whole host
    # (pcrecomp/docs/MACOS.md).
    set(sources mac/port.c)
    if(wide)
      list(APPEND sources ${COMMANDOS_DIR}/src/runtime/wide.c ${COMMANDOS_DIR}/src/runtime/mac.c)
      list(APPEND wide "ARCHIVE=\"${G_ARCHIVE}\"")
    endif()
    pcrecomp_hle_executable(${target} SOURCES ${sources} DEFINES ${wide})
    target_include_directories(${target} PRIVATE ${COMMANDOS_DIR}/src/runtime)
    return()
  endif()

  if(NOT CMAKE_SIZEOF_VOID_P EQUAL 4)
    message(FATAL_ERROR "the host must be 32-bit: use build.cmd (vcvarsall amd64_x86)")
  endif()
  if(NOT MSVC)
    message(FATAL_ERROR "runtime/native32 is MSVC x86 inline assembly")
  endif()
  include(${PCRECOMP}/cmake/pcrecomp_gen.cmake)
  add_executable(${target}
    ${COMMANDOS_DIR}/src/runtime/host.c
    ${COMMANDOS_DIR}/src/runtime/wide.c
    ${PCRECOMP}/runtime/native32/native32.c
    ${PCRECOMP}/runtime/recomp32/image_loader.c
    ${PCRECOMP}/runtime/recomp32/recomp_trace.c)
  include(${PCRECOMP}/cmake/pcrecomp_present.cmake)
  pcrecomp_present(${target})       # the window: 4:3, F10, F11, the ini
  pcrecomp_gen_sources(${target})
  target_include_directories(${target} PRIVATE
    src/recomp/gen ${PCRECOMP}/runtime ${PCRECOMP}/runtime/native32 ${PCRECOMP}/runtime/recomp32)
  target_compile_definitions(${target} PRIVATE
    RECOMP_RETADDR=0u _CRT_SECURE_NO_WARNINGS RECOMP_FLAT_MEMORY RECOMP_LOCAL_REGS
    "EXE_NAME=\"${G_EXE}\"" "HOST_ID=\"${target}\"" "GAME_TITLE=\"${G_TITLE}\"" "REG_VERSION=\"${G_REG}\"" TICK_OBJ=${G_TICK}
    "ARCHIVE=\"${G_ARCHIVE}\"" ${wide})
  # Linked high and not relocatable, so the guest's 0x00400000 is free.
  # /NXCOMPAT is load-bearing: a native call into guest code faults, and that
  # fault is the callback trampoline.
  target_link_options(${target} PRIVATE /BASE:0x60000000 /FIXED:NO /DYNAMICBASE:NO
                      /NXCOMPAT /LARGEADDRESSAWARE /STACK:0x40000 /MANIFESTUAC:NO /MAP)
  set_source_files_properties(${COMMANDOS_DIR}/src/runtime/host.c PROPERTIES COMPILE_OPTIONS "/W3")
  target_link_libraries(${target} PRIVATE user32 gdi32 kernel32 winmm advapi32 ole32 dxguid dbghelp ws2_32)
  # The network server with a size for the missions: starts the game's own mpserver.exe.
  add_executable(commandos-server ${COMMANDOS_DIR}/server/win/server.c)
  target_compile_definitions(commandos-server PRIVATE _CRT_SECURE_NO_WARNINGS)
  target_link_libraries(commandos-server PRIVATE ws2_32)
  if(COMMANDOS_TRACE)
    target_compile_definitions(${target} PRIVATE RECOMP_TRACE=1)
  endif()
  if(EXISTS ${CMAKE_CURRENT_SOURCE_DIR}/work/game.rc)   # the game's own icon (tools/resources.py)
    enable_language(RC)
    target_sources(${target} PRIVATE work/game.rc)
  endif()
endfunction()
