# Qt Quick 模拟操作系统工程：所有核心模块和 QML 资源在此统一登记。
cmake_minimum_required(VERSION 3.16)

project(virsystem VERSION 0.1 LANGUAGES CXX)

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
    main.cpp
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
    src/core/memory/SwapManager.cpp
    src/core/memory/SwapManager.h
    src/core/filesystem/FileSystem.cpp
    src/core/filesystem/FileSystem.h
    src/core/device/DeviceManager.cpp
    src/core/device/DeviceManager.h
    src/core/process/ProcessManager.cpp
    src/core/process/ProcessManager.h
    src/core/process/Scheduler.cpp
    src/core/process/Scheduler.h
    src/core/cpu/CPU.cpp
    src/core/cpu/CPU.h
    src/qt/KernelBridge.cpp
    src/qt/KernelBridge.h
)

qt_add_qml_module(appvirsystem
    URI virsystem
    QML_FILES
        Main.qml
        FileManagerWindow.qml
        CalculatorWindow.qml
        CpuControlWindow.qml
        DiskSchedulerWindow.qml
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

install(TARGETS appvirsystem
    BUNDLE DESTINATION .
    LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)
