#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="${ROOT_DIR}/dist"
WORK_DIR="${WORK_DIR:-/tmp/edgeone-games-build}"
USE_LOCAL=false

for arg in "$@"; do
  case "$arg" in
    --local) USE_LOCAL=true ;;
    *)
      echo "Unknown option: $arg" >&2
      echo "Usage: $0 [--local]" >&2
      exit 1
      ;;
  esac
done

# Locate Node 24+ if installed via nvm (required by last-line)
NODE24_BIN=""
if node -e 'process.exit(parseInt(process.versions.node.split(".")[0], 10) >= 24 ? 0 : 1)' 2>/dev/null; then
  NODE24_BIN="$(dirname "$(command -v node)")"
else
  NVM_NODE24="$(ls -d "${HOME}/.nvm/versions/node"/v24.* 2>/dev/null | sort -V | tail -n 1 || true)"
  if [ -n "${NVM_NODE24}" ] && [ -x "${NVM_NODE24}/bin/node" ]; then
    NODE24_BIN="${NVM_NODE24}/bin"
  fi
fi

if [ -z "${NODE24_BIN}" ]; then
  echo "Error: Node.js >= 24 is required to build last-line." >&2
  exit 1
fi

echo "=== 0. Cleaning ${DIST_DIR} ==="
rm -rf "${DIST_DIR}"
mkdir -p "${DIST_DIR}/last-line" "${DIST_DIR}/seedcup" "${DIST_DIR}/culture" "${DIST_DIR}/gomoku" "${DIST_DIR}/snake/ai" "${DIST_DIR}/mc"
mkdir -p "${WORK_DIR}"

clone_or_update() {
  local name="$1"
  local url="$2"
  local dir="${WORK_DIR}/${name}"
  rm -rf "${dir}"
  git clone --depth 1 "${url}" "${dir}"
}

# 1. Portal
echo "=== 1. Copying portal assets ==="
cp -r "${ROOT_DIR}/portal/." "${DIST_DIR}/"

# 2. Build last-line (solo-only static build)
echo "=== 2. Building last-line (solo-only) ==="
LASTLINE_SHA=""
if [ "${USE_LOCAL}" = true ] && [ -d "${HOME}/self/last-line/node_modules" ]; then
  echo "Using local ~/self/last-line (output -> ${DIST_DIR}/last-line)"
  LASTLINE_DIR="${HOME}/self/last-line"
  LASTLINE_SHA="$(git -C "${LASTLINE_DIR}" rev-parse HEAD)"
  (
    cd "${LASTLINE_DIR}"
    export PATH="${NODE24_BIN}:${PATH}"
    export APP_VERSION="${LASTLINE_SHA:0:7}"
    export VITE_MULTIPLAYER_ENABLED="false"
    export VITE_MULTIPLAYER_URL=""
    export VITE_SINGLE_PLAYER_ADS_ENABLED="false"
    npx vite build --outDir "${DIST_DIR}/last-line" --emptyOutDir
  )
else
  clone_or_update "last-line" "https://github.com/chenxuan520/last-line.git"
  LASTLINE_DIR="${WORK_DIR}/last-line"
  LASTLINE_SHA="$(git -C "${LASTLINE_DIR}" rev-parse HEAD)"
  (
    cd "${LASTLINE_DIR}"
    export PATH="${NODE24_BIN}:${PATH}"
    npm ci
    export APP_VERSION="${LASTLINE_SHA:0:7}"
    export VITE_MULTIPLAYER_ENABLED="false"
    export VITE_MULTIPLAYER_URL=""
    export VITE_SINGLE_PLAYER_ADS_ENABLED="false"
    npm run build
  )
  cp -r "${LASTLINE_DIR}/dist/." "${DIST_DIR}/last-line/"
fi

# 3. Build seedcup-web
echo "=== 3. Building seedcup-web ==="
SEEDCUP_SHA=""
if [ "${USE_LOCAL}" = true ] && [ -d "${HOME}/self/seedcup-web/node_modules" ]; then
  echo "Using local ~/self/seedcup-web (output -> ${DIST_DIR}/seedcup)"
  SEEDCUP_DIR="${HOME}/self/seedcup-web"
  SEEDCUP_SHA="$(git -C "${SEEDCUP_DIR}" rev-parse HEAD)"
  (
    cd "${SEEDCUP_DIR}"
    pnpm exec vite build --outDir "${DIST_DIR}/seedcup" --emptyOutDir
  )
else
  clone_or_update "seedcup-web" "https://github.com/chenxuan520/seedcup-web.git"
  SEEDCUP_DIR="${WORK_DIR}/seedcup-web"
  SEEDCUP_SHA="$(git -C "${SEEDCUP_DIR}" rev-parse HEAD)"
  (
    cd "${SEEDCUP_DIR}"
    pnpm install --frozen-lockfile
    pnpm run build
  )
  cp -r "${SEEDCUP_DIR}/dist/." "${DIST_DIR}/seedcup/"
fi

# 4. Copy culture (pure static HTML + assets)
echo "=== 4. Syncing culture (pure static) ==="
CULTURE_SHA=""
if [ "${USE_LOCAL}" = true ] && [ -d "${HOME}/self/culture" ]; then
  CULTURE_DIR="${HOME}/self/culture"
else
  clone_or_update "culture" "https://github.com/chenxuan520/culture.git"
  CULTURE_DIR="${WORK_DIR}/culture"
