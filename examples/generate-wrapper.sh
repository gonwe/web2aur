#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
usage() {
  echo "Usage: bash examples/generate-wrapper.sh {chatgpt|doubao} [--out DIR]"
  echo "Generates a fresh example only; never publishes or overwrites a release repository."
}
case "${1:-}" in
  -h|--help) usage; exit 0 ;;
  chatgpt) name=ChatGPT; slug=chatgpt-webapp; url=https://chatgpt.com/; extra=() ;;
  doubao) name=Doubao; slug=doubao; url=https://www.doubao.com/chat/; extra=(--hide-text '下载豆包电脑版') ;;
  *) usage >&2; exit 2 ;;
esac
shift
out="$root/dist"
if [[ $# -ne 0 ]]; then
  if [[ $# -ne 2 || "$1" != "--out" || -z "$2" || "$2" == --* ]]; then usage >&2; exit 2; fi
  out="$2"
fi
exec bash "$root/generate.sh" --name "$name" --slug "$slug" --url "$url" --paste --out "$out" "${extra[@]}"
