#!/bin/bash
set -e

# =============================================================================
# Build homography_lib for iOS (XCFramework)
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
BUILD_DIR="${PROJECT_DIR}/build/ios"
OUTPUT_DIR="${PROJECT_DIR}/output/ios"
OPENCV_DIR="${PROJECT_DIR}/deps/opencv_ios"
OPENCV_FRAMEWORK="${OPENCV_DIR}/opencv2.framework"

# Check for Xcode
if ! command -v xcodebuild &> /dev/null; then
    echo "Error: Xcode command line tools not found"
    exit 1
fi

# Check if OpenCV is built
if [ ! -d "$OPENCV_FRAMEWORK" ]; then
    echo "OpenCV framework not found at $OPENCV_FRAMEWORK"
    echo "Building OpenCV first..."
    "$SCRIPT_DIR/build_opencv_ios.sh"
fi

# Clean previous build
rm -rf "$BUILD_DIR"
rm -rf "$OUTPUT_DIR"
mkdir -p "$BUILD_DIR"
mkdir -p "$OUTPUT_DIR"

# Deployment target
IOS_DEPLOYMENT_TARGET="13.0"

# Get SDK paths
IPHONEOS_SDK=$(xcrun --sdk iphoneos --show-sdk-path)
IPHONESIMULATOR_SDK=$(xcrun --sdk iphonesimulator --show-sdk-path)

echo "iOS SDK: $IPHONEOS_SDK"
echo "Simulator SDK: $IPHONESIMULATOR_SDK"
echo "OpenCV Framework: $OPENCV_FRAMEWORK"

# Common CMake options
CMAKE_COMMON_OPTIONS=(
    -DCMAKE_BUILD_TYPE=Release
    -DBUILD_SHARED_LIBS=OFF
    -DOPENCV_STATIC=ON
    -DOpenCV_DIR="${OPENCV_FRAMEWORK}"
    -DCMAKE_SYSTEM_NAME=iOS
    -DCMAKE_OSX_DEPLOYMENT_TARGET=${IOS_DEPLOYMENT_TARGET}
    -DCMAKE_XCODE_ATTRIBUTE_ONLY_ACTIVE_ARCH=NO
)

# =============================================================================
# Build for iOS Device (arm64)
# =============================================================================
echo ""
echo "=========================================="
echo "Building for iOS Device (arm64)"
echo "=========================================="

IPHONEOS_BUILD_DIR="${BUILD_DIR}/iphoneos"
mkdir -p "$IPHONEOS_BUILD_DIR"
cd "$IPHONEOS_BUILD_DIR"

cmake "$PROJECT_DIR" \
    "${CMAKE_COMMON_OPTIONS[@]}" \
    -DCMAKE_OSX_SYSROOT="${IPHONEOS_SDK}" \
    -DCMAKE_OSX_ARCHITECTURES="arm64" \
    -DIOS=ON \
    -G Xcode

cmake --build . --config Release -- -sdk iphoneos

# =============================================================================
# Build for iOS Simulator (arm64 + x86_64)
# =============================================================================
echo ""
echo "=========================================="
echo "Building for iOS Simulator (arm64, x86_64)"
echo "=========================================="

IPHONESIMULATOR_BUILD_DIR="${BUILD_DIR}/iphonesimulator"
mkdir -p "$IPHONESIMULATOR_BUILD_DIR"
cd "$IPHONESIMULATOR_BUILD_DIR"

cmake "$PROJECT_DIR" \
    "${CMAKE_COMMON_OPTIONS[@]}" \
    -DCMAKE_OSX_SYSROOT="${IPHONESIMULATOR_SDK}" \
    -DCMAKE_OSX_ARCHITECTURES="arm64;x86_64" \
    -DIOS=ON \
    -G Xcode

cmake --build . --config Release -- -sdk iphonesimulator

# =============================================================================
# Create XCFramework
# =============================================================================
echo ""
echo "=========================================="
echo "Creating XCFramework"
echo "=========================================="

# Find built libraries
IPHONEOS_LIB="${IPHONEOS_BUILD_DIR}/Release-iphoneos/libhomography.a"
IPHONESIMULATOR_LIB="${IPHONESIMULATOR_BUILD_DIR}/Release-iphonesimulator/libhomography.a"

if [ ! -f "$IPHONEOS_LIB" ]; then
    # Try alternative path
    IPHONEOS_LIB=$(find "$IPHONEOS_BUILD_DIR" -name "libhomography.a" -path "*iphoneos*" | head -1)
fi

if [ ! -f "$IPHONESIMULATOR_LIB" ]; then
    IPHONESIMULATOR_LIB=$(find "$IPHONESIMULATOR_BUILD_DIR" -name "libhomography.a" -path "*iphonesimulator*" | head -1)
fi

echo "Device library: $IPHONEOS_LIB"
echo "Simulator library: $IPHONESIMULATOR_LIB"

# Create XCFramework
XCFRAMEWORK_PATH="${OUTPUT_DIR}/homography.xcframework"

xcodebuild -create-xcframework \
    -library "$IPHONEOS_LIB" \
    -headers "$PROJECT_DIR/src" \
    -library "$IPHONESIMULATOR_LIB" \
    -headers "$PROJECT_DIR/src" \
    -output "$XCFRAMEWORK_PATH"

# Also copy header separately
cp "$PROJECT_DIR/src/homography_api.h" "$OUTPUT_DIR/"

# Copy OpenCV framework for reference
cp -R "$OPENCV_FRAMEWORK" "$OUTPUT_DIR/"

echo ""
echo "=========================================="
echo "iOS build complete!"
echo "Output directory: $OUTPUT_DIR"
echo ""
echo "Files:"
echo "  homography.xcframework/"
echo "  homography_api.h"
echo "  opencv2.framework/ (dependency)"
echo ""
echo "Usage in Xcode:"
echo "  1. Drag homography.xcframework to your project"
echo "  2. Drag opencv2.framework to your project"
echo "  3. Add to 'Frameworks, Libraries, and Embedded Content'"
echo "  4. Import header: #import \"homography_api.h\""
echo "=========================================="

