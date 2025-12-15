#!/bin/bash
set -e

# =============================================================================
# Build homography_lib for iOS with embedded OpenCV (single fat library)
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
BUILD_DIR="${PROJECT_DIR}/build/ios_fat"
OUTPUT_DIR="${PROJECT_DIR}/output/ios"
OPENCV_SRC="${PROJECT_DIR}/../opencv_src/opencv"

# Check for Xcode
if ! command -v xcodebuild &> /dev/null; then
    echo "Error: Xcode command line tools not found"
    exit 1
fi

# Check OpenCV source
if [ ! -d "$OPENCV_SRC" ]; then
    echo "Error: OpenCV source not found at $OPENCV_SRC"
    exit 1
fi

# Clean previous build
rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR"
mkdir -p "$OUTPUT_DIR"

# Deployment target
IOS_DEPLOYMENT_TARGET="13.0"

# Get SDK paths
IPHONEOS_SDK=$(xcrun --sdk iphoneos --show-sdk-path)
IPHONESIMULATOR_SDK=$(xcrun --sdk iphonesimulator --show-sdk-path)

echo "Building OpenCV + homography_lib as single library"
echo "iOS SDK: $IPHONEOS_SDK"
echo "Simulator SDK: $IPHONESIMULATOR_SDK"

# =============================================================================
# Step 1: Build OpenCV static libraries
# =============================================================================

build_opencv() {
    local PLATFORM=$1
    local ARCH=$2
    local SDK=$3
    
    echo ""
    echo "=========================================="
    echo "Building OpenCV for $PLATFORM ($ARCH)..."
    echo "=========================================="
    
    local OPENCV_BUILD_DIR="${BUILD_DIR}/opencv_${PLATFORM}_${ARCH}"
    mkdir -p "$OPENCV_BUILD_DIR"
    cd "$OPENCV_BUILD_DIR"
    
    # Determine correct compiler
    local CC=$(xcrun --sdk "$SDK" --find clang)
    local CXX=$(xcrun --sdk "$SDK" --find clang++)
    
    # Size optimization flags for OpenCV (keep exceptions for OpenCV internal use)
    local SIZE_FLAGS="-Os -fvisibility=hidden -ffunction-sections -fdata-sections"
    
    cmake "$OPENCV_SRC" \
        -DCMAKE_BUILD_TYPE=MinSizeRel \
        -DCMAKE_SYSTEM_NAME=iOS \
        -DCMAKE_OSX_SYSROOT="$SDK" \
        -DCMAKE_OSX_ARCHITECTURES="$ARCH" \
        -DCMAKE_OSX_DEPLOYMENT_TARGET=${IOS_DEPLOYMENT_TARGET} \
        -DCMAKE_C_COMPILER="$CC" \
        -DCMAKE_CXX_COMPILER="$CXX" \
        -DCMAKE_C_FLAGS_MINSIZEREL="$SIZE_FLAGS -DNDEBUG" \
        -DCMAKE_CXX_FLAGS_MINSIZEREL="$SIZE_FLAGS -DNDEBUG" \
        -DBUILD_SHARED_LIBS=OFF \
        -DBUILD_LIST=core,imgcodecs,imgproc,features2d,calib3d \
        -DBUILD_DOCS=OFF \
        -DBUILD_EXAMPLES=OFF \
        -DBUILD_TESTS=OFF \
        -DBUILD_PERF_TESTS=OFF \
        -DBUILD_opencv_apps=OFF \
        -DBUILD_JAVA=OFF \
        -DBUILD_OBJC=OFF \
        -DWITH_CUDA=OFF \
        -DWITH_OPENCL=OFF \
        -DWITH_FFMPEG=OFF \
        -DWITH_GSTREAMER=OFF \
        -DWITH_PROTOBUF=OFF \
        -DWITH_QUIRC=OFF \
        -DWITH_ADE=OFF \
        -DBUILD_ZLIB=ON \
        -DBUILD_PNG=ON \
        -DBUILD_JPEG=ON \
        -DWITH_PNG=ON \
        -DWITH_JPEG=ON \
        -DWITH_TIFF=OFF \
        -DWITH_WEBP=OFF \
        -DWITH_OPENJPEG=OFF \
        -DWITH_JASPER=OFF \
        -DWITH_OPENEXR=OFF \
        -DENABLE_BITCODE=OFF \
        -DCMAKE_XCODE_ATTRIBUTE_ENABLE_BITCODE=NO
    
    cmake --build . --config MinSizeRel --parallel $(sysctl -n hw.ncpu)
}

