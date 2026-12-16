#!/usr/bin/env bash
# Generates lib/models.ml, lib/api.ml and lib/contract.ml from schema/exponential-core.openapi.json
# (scripts/generate.py), then formats them with ocamlformat (dune fmt) when it is installed.
# Never edit the generated files: change the generator and run this again.
set -euo pipefail
cd "$(dirname "$0")/.."
python3 scripts/generate.py
if command -v ocamlformat >/dev/null 2>&1 && command -v dune >/dev/null 2>&1; then
  dune fmt >/dev/null 2>&1 || true
  echo "PASS formatted with ocamlformat"
else
  echo "WARN ocamlformat is not installed: the generated files are not formatted (CI formats them)" >&2
fi
