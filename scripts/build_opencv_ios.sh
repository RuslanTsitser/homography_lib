#!/bin/bash
set -e

# =============================================================================
# Build OpenCV for iOS (static framework)
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
OPENCV_SRC="${PROJECT_DIR}/../opencv_src/opencv"
BUILD_DIR="${PROJECT_DIR}/build/opencv_ios"
INSTALL_DIR="${PROJECT_DIR}/deps/opencv_ios"

# Check OpenCV source
if [ ! -d "$OPENCV_SRC" ]; then
    echo "Error: OpenCV source not found at $OPENCV_SRC"
    echo "Please clone OpenCV or set OPENCV_SRC environment variable"
    exit 1
fi

echo "OpenCV source: $OPENCV_SRC"
echo "Build directory: $BUILD_DIR"
echo "Install directory: $INSTALL_DIR"

# Check for Xcode
if ! command -v xcodebuild &> /dev/null; then
    echo "Error: Xcode command line tools not found"
    exit 1
fi

# Clean previous build
rm -rf "$BUILD_DIR"
rm -rf "$INSTALL_DIR"
mkdir -p "$BUILD_DIR"
mkdir -p "$INSTALL_DIR"

cd "$BUILD_DIR"

# Use OpenCV's iOS build script
python3 "$OPENCV_SRC/platforms/ios/build_framework.py" \
    --out "$INSTALL_DIR" \
    --iphoneos_archs arm64 \
    --iphonesimulator_archs arm64,x86_64 \
    --without objc \
    --without java \
    --without python \
    --build_only_specified_archs \
    --disable VIDEOIO \
    --disable HIGHGUI \
    --disable VIDEO \
    --disable ML \
    --disable DNN \
    --disable PHOTO \
    --disable STITCHING \
    --disable GAPI \
    --enable-nonfree \
    "$OPENCV_SRC"

echo ""
echo "=========================================="
echo "OpenCV iOS build complete!"
echo "Framework: $INSTALL_DIR/opencv2.framework"
echo "=========================================="