# Build OpenCV for each platform/arch
build_opencv iphoneos arm64 "$IPHONEOS_SDK"
OPENCV_IPHONEOS_ARM64="${BUILD_DIR}/opencv_iphoneos_arm64"

build_opencv iphonesimulator arm64 "$IPHONESIMULATOR_SDK"
OPENCV_SIMULATOR_ARM64="${BUILD_DIR}/opencv_iphonesimulator_arm64"

build_opencv iphonesimulator x86_64 "$IPHONESIMULATOR_SDK"
OPENCV_SIMULATOR_X86_64="${BUILD_DIR}/opencv_iphonesimulator_x86_64"

# =============================================================================
# Step 2: Build homography_lib
# =============================================================================

build_homography() {
    local PLATFORM=$1
    local ARCH=$2
    local SDK=$3
    local OPENCV_BUILD=$4
    
    echo ""
    echo "=========================================="
    echo "Building homography_lib for $PLATFORM ($ARCH)..."
    echo "=========================================="
    
    local HOMOGRAPHY_BUILD_DIR="${BUILD_DIR}/homography_${PLATFORM}_${ARCH}"
    mkdir -p "$HOMOGRAPHY_BUILD_DIR"
    cd "$HOMOGRAPHY_BUILD_DIR"
    
    # Determine correct compiler
    local CC=$(xcrun --sdk "$SDK" --find clang)
    local CXX=$(xcrun --sdk "$SDK" --find clang++)
    
    # Size optimization flags
    local SIZE_FLAGS="-Os -fvisibility=hidden -fvisibility-inlines-hidden -fno-exceptions -fno-rtti -ffunction-sections -fdata-sections"
    
    cmake "$PROJECT_DIR" \
        -DCMAKE_BUILD_TYPE=MinSizeRel \
        -DCMAKE_SYSTEM_NAME=iOS \
        -DCMAKE_OSX_SYSROOT="$SDK" \
        -DCMAKE_OSX_ARCHITECTURES="$ARCH" \
        -DCMAKE_OSX_DEPLOYMENT_TARGET=${IOS_DEPLOYMENT_TARGET} \
        -DCMAKE_C_COMPILER="$CC" \
        -DCMAKE_CXX_COMPILER="$CXX" \
        -DCMAKE_CXX_FLAGS_MINSIZEREL="$SIZE_FLAGS -DNDEBUG" \
        -DBUILD_SHARED_LIBS=OFF \
        -DOPENCV_STATIC=ON \
        -DOpenCV_DIR="${OPENCV_BUILD}" \
        -DCMAKE_XCODE_ATTRIBUTE_ENABLE_BITCODE=NO
    
    cmake --build . --config MinSizeRel --parallel $(sysctl -n hw.ncpu)
}

build_homography iphoneos arm64 "$IPHONEOS_SDK" "$OPENCV_IPHONEOS_ARM64"
HOMOGRAPHY_IPHONEOS_ARM64="${BUILD_DIR}/homography_iphoneos_arm64"

build_homography iphonesimulator arm64 "$IPHONESIMULATOR_SDK" "$OPENCV_SIMULATOR_ARM64"
HOMOGRAPHY_SIMULATOR_ARM64="${BUILD_DIR}/homography_iphonesimulator_arm64"

build_homography iphonesimulator x86_64 "$IPHONESIMULATOR_SDK" "$OPENCV_SIMULATOR_X86_64"
HOMOGRAPHY_SIMULATOR_X86_64="${BUILD_DIR}/homography_iphonesimulator_x86_64"

