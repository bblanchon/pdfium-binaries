#!/bin/bash -eux

PATH_FILE=${GITHUB_PATH:-$PWD/.path}
TARGET_OS=${PDFium_TARGET_OS:?}
TARGET_ENVIRONMENT=${PDFium_TARGET_ENVIRONMENT:-}
TARGET_CPU=${PDFium_TARGET_CPU:?}
HOST_CPU=${PDFium_HOST_CPU:-x64}
MUSL_URL=${MUSL_URL:-https://musl.cc}
ENABLE_V8=${PDFium_ENABLE_V8:-false}

DepotTools_URL='https://chromium.googlesource.com/chromium/tools/depot_tools.git'
DepotTools_DIR="$PWD/depot_tools"
WindowsSDK_VERSION='10.0.28000.0'
WindowsSDK_URL='https://go.microsoft.com/fwlink/?linkid=2370315'
WindowsSDK_DIR="/c/Program Files (x86)/Windows Kits/10/bin/$WindowsSDK_VERSION"

# Download depot_tools if not exists in this location
if [ ! -d "$DepotTools_DIR" ]; then
  git clone "$DepotTools_URL" "$DepotTools_DIR"
fi

echo "$DepotTools_DIR" >> "$PATH_FILE"

case "$TARGET_OS" in
  android)
    sudo apt-get update
    sudo apt-get install -y unzip

    # pdfium installs its version of the NDK, but we need one for compiling the example
    ANDROID_NDK_VERSION="r25c"
    ANDROID_NDK_FOLDER="android-ndk-$ANDROID_NDK_VERSION"
    ANDROID_NDK_ZIP="android-ndk-$ANDROID_NDK_VERSION-linux.zip"
    if [ ! -d "$ANDROID_NDK_FOLDER" ];
    then
      [ -f "$ANDROID_NDK_ZIP" ] || curl -Os "https://dl.google.com/android/repository/$ANDROID_NDK_ZIP"
      unzip -o -q "$ANDROID_NDK_ZIP"
      rm -f "$ANDROID_NDK_ZIP"
    fi
    echo "$PWD/$ANDROID_NDK_FOLDER/toolchains/llvm/prebuilt/linux-x86_64/bin" >> "$PATH_FILE"
    ;;

  linux)
    sudo apt-get update
    sudo apt-get install -y cmake pkg-config

    if [ "$TARGET_ENVIRONMENT" == "musl" ]; then

      case "$TARGET_CPU" in
        x86)
          MUSL_VERSION="i686-linux-musl-cross"
          PACKAGES="g++ g++-multilib"
          ;;

        x64)
          MUSL_VERSION="x86_64-linux-musl-cross"
          PACKAGES="g++"
          ;;

        arm)
          MUSL_VERSION="arm-linux-musleabihf-cross"
          PACKAGES="g++"
          ;;

        arm64)
          MUSL_VERSION="aarch64-linux-musl-cross"
          PACKAGES="g++"
          ;;
      esac

      MUSL_DIR="musl/$TARGET_CPU"
      if [[ ! -d "$MUSL_DIR" ]]; then
        MUSL_TARBALL="/tmp/$MUSL_VERSION.tgz"
        wget -q "$MUSL_URL/$MUSL_VERSION.tgz" -O "$MUSL_TARBALL"
        tar xzf "$MUSL_TARBALL" --transform "s,$MUSL_VERSION/,$MUSL_DIR/,"
        rm "$MUSL_TARBALL"
      fi
      echo "$PWD/$MUSL_DIR/bin" >> "$PATH_FILE"

      sudo apt-get install -y $PACKAGES

    else # i.e. not musl

      case "$TARGET_CPU" in
        arm)
          sudo apt-get install -y libc6-i386 gcc-10-multilib g++-10-arm-linux-gnueabihf gcc-10-arm-linux-gnueabihf
          ;;

        arm64)
          sudo apt-get install -y libc6-i386 gcc-10-multilib g++-10-aarch64-linux-gnu gcc-10-aarch64-linux-gnu
          ;;

        mipsel)
          sudo apt-get install -y gcc-11-multilib g++-11-mipsel-linux-gnu gcc-11-mipsel-linux-gnu
          sudo update-alternatives --install /usr/bin/mipsel-linux-gnu-gcc mipsel-linux-gnu-gcc /usr/bin/mipsel-linux-gnu-gcc-11 100
          sudo update-alternatives --install /usr/bin/mipsel-linux-gnu-g++ mipsel-linux-gnu-g++ /usr/bin/mipsel-linux-gnu-g++-11 100
          sudo update-alternatives --set mipsel-linux-gnu-gcc /usr/bin/mipsel-linux-gnu-gcc-11
          sudo update-alternatives --set mipsel-linux-gnu-g++ /usr/bin/mipsel-linux-gnu-g++-11
          ;;

        mips64el)
          sudo apt-get install -y gcc-11-multilib g++-11-mips64el-linux-gnuabi64 gcc-11-mips64el-linux-gnuabi64
          sudo update-alternatives --install /usr/bin/mips64el-linux-gnuabi64-gcc mips64el-linux-gnuabi64-gcc /usr/bin/mips64el-linux-gnuabi64-gcc-11 100
          sudo update-alternatives --install /usr/bin/mips64el-linux-gnuabi64-g++ mips64el-linux-gnuabi64-g++ /usr/bin/mips64el-linux-gnuabi64-g++-11 100
          sudo update-alternatives --set mips64el-linux-gnuabi64-gcc /usr/bin/mips64el-linux-gnuabi64-gcc-11
          sudo update-alternatives --set mips64el-linux-gnuabi64-g++ /usr/bin/mips64el-linux-gnuabi64-g++-11
          ;;

        ppc64)
          sudo apt-get install -y gcc-11-multilib g++-11-powerpc64le-linux-gnu gcc-11-powerpc64le-linux-gnu
          sudo update-alternatives --install /usr/bin/powerpc64le-linux-gnu-gcc powerpc64le-linux-gnu-gcc /usr/bin/powerpc64le-linux-gnu-gcc-11 100
          sudo update-alternatives --install /usr/bin/powerpc64le-linux-gnu-g++ powerpc64le-linux-gnu-g++ /usr/bin/powerpc64le-linux-gnu-g++-11 100
          sudo update-alternatives --set powerpc64le-linux-gnu-gcc /usr/bin/powerpc64le-linux-gnu-gcc-11
          sudo update-alternatives --set powerpc64le-linux-gnu-g++ /usr/bin/powerpc64le-linux-gnu-g++-11
          ;;

        x86)
          sudo apt-get install -y g++-multilib
          ;;

        x64)
          sudo apt-get install -y g++
          ;;
      esac

    fi
    ;;

  win)
    if [[ ! -d "$WindowsSDK_DIR/$TARGET_CPU" || ! -d "$WindowsSDK_DIR/$HOST_CPU" ]]; then
      WindowsSDK_INSTALLER="$TEMP/winsdksetup.exe"

      curl -sL -o "$WindowsSDK_INSTALLER" "$WindowsSDK_URL"

      MSYS2_ARG_CONV_EXCL="*" "$WindowsSDK_INSTALLER" \
        /features \
        "OptionId.DesktopCPP$TARGET_CPU" \
        "OptionId.DesktopCPP$HOST_CPU" \
        /ceip off \
        /quiet \
        /norestart
    fi

    echo "$WindowsSDK_DIR/$HOST_CPU" >> "$PATH_FILE"
    ;;

  mac|ios)
    # Pins the Xcode version bundled on the macos-15 GitHub Actions runner.
    # A local machine won't have that exact versioned copy, so fall back to
    # whatever Xcode is already selected rather than failing outright.
    XCODE_PATH="/Applications/Xcode_26.0.app"
    if [ -d "$XCODE_PATH" ]; then
      sudo xcode-select -s "$XCODE_PATH"
    else
      echo "Warning: $XCODE_PATH not found; using the currently selected Xcode ($(xcode-select -p))." >&2
    fi
    ;;

  emscripten)
    if [ "$ENABLE_V8" == "true" ]; then
      sudo apt-get update
      # We need to install the snapshot toolchain for x86
      sudo apt-get install -y g++-multilib
    fi
esac
