#!/bin/bash
set -e

# =============================================================================
# Build homography_lib for Android
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
BUILD_DIR="${PROJECT_DIR}/build/android"
OUTPUT_DIR="${PROJECT_DIR}/output/android"
OPENCV_DIR="${PROJECT_DIR}/deps/opencv_android"

# Check for Android NDK
if [ -z "$ANDROID_NDK" ] && [ -z "$ANDROID_NDK_HOME" ]; then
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

# Check if OpenCV is built
if [ ! -d "$OPENCV_DIR" ]; then
    echo "OpenCV not found at $OPENCV_DIR"
    echo "Building OpenCV first..."
    "$SCRIPT_DIR/build_opencv_android.sh"
fi

# ABIs to build (ARM only by default, set BUILD_X86=1 for emulators)
if [ "${BUILD_X86:-0}" = "1" ]; then
    ABIS=("arm64-v8a" "armeabi-v7a" "x86_64" "x86")
else
    ABIS=("arm64-v8a" "armeabi-v7a")
fi

# Minimum API level
API_LEVEL=21

# Create output directory
mkdir -p "$OUTPUT_DIR"

# Build for each ABI
for ABI in "${ABIS[@]}"; do
    echo ""
    echo "=========================================="
    echo "Building homography_lib for Android $ABI"
    echo "=========================================="
    
    ABI_BUILD_DIR="${BUILD_DIR}/${ABI}"
    ABI_OUTPUT_DIR="${OUTPUT_DIR}/${ABI}"
    OPENCV_ABI_DIR="${OPENCV_DIR}/${ABI}"
    
    mkdir -p "$ABI_BUILD_DIR"
    mkdir -p "$ABI_OUTPUT_DIR"
    cd "$ABI_BUILD_DIR"
    
    # Find OpenCV cmake config
    OPENCV_CMAKE_DIR="${OPENCV_ABI_DIR}/sdk/native/jni"
    
    cmake "$PROJECT_DIR" \
        -DCMAKE_TOOLCHAIN_FILE="${ANDROID_NDK}/build/cmake/android.toolchain.cmake" \
        -DANDROID_ABI=${ABI} \
        -DANDROID_NATIVE_API_LEVEL=${API_LEVEL} \
        -DANDROID_STL=c++_static \
        -DCMAKE_BUILD_TYPE=MinSizeRel \
        -DBUILD_SHARED_LIBS=ON \
        -DOPENCV_STATIC=ON \
        -DOpenCV_DIR="${OPENCV_CMAKE_DIR}" \
        -DCMAKE_CXX_FLAGS_MINSIZEREL="-Os -DNDEBUG" \
        -DCMAKE_C_FLAGS_MINSIZEREL="-Os -DNDEBUG"
    
    cmake --build . --config MinSizeRel --parallel $(nproc 2>/dev/null || sysctl -n hw.ncpu)
    
    # Strip the library to remove debug symbols
    STRIP="${ANDROID_NDK}/toolchains/llvm/prebuilt/*/bin/llvm-strip"
    STRIP_BIN=$(ls $STRIP 2>/dev/null | head -1)
    if [ -n "$STRIP_BIN" ] && [ -f "$STRIP_BIN" ]; then
        echo "Stripping debug symbols..."
        "$STRIP_BIN" --strip-all libhomography.so
    fi
    
    # Copy output
    cp libhomography.so "$ABI_OUTPUT_DIR/"
    
    echo "Built: $ABI_OUTPUT_DIR/libhomography.so"
done

# Copy header
cp "$PROJECT_DIR/src/homography_api.h" "$OUTPUT_DIR/"

echo ""
echo "=========================================="
echo "Android build complete!"
echo "Output directory: $OUTPUT_DIR"
echo ""
echo "Files:"
for ABI in "${ABIS[@]}"; do
    if [ -f "$OUTPUT_DIR/$ABI/libhomography.so" ]; then
        SIZE=$(ls -lh "$OUTPUT_DIR/$ABI/libhomography.so" | awk '{print $5}')
        echo "  $ABI/libhomography.so ($SIZE)"
    fi
done
echo "  homography_api.h"
echo "=========================================="

