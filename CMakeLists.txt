# Qt Quick 模拟操作系统工程：所有核心模块和 QML 资源在此统一登记。
cmake_minimum_required(VERSION 3.16)

project(virsystem VERSION 0.1 LANGUAGES CXX)

option(VIRSYSTEM_ENABLE_QML_DEBUG "Enable Qt QML debugging and profiling support" OFF)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(QT_QML_GENERATE_QMLLS_INI ON)

find_package(Qt6 REQUIRED COMPONENTS Quick)

qt_standard_project_setup(REQUIRES 6.8)

# Content of downloaded design from Figma to Qt or similar
if (EXISTS "${CMAKE_CURRENT_LIST_DIR}/importedcontent/CMakeLists.txt")
    add_subdirectory(${CMAKE_CURRENT_LIST_DIR}/importedcontent)
endif()

qt_add_executable(appvirsystem
    src/app/main.cpp
    src/core/KernelSimulator.cpp
    src/core/KernelSimulator.h
    src/core/SystemTypes.h
    src/core/apps/ApplicationManager.cpp
    src/core/apps/ApplicationManager.h
    src/core/apps/CalculatorEngine.cpp
    src/core/apps/CalculatorEngine.h
    src/core/disk/DiskScheduler.cpp
    src/core/disk/DiskScheduler.h
    src/core/storage/DiskImage.cpp
    src/core/storage/DiskImage.h
    src/core/storage/FAT.cpp
    src/core/storage/FAT.h
    src/core/memory/MemoryManager.cpp
    src/core/memory/MemoryManager.h
    src/core/filesystem/FileSystem.cpp
    src/core/filesystem/FileSystem.h
    src/core/device/DeviceManager.cpp
    src/core/device/DeviceManager.h
    src/core/process/ProcessManager.cpp
    src/core/process/ProcessManager.h
    src/core/process/Scheduler.cpp
    src/core/process/Scheduler.h
    src/core/cpu/InstructionCodec.cpp
    src/core/cpu/InstructionCodec.h
    src/core/cpu/CPU.cpp
    src/core/cpu/CPU.h
    src/qt/KernelBridge.cpp
    src/qt/KernelBridge.h
)

set_source_files_properties(qml/virsystem/components/Theme.qml PROPERTIES
    QT_QML_SINGLETON_TYPE TRUE
    QT_RESOURCE_ALIAS Theme.qml
)
set_source_files_properties(qml/virsystem/pages/Main.qml PROPERTIES QT_RESOURCE_ALIAS Main.qml)
set_source_files_properties(qml/virsystem/pages/FileManagerWindow.qml PROPERTIES QT_RESOURCE_ALIAS FileManagerWindow.qml)
set_source_files_properties(qml/virsystem/pages/CalculatorWindow.qml PROPERTIES QT_RESOURCE_ALIAS CalculatorWindow.qml)
set_source_files_properties(qml/virsystem/pages/CpuControlWindow.qml PROPERTIES QT_RESOURCE_ALIAS CpuControlWindow.qml)
set_source_files_properties(qml/virsystem/pages/DiskSchedulerWindow.qml PROPERTIES QT_RESOURCE_ALIAS DiskSchedulerWindow.qml)
set_source_files_properties(qml/virsystem/components/AppCard.qml PROPERTIES QT_RESOURCE_ALIAS AppCard.qml)
set_source_files_properties(qml/virsystem/components/SectionHeader.qml PROPERTIES QT_RESOURCE_ALIAS SectionHeader.qml)
set_source_files_properties(qml/virsystem/components/StatTile.qml PROPERTIES QT_RESOURCE_ALIAS StatTile.qml)
set_source_files_properties(qml/virsystem/components/StatusBadge.qml PROPERTIES QT_RESOURCE_ALIAS StatusBadge.qml)
set_source_files_properties(qml/virsystem/components/ToolbarButton.qml PROPERTIES QT_RESOURCE_ALIAS ToolbarButton.qml)
set_source_files_properties(qml/virsystem/components/WindowFrame.qml PROPERTIES QT_RESOURCE_ALIAS WindowFrame.qml)
set_source_files_properties(qml/virsystem/components/AppTitleBar.qml PROPERTIES QT_RESOURCE_ALIAS AppTitleBar.qml)
set_source_files_properties(qml/virsystem/components/CaptureProbe.qml PROPERTIES QT_RESOURCE_ALIAS CaptureProbe.qml)
set_source_files_properties(qml/virsystem/legacy/Phase0Backdrop.qml PROPERTIES QT_RESOURCE_ALIAS Phase0Backdrop.qml)
set_source_files_properties(qml/virsystem/legacy/Phase0GlassSurface.qml PROPERTIES QT_RESOURCE_ALIAS Phase0GlassSurface.qml)
set_source_files_properties(qml/virsystem/components/WindowBackdrop.qml PROPERTIES QT_RESOURCE_ALIAS WindowBackdrop.qml)
set_source_files_properties(qml/virsystem/components/GlassSurface.qml PROPERTIES QT_RESOURCE_ALIAS GlassSurface.qml)