# =============================================================================
# Step 3: Create fat libraries with all OpenCV dependencies
# =============================================================================

echo ""
echo "Creating combined static libraries..."

create_fat_lib() {
    local PLATFORM=$1
    local ARCH=$2
    local OPENCV_BUILD=$3
    local HOMOGRAPHY_BUILD=$4
    local OUTPUT_LIB=$5
    
    echo "Creating fat library for $PLATFORM ($ARCH)..."
    
    local TEMP_DIR="${BUILD_DIR}/fat_${PLATFORM}_${ARCH}"
    rm -rf "$TEMP_DIR"
    mkdir -p "$TEMP_DIR"
    cd "$TEMP_DIR"
    
    # Extract all OpenCV static libs
    local OPENCV_LIBS=$(find "$OPENCV_BUILD/lib" -name "*.a" 2>/dev/null || true)
    local OPENCV_3RDPARTY=$(find "$OPENCV_BUILD/3rdparty/lib" -name "*.a" 2>/dev/null || true)
    
    if [ -z "$OPENCV_LIBS" ] && [ -z "$OPENCV_3RDPARTY" ]; then
        echo "Warning: No OpenCV libraries found in $OPENCV_BUILD"
    fi
    
    # Extract objects from all libraries
    for lib in $OPENCV_LIBS $OPENCV_3RDPARTY; do
        if [ -f "$lib" ]; then
            local libname=$(basename "$lib" .a)
            mkdir -p "$TEMP_DIR/$libname"
            cd "$TEMP_DIR/$libname"
            ar -x "$lib" 2>/dev/null || true
            cd "$TEMP_DIR"
        fi
    done
    
    # Extract homography objects (could be .a or framework binary)
    local HOMOGRAPHY_LIB=$(find "$HOMOGRAPHY_BUILD" -name "libhomography.a" 2>/dev/null | head -1)
    if [ -z "$HOMOGRAPHY_LIB" ]; then
        # Try framework binary (no extension) - this is a static archive inside framework
        HOMOGRAPHY_LIB=$(find "$HOMOGRAPHY_BUILD" -path "*/homography.framework/homography" -type f 2>/dev/null | head -1)
    fi
    
    if [ -n "$HOMOGRAPHY_LIB" ] && [ -f "$HOMOGRAPHY_LIB" ]; then
        mkdir -p "$TEMP_DIR/homography_lib"
        cd "$TEMP_DIR/homography_lib"
        ar -x "$HOMOGRAPHY_LIB"
        cd "$TEMP_DIR"
        echo "Extracted homography from: $HOMOGRAPHY_LIB"
        echo "Contents: $(ls $TEMP_DIR/homography_lib/)"
    else
        echo "Warning: homography library not found in $HOMOGRAPHY_BUILD"
        echo "Searching in: $HOMOGRAPHY_BUILD"
        find "$HOMOGRAPHY_BUILD" -name "*.a" -o -name "homography" -type f 2>/dev/null
    fi
    
    # Combine all objects into single library
    local OBJ_FILES=$(find "$TEMP_DIR" -name "*.o" 2>/dev/null)
    if [ -n "$OBJ_FILES" ]; then
        find "$TEMP_DIR" -name "*.o" | xargs ar -rcs "$OUTPUT_LIB"
        
        # Strip debug symbols from static library
        strip -S "$OUTPUT_LIB" 2>/dev/null || true
        
        echo "Created: $OUTPUT_LIB ($(ls -lh "$OUTPUT_LIB" | awk '{print $5}'))"
    else
        echo "Error: No object files found to create $OUTPUT_LIB"
        return 1
    fi
}

FAT_DIR="${BUILD_DIR}/fat_libs"
mkdir -p "$FAT_DIR"

create_fat_lib iphoneos arm64 "$OPENCV_IPHONEOS_ARM64" "$HOMOGRAPHY_IPHONEOS_ARM64" "${FAT_DIR}/libhomography_iphoneos_arm64.a"
create_fat_lib iphonesimulator arm64 "$OPENCV_SIMULATOR_ARM64" "$HOMOGRAPHY_SIMULATOR_ARM64" "${FAT_DIR}/libhomography_simulator_arm64.a"
create_fat_lib iphonesimulator x86_64 "$OPENCV_SIMULATOR_X86_64" "$HOMOGRAPHY_SIMULATOR_X86_64" "${FAT_DIR}/libhomography_simulator_x86_64.a"

