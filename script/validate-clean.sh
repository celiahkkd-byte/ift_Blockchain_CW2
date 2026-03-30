#!/bin/zsh
set -euo pipefail

cd "$(dirname "$0")/.."

forge build
RUST_LOG=error forge test -q
