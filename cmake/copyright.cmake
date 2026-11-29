# Single source for the copyright line of every native build (Windows app,
# installer UI, setup engine). The first year is fixed, the last one is the
# build year. string(TIMESTAMP) honours SOURCE_DATE_EPOCH, so reproducible
# builds stay reproducible.
#
# The first year lives only in cmake/copyright-first-year.txt; the web build
# (tool/web_postbuild.dart) and macOS (tool/copyright_xcconfig.dart) read the
# same file. tool/check_copyright.py keeps every place on that source.
#
# Sets LF_COPYRIGHT, for example "Copyright (C) 2026-2027 LineFM Studios".
set(LF_COPYRIGHT_FIRST_YEAR_FILE "${CMAKE_CURRENT_LIST_DIR}/copyright-first-year.txt")
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${LF_COPYRIGHT_FIRST_YEAR_FILE}")
file(READ "${LF_COPYRIGHT_FIRST_YEAR_FILE}" LF_COPYRIGHT_FIRST_YEAR)
string(STRIP "${LF_COPYRIGHT_FIRST_YEAR}" LF_COPYRIGHT_FIRST_YEAR)
string(TIMESTAMP LF_COPYRIGHT_BUILD_YEAR "%Y" UTC)
if(LF_COPYRIGHT_BUILD_YEAR GREATER LF_COPYRIGHT_FIRST_YEAR)
  set(LF_COPYRIGHT_YEARS "${LF_COPYRIGHT_FIRST_YEAR}-${LF_COPYRIGHT_BUILD_YEAR}")
else()
  set(LF_COPYRIGHT_YEARS "${LF_COPYRIGHT_FIRST_YEAR}")
endif()
set(LF_COPYRIGHT "Copyright (C) ${LF_COPYRIGHT_YEARS} LineFM Studios")