# =============================================================================
# Step 4: Create universal simulator library (arm64 + x86_64)
# =============================================================================

echo ""
echo "Creating universal simulator library..."

if [ -f "${FAT_DIR}/libhomography_simulator_arm64.a" ] && [ -f "${FAT_DIR}/libhomography_simulator_x86_64.a" ]; then
    lipo -create \
        "${FAT_DIR}/libhomography_simulator_arm64.a" \
        "${FAT_DIR}/libhomography_simulator_x86_64.a" \
        -output "${FAT_DIR}/libhomography_simulator.a"
    echo "Created universal simulator library"
else
    echo "Error: Cannot create universal library - source files missing"
    exit 1
fi

# =============================================================================
# Step 5: Create XCFramework
# =============================================================================

echo ""
echo "Creating XCFramework..."

XCFRAMEWORK_PATH="${OUTPUT_DIR}/homography.xcframework"
rm -rf "$XCFRAMEWORK_PATH"

# Note: xcodebuild -create-xcframework doesn't support fat libraries with multiple architectures
# We need to pass each platform separately. For simulator, we use lipo to combine arm64 + x86_64
# but xcodebuild may reject it. Try with separate architectures first.

if [ -f "${FAT_DIR}/libhomography_iphoneos_arm64.a" ] && [ -f "${FAT_DIR}/libhomography_simulator_arm64.a" ]; then
    # Try creating XCFramework with just arm64 simulator (most common for M1/M2 Macs)
    xcodebuild -create-xcframework \
        -library "${FAT_DIR}/libhomography_iphoneos_arm64.a" \
        -headers "$PROJECT_DIR/src" \
        -library "${FAT_DIR}/libhomography_simulator_arm64.a" \
        -headers "$PROJECT_DIR/src" \
        -output "$XCFRAMEWORK_PATH" || {
            echo "Warning: XCFramework creation failed, trying alternative method..."
            # Fallback: just copy the device library
            mkdir -p "$XCFRAMEWORK_PATH/ios-arm64"
            cp "${FAT_DIR}/libhomography_iphoneos_arm64.a" "$XCFRAMEWORK_PATH/ios-arm64/libhomography.a"
            cp "$PROJECT_DIR/src/homography_api.h" "$XCFRAMEWORK_PATH/ios-arm64/"
            mkdir -p "$XCFRAMEWORK_PATH/ios-arm64_x86_64-simulator"
            cp "${FAT_DIR}/libhomography_simulator_arm64.a" "$XCFRAMEWORK_PATH/ios-arm64_x86_64-simulator/libhomography.a"
            cp "$PROJECT_DIR/src/homography_api.h" "$XCFRAMEWORK_PATH/ios-arm64_x86_64-simulator/"
        }
else
    echo "Error: Cannot create XCFramework - library files missing"
    exit 1
fi

# Copy header separately
cp "$PROJECT_DIR/src/homography_api.h" "$OUTPUT_DIR/"

echo ""
echo "=========================================="
echo "iOS build complete!"
echo "Output directory: $OUTPUT_DIR"
echo ""
echo "Files:"
ls -lh "$OUTPUT_DIR"
echo ""
echo "XCFramework contents:"
find "$XCFRAMEWORK_PATH" -name "*.a" -exec ls -lh {} \;
echo ""
echo "This XCFramework is SELF-CONTAINED."
echo "It includes OpenCV statically linked."
echo "No additional dependencies required!"
echo ""
echo "Usage in Xcode:"
echo "  1. Drag homography.xcframework to your project"
echo "  2. Add to 'Frameworks, Libraries, and Embedded Content'"
echo "  3. Add linker flags: -lc++ -lz"
echo "  4. Import header: #import \"homography_api.h\""
echo "=========================================="
