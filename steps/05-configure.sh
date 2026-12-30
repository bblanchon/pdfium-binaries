#!/bin/bash -eux

OS=${PDFium_TARGET_OS:?}
SOURCE=${PDFium_SOURCE_DIR:-pdfium}
BUILD=${PDFium_BUILD_DIR:-$SOURCE/out}
TARGET_CPU=${PDFium_TARGET_CPU:?}
TARGET_ENVIRONMENT=${PDFium_TARGET_ENVIRONMENT:-}
ENABLE_V8=${PDFium_ENABLE_V8:-false}
IS_DEBUG=${PDFium_IS_DEBUG:-false}
BUILD_TYPE=${PDFium_BUILD_TYPE:-shared}

mkdir -p "$BUILD"

(
  echo "is_debug = $IS_DEBUG"
  echo "pdf_is_standalone = true"
  echo "pdf_use_partition_alloc = false"
  if [ "$TARGET_CPU" == "wasm-standalone" ]; then
    echo "target_cpu = \"wasm\""
    echo "wasm_standalone = true"
    echo "zlib_wasm_simd = true"
    echo "jpeg_wasm_simd = true"
  else
    echo "target_cpu = \"$TARGET_CPU\""
  fi
  echo "target_os = \"$OS\""
  # build/gn_logs.gni imports //build/config/mac/mac_sdk.gni whenever
  # host_os == "mac", regardless of target_os; build_overrides/build.gni
  # only derives use_system_xcode for target_os "mac"/"ios", leaving it at
  # its "" default otherwise, which mac_sdk.gni's `!use_system_xcode` then
  # fails on. Only matters when building a non-mac/ios target on a Mac host.
  if [ "$OS" != "mac" ] && [ "$OS" != "ios" ]; then
    echo "use_system_xcode = true"
  fi
  echo "pdf_enable_v8 = $ENABLE_V8"
  echo "pdf_enable_xfa = $ENABLE_V8"
  echo "treat_warnings_as_errors = false"
  echo "is_component_build = false"
  echo "enable_rust = true"

  if [ "$ENABLE_V8" == "true" ]; then
    echo "v8_use_external_startup_data = false"
    echo "v8_enable_i18n_support = false"
  fi

  if [ "$BUILD_TYPE" == "static" ]; then
    echo "pdf_is_complete_lib = true"

    # Chromium's bundled libc++ is only a dependency of executables, shared
    # libraries and loadable modules (see //build/config/BUILDCONFIG.gn), never
    # of a static_library, so its compiled objects don't make it into
    # libpdfium.a. Its symbols also carry the __Cr ABI namespace, which no
    # platform C++ library provides, so the consumer's link fails on undefined
    # std::__Cr::ios_base as soon as pdfium's FDF code is pulled in.
    echo "use_custom_libcxx = false"

    if [ "$OS-$TARGET_CPU" == "linux-arm64" ]; then
      echo "use_lld = false"
    fi
  fi

  case "$OS" in
    android)
      echo "clang_use_chrome_plugins = false"
      echo "default_min_sdk_version = 23"
      echo "use_mold = false"
      ;;
    ios)
      [ -n "$TARGET_ENVIRONMENT" ] && echo "target_environment = \"$TARGET_ENVIRONMENT\""
      if [ "$ENABLE_V8" == "true" ]; then
        echo 'ios_deployment_target = "17.4"'
        case "$TARGET_CPU" in
            arm64)
                echo 'arm_control_flow_integrity = "none"'
                ;;
            x64)
                echo 'v8_enable_builtins_optimization = true'
                ;;
        esac
      else
        echo 'ios_deployment_target = "17.0"'
      fi
      echo "ios_enable_code_signing = false"
      echo "use_blink = true"
      echo "clang_use_chrome_plugins = false"
      ;;
    linux)
      echo "clang_use_chrome_plugins = false"
      # AOTW, //build/config/sysroot.gni lacks handling of ppc64, so we manually set the sysroot to ensure working builds with proper glibc requirement
      if [ "$TARGET_CPU" == "ppc64" ]; then
        echo "use_sysroot = true"
        echo "sysroot = \"//build/linux/debian_bullseye_ppc64el-sysroot\""
      fi
      ;;
    mac)
      echo "clang_use_chrome_plugins = false"
      ;;
    emscripten)
      echo 'pdf_is_complete_lib = true'
      echo 'is_clang = false'
      echo 'use_custom_libcxx = false'
      echo 'pdf_use_libyuv = false'
      if [ "$ENABLE_V8" == "true" ]; then
        # Set a toolchain with the same bitness as the target CPU
        echo "v8_snapshot_toolchain = \"//build/toolchain/linux:x86\""
        # Don't try to build libc++ because it requires GCC 14+
        echo 'use_custom_libcxx_for_host = false'
      fi
      ;;
  esac

  case "$TARGET_ENVIRONMENT" in
    musl)
      echo 'is_musl = true'
      echo 'is_clang = false'
      echo 'use_custom_libcxx = false'
      echo 'use_custom_libcxx_for_host = false'
      echo 'use_glib = false'
      # Use the musl toolchain's headers instead of the glibc sysroot.
      echo 'use_sysroot = false'

      if [ "$TARGET_CPU" == "arm64" ]; then
        echo 'libyuv_use_neon = false'
        echo 'libyuv_use_sme = false'
      fi

      [ "$ENABLE_V8" == "true" ] && case "$TARGET_CPU" in
        arm)
            echo "v8_snapshot_toolchain = \"//build/toolchain/linux:clang_x86_v8_arm\""
            ;;
        arm64)
            echo "v8_snapshot_toolchain = \"//build/toolchain/linux:clang_x64_v8_arm64\""
            ;;
        *)
            echo "v8_snapshot_toolchain = \"//build/toolchain/linux:$TARGET_CPU\""
            ;;
      esac
      ;;
  esac

) | sort > "$BUILD/args.gn"

# Generate Ninja files
pushd "$SOURCE"
gn gen "$BUILD"
popd