fi
CULTURE_SHA="$(git -C "${CULTURE_DIR}" rev-parse HEAD)"
cp "${CULTURE_DIR}/index.html" "${DIST_DIR}/culture/"
cp -r "${CULTURE_DIR}/assets" "${DIST_DIR}/culture/"

# 5. Copy gomoku (from gitee game-old/gobang-web/frontend, rewrite paths & CN model CDN)
echo "=== 5. Syncing gomoku (AlphaZero 10-tier AI, CN model CDN) ==="
GOMOKU_SHA=""
if [ "${USE_LOCAL}" = true ] && [ -d "${HOME}/self/game-old/gobang-web/frontend" ]; then
  GOMOKU_REPO_DIR="${HOME}/self/game-old"
else
  clone_or_update "game-old" "https://gitee.com/chenxuan520/game-old.git"
  GOMOKU_REPO_DIR="${WORK_DIR}/game-old"
fi
GOMOKU_SHA="$(git -C "${GOMOKU_REPO_DIR}" rev-parse HEAD)"
cp -r "${GOMOKU_REPO_DIR}/gobang-web/frontend/." "${DIST_DIR}/gomoku/"
node -e '
  const fs = require("fs");
  const path = require("path");
  const dir = process.argv[1];
  for (const name of ["index.html", "script.js"]) {
    const file = path.join(dir, name);
    let text = fs.readFileSync(file, "utf8");
    text = text.replaceAll("https://azgomoku.011203.xyz", "https://models.androidftp.top/azgomoku");
    text = text.replaceAll("/static/", "./");
    if (name === "index.html") {
      text = text.replace(
        "<button id=\"online-mode\" class=\"mode-btn\">联机对战</button>",
        "<button id=\"online-mode\" class=\"mode-btn hidden\">联机对战</button>"
      );
    }
    fs.writeFileSync(file, text);
  }
' "${DIST_DIR}/gomoku"

# 5.1 Copy snake (runtime files only from same game-old repo)
echo "=== 5.1 Syncing snake (pure static + DAgger NN AI) ==="
cp "${GOMOKU_REPO_DIR}/snake/index.html" "${GOMOKU_REPO_DIR}/snake/style.css" "${GOMOKU_REPO_DIR}/snake/script.js" "${DIST_DIR}/snake/"
cp "${GOMOKU_REPO_DIR}/snake/ai/snake_nn_ai.js" "${GOMOKU_REPO_DIR}/snake/ai/model.json" "${DIST_DIR}/snake/ai/"

# 5.2 Fetch EaglercraftX 1.8 Offline HTML (14.6 MB single-file Minecraft 1.8)
echo "=== 5.2 Syncing MineCraft 1.8 Offline (EaglercraftX) ==="
MC_CACHE="${WORK_DIR}/EaglercraftX_1.8_u29_Offline_Signed.html"
if [ ! -s "${MC_CACHE}" ]; then
  curl -fsSL --retry 3 --max-time 120 "http://cdn.androidftp.top/mc/EaglercraftX_1.8_u29_Offline_Signed.html" -o "${MC_CACHE}"
fi
cp "${MC_CACHE}" "${DIST_DIR}/mc/index.html"

# 6. Generate build-meta.json (used by CI scheduled diff check & portal footer)
echo "=== 6. Writing dist/build-meta.json ==="
PORTAL_SHA="$(git -C "${ROOT_DIR}" rev-parse HEAD 2>/dev/null || echo 'local')"
BUILT_AT="$(date -u +"%Y-%m-%dT%H:%M:%SZ")"
cat > "${DIST_DIR}/build-meta.json" <<JSON
{
  "builtAt": "${BUILT_AT}",
  "portal": "${PORTAL_SHA}",
  "repos": {
    "last-line": "${LASTLINE_SHA}",
    "seedcup-web": "${SEEDCUP_SHA}",
    "culture": "${CULTURE_SHA}",
    "gomoku": "${GOMOKU_SHA}"
  }
}
JSON

# 7. Verify EdgeOne Makers limits (single file <= 25MB, total files <= 20000)
echo "=== 7. Verifying output constraints ==="
OVERSIZED="$(find "${DIST_DIR}" -type f -size +25M)"
if [ -n "${OVERSIZED}" ]; then
  echo "Error: found files exceeding EdgeOne 25MB single-file limit:" >&2
  echo "${OVERSIZED}" >&2
  exit 1
fi
FILE_COUNT="$(find "${DIST_DIR}" -type f | wc -l | tr -d ' ')"
if [ "${FILE_COUNT}" -gt 20000 ]; then
  echo "Error: file count (${FILE_COUNT}) exceeds EdgeOne 20,000 limit." >&2
  exit 1
fi
echo "Total files: ${FILE_COUNT}"
du -sh "${DIST_DIR}/last-line" "${DIST_DIR}/seedcup" "${DIST_DIR}/culture" "${DIST_DIR}/gomoku" "${DIST_DIR}/snake" "${DIST_DIR}/mc" "${DIST_DIR}"
cat "${DIST_DIR}/build-meta.json"

if command -v edgeone >/dev/null 2>&1; then
  echo "=== 8. Validating edgeone.json ==="
  (cd "${ROOT_DIR}" && edgeone validate)
fi

echo "Build complete: ${DIST_DIR}"
