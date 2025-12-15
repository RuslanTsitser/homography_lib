#!/bin/bash
set -e

# =============================================================================
# Build OpenCV for Android (static libraries)
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
OPENCV_SRC="${PROJECT_DIR}/../opencv_src/opencv"
BUILD_DIR="${PROJECT_DIR}/build/opencv_android"
INSTALL_DIR="${PROJECT_DIR}/deps/opencv_android"

# Check for Android NDK
if [ -z "$ANDROID_NDK" ] && [ -z "$ANDROID_NDK_HOME" ]; then
    # Try common locations
    if [ -d "$HOME/Library/Android/sdk/ndk" ]; then
        ANDROID_NDK=$(ls -d "$HOME/Library/Android/sdk/ndk"/*/ 2>/dev/null | head -1)
    elif [ -d "/usr/local/android-ndk" ]; then
        ANDROID_NDK="/usr/local/android-ndk"
    fi
fi

ANDROID_NDK="${ANDROID_NDK:-$ANDROID_NDK_HOME}"

if [ -z "$ANDROID_NDK" ] || [ ! -d "$ANDROID_NDK" ]; then
    echo "Error: Android NDK not found. Set ANDROID_NDK or ANDROID_NDK_HOME environment variable."
    exit 1
fi

echo "Using Android NDK: $ANDROID_NDK"

# Check OpenCV source
if [ ! -d "$OPENCV_SRC" ]; then
    echo "Error: OpenCV source not found at $OPENCV_SRC"
    echo "Please clone OpenCV or set OPENCV_SRC environment variable"
    exit 1
fi

# ABIs to build (ARM only for real devices, x86 for emulators - optional)
# Set BUILD_X86=1 to include x86/x86_64 for emulators
if [ "${BUILD_X86:-0}" = "1" ]; then
    ABIS=("arm64-v8a" "armeabi-v7a" "x86_64" "x86")
else
    ABIS=("arm64-v8a" "armeabi-v7a")
fi

# Minimum API level
API_LEVEL=21

# Common CMake options for minimal OpenCV build
CMAKE_COMMON_OPTIONS=(
    -DCMAKE_TOOLCHAIN_FILE="${ANDROID_NDK}/build/cmake/android.toolchain.cmake"
    -DANDROID_NATIVE_API_LEVEL=${API_LEVEL}
    -DANDROID_STL=c++_static
    -DCMAKE_BUILD_TYPE=Release
    
    # Build static libraries
    -DBUILD_SHARED_LIBS=OFF
    
    # Only build required modules (no gapi - requires ade)
    -DBUILD_LIST=core,imgcodecs,imgproc,features2d,calib3d
    -DWITH_ADE=OFF
    
    # Disable unnecessary features
    -DBUILD_ANDROID_EXAMPLES=OFF
    -DBUILD_ANDROID_PROJECTS=OFF
    -DBUILD_DOCS=OFF
    -DBUILD_EXAMPLES=OFF
    -DBUILD_JAVA=OFF
    -DBUILD_PERF_TESTS=OFF
    -DBUILD_TESTS=OFF
    -DBUILD_opencv_apps=OFF
    -DBUILD_opencv_python2=OFF
    -DBUILD_opencv_python3=OFF
    
    # Disable GUI and video
    -DWITH_GTK=OFF
    -DWITH_QT=OFF
    -DWITH_FFMPEG=OFF
    -DWITH_GSTREAMER=OFF
    -DWITH_V4L=OFF
    
    # Disable heavy dependencies
    -DWITH_CUDA=OFF
    -DWITH_OPENCL=OFF
    -DWITH_OPENGL=OFF
    -DWITH_OPENVINO=OFF
    -DWITH_PROTOBUF=OFF
    -DWITH_QUIRC=OFF
    
    # Disable IPP (causes issues on x86 cross-compile from ARM Mac)
    -DWITH_IPP=OFF
    
    # Enable optimizations
    -DWITH_CPUFEATURES=ON
    -DENABLE_NEON=ON
    
    # Image codecs (built-in)
    -DBUILD_ZLIB=ON
    -DBUILD_PNG=ON
    -DBUILD_JPEG=ON
    -DWITH_PNG=ON
    -DWITH_JPEG=ON
    -DWITH_TIFF=OFF
    -DWITH_WEBP=OFF
    -DWITH_OPENJPEG=OFF
    -DWITH_JASPER=OFF
    -DWITH_OPENEXR=OFF
)

# Build for each ABI
for ABI in "${ABIS[@]}"; do
    echo ""
    echo "=========================================="
    echo "Building OpenCV for Android $ABI"
    echo "=========================================="
    
    ABI_BUILD_DIR="${BUILD_DIR}/${ABI}"
    ABI_INSTALL_DIR="${INSTALL_DIR}/${ABI}"
    
    mkdir -p "$ABI_BUILD_DIR"
    cd "$ABI_BUILD_DIR"
    
    cmake "$OPENCV_SRC" \
        "${CMAKE_COMMON_OPTIONS[@]}" \
        -DANDROID_ABI=${ABI} \
        -DCMAKE_INSTALL_PREFIX="${ABI_INSTALL_DIR}"
    
    cmake --build . --config Release --parallel $(nproc 2>/dev/null || sysctl -n hw.ncpu)
    cmake --install . --config Release
    
    echo "OpenCV for $ABI installed to: $ABI_INSTALL_DIR"
done

echo ""
echo "=========================================="
echo "OpenCV Android build complete!"
echo "Libraries installed to: $INSTALL_DIR"
echo "=========================================="

