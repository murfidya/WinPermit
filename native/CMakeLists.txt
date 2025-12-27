cmake_minimum_required(VERSION 3.20)
project(winpermit_core C)

set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)

# Windows-specific settings
add_definitions(-DWINPERMIT_EXPORTS)
add_definitions(-DUNICODE -D_UNICODE)
add_definitions(-D_CRT_SECURE_NO_WARNINGS)

# Source files
set(SOURCES
    src/winpermit_core.c
    src/snapshot_manager.c
)

# Create shared library (DLL)
add_library(winpermit_core SHARED ${SOURCES})

# Include directories
target_include_directories(winpermit_core PUBLIC
    ${CMAKE_CURRENT_SOURCE_DIR}/include
)

# Link Windows libraries
target_link_libraries(winpermit_core
    advapi32
    ole32
    shell32
    bcrypt
)

# Set output properties
set_target_properties(winpermit_core PROPERTIES
    OUTPUT_NAME "winpermit_core"
    PREFIX ""
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_SOURCE_DIR}/../build/windows/x64/runner/Release"
    RUNTIME_OUTPUT_DIRECTORY_DEBUG "${CMAKE_SOURCE_DIR}/../build/windows/x64/runner/Debug"
    RUNTIME_OUTPUT_DIRECTORY_RELEASE "${CMAKE_SOURCE_DIR}/../build/windows/x64/runner/Release"
)

# Copy DLL to Flutter windows directory for development
add_custom_command(TARGET winpermit_core POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E copy_if_different
        $<TARGET_FILE:winpermit_core>
        "${CMAKE_SOURCE_DIR}/../windows/runner"
)

# Installation
install(TARGETS winpermit_core
    RUNTIME DESTINATION bin
    LIBRARY DESTINATION lib
)

install(FILES include/winpermit_core.h
    DESTINATION include
)
