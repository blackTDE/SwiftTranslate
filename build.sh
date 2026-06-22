#!/bin/bash
set -e

# Create directories for the app bundle
mkdir -p build/SwiftTranslate.app/Contents/MacOS
mkdir -p build/SwiftTranslate.app/Contents/Resources

# Find all Swift source files
SWIFT_FILES=$(find Sources -name "*.swift")

if [ -z "$SWIFT_FILES" ]; then
    echo "No Swift files found under Sources/ yet. Skipping compilation."
    exit 0
fi

echo "Compiling Swift files..."
swiftc -sdk $(xcrun --show-sdk-path) \
       -target arm64-apple-macosx14.0 \
       -O \
       $SWIFT_FILES \
       -o build/SwiftTranslate.app/Contents/MacOS/SwiftTranslate

# Copy Info.plist to the bundle
cp Info.plist build/SwiftTranslate.app/Contents/Info.plist

echo "Successfully built SwiftTranslate.app at build/SwiftTranslate.app"
