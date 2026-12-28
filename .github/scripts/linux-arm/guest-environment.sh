#!/bin/bash

export CI=true
export HOME="$(cd "$HOME" && pwd -P)"
export CARGO_HOME="$HOME/.cargo"
export CARGO="$CARGO_HOME/bin/cargo"
export CMAKE_POLICY_VERSION_MINIMUM=3.5
export RUSTUP_AUTO_INSTALL=1
export DERIVED_DATA_PATH=/work/DerivedData
export TELEGRAM_CACHE_ROOT=/work/TelegramCI
export TELEGRAM_FRAMEWORK_ARCHS=arm64
export TELEGRAM_FRAMEWORK_JOBS="${TELEGRAM_FRAMEWORK_JOBS:-$(sysctl -n hw.ncpu)}"
export BUILD_TOOLS=/work/tools
export PATH="$BUILD_TOOLS/bin:$HOME/.cargo/bin:$(python3 -m site --user-base)/bin:$PATH"
cd /work/workspace
