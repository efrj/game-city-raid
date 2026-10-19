#!/bin/sh
cd "$(dirname "$0")"
if command -v xdg-open >/dev/null 2>&1; then
  xdg-open "index.html"
else
  printf '%s\n' "Abra index.html em um navegador."
fi
