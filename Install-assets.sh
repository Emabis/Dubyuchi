#!/bin/sh
set -eu
cd "$(dirname "$0")"
echo "The public legacy asset pack has been withheld pending license review."
echo "Use your authorized local asset files; see README.md."
echo "Install separately acquired Modern Interiors with:"
echo "python tools/install_local_modern_interiors.py /path/to/licensed-pack.zip"
exit 1
