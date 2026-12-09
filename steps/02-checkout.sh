#!/bin/bash -eux

PDFium_URL='https://pdfium.googlesource.com/pdfium.git'
TARGET_OS=${PDFium_TARGET_OS:?}
ENABLE_V8=${PDFium_ENABLE_V8:-false}

CONFIG_ARGS=()
if [ "$ENABLE_V8" == "false" ]; then
  CONFIG_ARGS+=(
     --custom-var "checkout_configuration=minimal"
  )
fi
if [ "$TARGET_OS" == "ios" ]; then
    CONFIG_ARGS+=(
        --custom-var 'gn_version="git_revision:e04c7ff10dc0955050fbdbae6b46d856663d7d1f"'
    )
fi

# Clone
gclient config --unmanaged "$PDFium_URL" "${CONFIG_ARGS[@]-}"
echo "target_os = [ '$TARGET_OS' ]" >> .gclient


# Reset
if [ -d pdfium ]; then
  find pdfium -name .git -prune -execdir sh -xc 'git reset --hard && git clean -df' \;
fi

gclient sync -r "origin/${PDFium_BRANCH:-main}" --no-history --shallow
