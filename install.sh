#!/bin/bash
set -e

APP_NAME="SwiftTranslate"
APP_BUNDLE="${APP_NAME}.app"
BUILD_PATH="build/${APP_BUNDLE}"
INSTALL_DIR="/Applications"
INSTALL_PATH="${INSTALL_DIR}/${APP_BUNDLE}"

echo "=== Starting SwiftTranslate Installer/Updater ==="

# 1. Terminate running instances of the app if any
if pgrep -x "$APP_NAME" > /dev/null; then
    echo "Found running instance of $APP_NAME. Stopping it..."
    killall "$APP_NAME" || true
    sleep 1
fi

# 2. Compile and build the latest code
echo "Building the application..."
if [ -f "./build.sh" ]; then
    ./build.sh
else
    echo "Error: build.sh not found in the current directory."
    exit 1
fi

# Double check build product exists
if [ ! -d "$BUILD_PATH" ]; then
    echo "Error: Build succeeded but build product was not found at $BUILD_PATH."
    exit 1
fi

# 3. Install/Update the app bundle in /Applications
echo "Installing to $INSTALL_PATH..."
# Remove old version if it exists
if [ -d "$INSTALL_PATH" ]; then
    rm -rf "$INSTALL_PATH"
fi

# Copy new version
cp -R "$BUILD_PATH" "$INSTALL_DIR/"

echo "Installed successfully at $INSTALL_PATH."

# 4. Start the application
echo "Starting $APP_NAME..."
open "$INSTALL_PATH"

echo "=== Installation/Update Complete! ==="
