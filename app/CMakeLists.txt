cmake_minimum_required(VERSION 3.22)
project(omadots VERSION 2.0.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Quick QuickControls2 Network Svg)
find_package(Qt6 QUIET COMPONENTS Test)

qt_standard_project_setup(REQUIRES 6.5)
if(COMMAND qt_policy)
    qt_policy(SET QTP0004 NEW)
endif()

add_library(omadots_core STATIC
    src/ThemeController.h
    src/ThemeController.cpp
    src/EngineClient.h
    src/EngineClient.cpp
    src/AgentClient.h
    src/AgentClient.cpp
    src/CommandRunner.h
    src/CommandRunner.cpp
    src/SingleInstance.h
    src/SingleInstance.cpp
)

target_include_directories(omadots_core PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/src)
target_compile_definitions(omadots_core PUBLIC
    OMADOTS_VERSION="${PROJECT_VERSION}"
    OMADOTS_SOURCE_DIR="${CMAKE_CURRENT_SOURCE_DIR}/.."
)
target_link_libraries(omadots_core PUBLIC
    Qt6::Core
    Qt6::Gui
    Qt6::Quick
    Qt6::QuickControls2
    Qt6::Network
    Qt6::Svg
)

qt_add_executable(omadots
    src/main.cpp
)

qt_add_qml_module(omadots
    URI Omadots
    VERSION 2.0
    QML_FILES
        qml/Main.qml
        qml/components/AppBrandIcon.qml
        qml/components/AppValueSlider.qml
        qml/components/AppChoiceField.qml
        qml/components/AppSettingRow.qml
        qml/components/CommandPalette.qml
        qml/components/AgentPanel.qml
        qml/views/OverviewView.qml
        qml/views/SettingsView.qml
        qml/views/UpdatesView.qml
        qml/views/DiscoverView.qml
        qml/views/BundlesView.qml
    RESOURCES
        ../assets/brand/logo-mark.svg
        ../assets/brand/app-icon.png
)

target_link_libraries(omadots PRIVATE omadots_core)

if(Qt6Test_FOUND)
    enable_testing()
    add_executable(omadots_app_tests
        ../tests/app/test_app_core.cpp
    )
    target_link_libraries(omadots_app_tests PRIVATE omadots_core Qt6::Test)
    add_test(NAME omadots_app_tests COMMAND omadots_app_tests)
endif()
