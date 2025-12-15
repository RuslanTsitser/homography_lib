cmake_minimum_required(VERSION 3.16)

project(homography_lib VERSION 1.0.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# Options
option(BUILD_SHARED_LIBS "Build shared library" ON)
option(OPENCV_STATIC "Link OpenCV statically" ON)

# Source files
set(SOURCES
    src/homography_api.cpp
)

set(HEADERS
    src/homography_api.h
)

# Create library
add_library(homography ${SOURCES} ${HEADERS})

# Set output name
set_target_properties(homography PROPERTIES
    OUTPUT_NAME "homography"
    PUBLIC_HEADER "src/homography_api.h"
    VERSION ${PROJECT_VERSION}
    SOVERSION 1
)

# Find OpenCV
if(OPENCV_STATIC)
    set(OpenCV_STATIC ON)
endif()

# For iOS, we need to find the framework
if(IOS)
    # iOS framework path should be set via OpenCV_DIR
    find_package(OpenCV REQUIRED COMPONENTS core imgcodecs imgproc features2d calib3d)
else()
    find_package(OpenCV REQUIRED COMPONENTS core imgcodecs imgproc features2d calib3d)
endif()

message(STATUS "OpenCV version: ${OpenCV_VERSION}")
message(STATUS "OpenCV libraries: ${OpenCV_LIBS}")
message(STATUS "OpenCV include dirs: ${OpenCV_INCLUDE_DIRS}")

# Include directories
target_include_directories(homography 
    PRIVATE 
        ${OpenCV_INCLUDE_DIRS}
    PUBLIC
        $<BUILD_INTERFACE:${CMAKE_CURRENT_SOURCE_DIR}/src>
        $<INSTALL_INTERFACE:include>
)

# Link OpenCV
target_link_libraries(homography PRIVATE ${OpenCV_LIBS})

# Platform-specific settings
if(ANDROID)
    # Android specific settings
    target_link_libraries(homography PRIVATE log)
    
    # Support Android 15 16k page size
    target_link_options(homography PRIVATE "-Wl,-z,max-page-size=16384")
    
    # Strip unused symbols and optimize for size
    target_link_options(homography PRIVATE 
        "-Wl,--gc-sections"
        "-Wl,--exclude-libs,ALL"
        "-Wl,-s"  # Strip all symbols
        "-Wl,--icf=all"  # Identical Code Folding
    )
    
    # Optimize for size
    target_compile_options(homography PRIVATE 
        -Os  # Optimize for size
        -ffunction-sections 
        -fdata-sections
        -fvisibility=hidden
        -fvisibility-inlines-hidden
        -fno-exceptions  # Disable exceptions if not needed
        -fno-rtti  # Disable RTTI if not needed
    )
    
elseif(IOS)
    # iOS specific settings
    set_target_properties(homography PROPERTIES
        FRAMEWORK TRUE
        FRAMEWORK_VERSION A
        MACOSX_FRAMEWORK_IDENTIFIER com.homography.lib
        XCODE_ATTRIBUTE_CODE_SIGN_IDENTITY ""
        XCODE_ATTRIBUTE_CODE_SIGNING_REQUIRED "NO"
    )
    
    # Export symbols for FFI - create symbols file
    file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/homography_exports.txt" 
        "_hg_find_homography\n"
        "_hg_find_homography_raw\n"
        "_hg_lib_version\n"
    )
    
    # Link with exported symbols list
    target_link_options(homography PRIVATE 
        "-Wl,-exported_symbols_list,${CMAKE_CURRENT_BINARY_DIR}/homography_exports.txt"
    )
    
    # Hide internal symbols but allow explicit exports
    target_compile_options(homography PRIVATE -fvisibility=hidden)
    
elseif(APPLE)
    # macOS
    target_compile_options(homography PRIVATE -fvisibility=hidden)
    
elseif(UNIX)
    # Linux
    target_compile_options(homography PRIVATE -fvisibility=hidden)
    target_link_options(homography PRIVATE "-Wl,--gc-sections")
endif()

# Export symbols
target_compile_definitions(homography PRIVATE HOMOGRAPHY_LIB_EXPORTS)

# Install rules
install(TARGETS homography
    EXPORT homography-targets
    LIBRARY DESTINATION lib
    ARCHIVE DESTINATION lib
    RUNTIME DESTINATION bin
    PUBLIC_HEADER DESTINATION include
    FRAMEWORK DESTINATION .
)

# Export cmake config
install(EXPORT homography-targets
    FILE homography-config.cmake
    NAMESPACE homography::
    DESTINATION lib/cmake/homography
)

