#!/usr/bin/env bash
# Build the pages and print the PDF with headless Chrome
set -e
cd "$(dirname "$0")"
python build_report.py
"${CHROME:-/c/Program Files/Google/Chrome/Application/chrome.exe}" --headless=new --disable-gpu --no-pdf-header-footer \
  --user-data-dir="$(cygpath -w "$(mktemp -d)")" --print-to-pdf="$(cygpath -w "$PWD/ud-cordic-review.pdf")" "file:///$(cygpath -m "$PWD/print.html")" 2>/dev/null