qt_add_qml_module(appvirsystem
    URI virsystem
    QML_FILES
        qml/virsystem/pages/Main.qml
        qml/virsystem/pages/FileManagerWindow.qml
        qml/virsystem/pages/CalculatorWindow.qml
        qml/virsystem/pages/CpuControlWindow.qml
        qml/virsystem/pages/DiskSchedulerWindow.qml
        qml/virsystem/components/Theme.qml
        qml/virsystem/components/AppCard.qml
        qml/virsystem/components/SectionHeader.qml
        qml/virsystem/components/StatTile.qml
        qml/virsystem/components/StatusBadge.qml
        qml/virsystem/components/ToolbarButton.qml
        qml/virsystem/components/WindowFrame.qml
        qml/virsystem/components/AppTitleBar.qml
        qml/virsystem/components/CaptureProbe.qml
        qml/virsystem/legacy/Phase0Backdrop.qml
        qml/virsystem/legacy/Phase0GlassSurface.qml
        qml/virsystem/components/WindowBackdrop.qml
        qml/virsystem/components/GlassSurface.qml
)

# Qt for iOS sets MACOSX_BUNDLE_GUI_IDENTIFIER automatically since Qt 6.1.
# If you are developing for iOS or macOS you should consider setting an
# explicit, fixed bundle identifier manually though.
set_target_properties(appvirsystem PROPERTIES
#    MACOSX_BUNDLE_GUI_IDENTIFIER com.example.appvirsystem
    MACOSX_BUNDLE_BUNDLE_VERSION ${PROJECT_VERSION}
    MACOSX_BUNDLE_SHORT_VERSION_STRING ${PROJECT_VERSION_MAJOR}.${PROJECT_VERSION_MINOR}
    MACOSX_BUNDLE TRUE
    WIN32_EXECUTABLE TRUE
)

target_link_libraries(appvirsystem
    PRIVATE Qt6::Quick
)

target_include_directories(appvirsystem PRIVATE
    ${CMAKE_CURRENT_LIST_DIR}/src
)

if (VIRSYSTEM_ENABLE_QML_DEBUG)
    target_compile_definitions(appvirsystem PRIVATE QT_QML_DEBUG)
endif()

install(TARGETS appvirsystem
    BUNDLE DESTINATION .
    LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)

include(CTest)
if (BUILD_TESTING)
    file(MAKE_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/lab6-test-data")
    add_test(NAME lab6_smoke COMMAND appvirsystem --smoke-test)
    set_tests_properties(lab6_smoke PROPERTIES
        WORKING_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/lab6-test-data"
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen")
    if (WIN32)
        # CTest 3.22+ 支持向现有 PATH 注入 Qt 的运行时。
        if (CMAKE_VERSION VERSION_GREATER_EQUAL 3.22)
            set_property(TEST lab6_smoke PROPERTY ENVIRONMENT_MODIFICATION
                "PATH=path_list_prepend:$<TARGET_FILE_DIR:Qt6::Core>")
        endif()
    endif()
endif()
