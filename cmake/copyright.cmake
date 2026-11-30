# Single source for the copyright line of every native build (Windows app,
# installer UI, setup engine). The settings live in config/copyright.yaml, or in
# config/copyright.example.yaml when the real file is missing: firstYear and
# continuing (true = up to the build year, false = only the first year).
# string(TIMESTAMP) honours SOURCE_DATE_EPOCH, so reproducible builds stay
# reproducible.
#
# The web build (tool/web_postbuild.dart) and macOS
# (tool/copyright_xcconfig.dart) read the same files; tool/check_config.dart
# validates them and tool/check_copyright.py keeps every place on that source.
#
# Sets LF_COPYRIGHT, for example "Copyright (C) 2026-2027 LineFM Studios".
set(LF_COPYRIGHT_CONFIG "${CMAKE_CURRENT_LIST_DIR}/../config/copyright.yaml")
if(NOT EXISTS "${LF_COPYRIGHT_CONFIG}")
  set(LF_COPYRIGHT_CONFIG "${CMAKE_CURRENT_LIST_DIR}/../config/copyright.example.yaml")
endif()
get_filename_component(LF_COPYRIGHT_CONFIG "${LF_COPYRIGHT_CONFIG}" ABSOLUTE)
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS
  "${CMAKE_CURRENT_LIST_DIR}/../config/copyright.yaml"
  "${LF_COPYRIGHT_CONFIG}")
file(STRINGS "${LF_COPYRIGHT_CONFIG}" LF_COPYRIGHT_LINES)
set(LF_COPYRIGHT_FIRST_YEAR "")
set(LF_COPYRIGHT_CONTINUING "")
foreach(line IN LISTS LF_COPYRIGHT_LINES)
  if(line MATCHES "^firstYear:[ ]*([0-9][0-9][0-9][0-9])[ ]*(#.*)?$")
    set(LF_COPYRIGHT_FIRST_YEAR "${CMAKE_MATCH_1}")
  elseif(line MATCHES "^continuing:[ ]*(true|false)[ ]*(#.*)?$")
    set(LF_COPYRIGHT_CONTINUING "${CMAKE_MATCH_1}")
  endif()
endforeach()
if(LF_COPYRIGHT_FIRST_YEAR STREQUAL "" OR LF_COPYRIGHT_CONTINUING STREQUAL "")
  message(FATAL_ERROR "${LF_COPYRIGHT_CONFIG}: needs firstYear (four digits) and continuing (true or false)")
endif()
string(TIMESTAMP LF_COPYRIGHT_BUILD_YEAR "%Y" UTC)
if(LF_COPYRIGHT_CONTINUING STREQUAL "true" AND LF_COPYRIGHT_BUILD_YEAR GREATER LF_COPYRIGHT_FIRST_YEAR)
  set(LF_COPYRIGHT_YEARS "${LF_COPYRIGHT_FIRST_YEAR}-${LF_COPYRIGHT_BUILD_YEAR}")
else()
  set(LF_COPYRIGHT_YEARS "${LF_COPYRIGHT_FIRST_YEAR}")
endif()
set(LF_COPYRIGHT "Copyright (C) ${LF_COPYRIGHT_YEARS} LineFM Studios")
