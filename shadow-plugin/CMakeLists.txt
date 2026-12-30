# The shadow of the flyout and the OSD: a QML module with one type,
# WindowShadow. The only C++ in the project (docs/DESIGN.md §1). Built and
# installed by scripts/install-shadow-plugin.sh and by the AUR package.
cmake_minimum_required(VERSION 3.22)
project(devialet-window-shadow LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE Release)
endif()

find_package(Qt6 6.6 REQUIRED COMPONENTS Quick)
find_package(KF6WindowSystem REQUIRED)
qt_policy(SET QTP0001 NEW)

set(MODULE_DIR com/ekmanch/devialetremote)
qt_add_qml_module(devialetwindowshadow
    URI com.ekmanch.devialetremote
    VERSION 1.0
    PLUGIN_TARGET devialetwindowshadow
    OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/qml/${MODULE_DIR}
    SOURCES windowshadow.h windowshadow.cpp
)
target_link_libraries(devialetwindowshadow PRIVATE Qt6::Quick KF6::WindowSystem)
set_target_properties(devialetwindowshadow PROPERTIES INSTALL_RPATH "")

# Qt's own QML folder: the only one plasmashell searches without an
# environment variable.
set(MODULE_DEST ${QT6_INSTALL_PREFIX}/${QT6_INSTALL_QML}/${MODULE_DIR})
install(TARGETS devialetwindowshadow LIBRARY DESTINATION ${MODULE_DEST})
install(DIRECTORY ${CMAKE_BINARY_DIR}/qml/${MODULE_DIR}/ DESTINATION ${MODULE_DEST}
    FILES_MATCHING PATTERN qmldir PATTERN "*.qmltypes")
