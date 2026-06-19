#!/usr/bin/env bash
# Roulette AI Predictor - Full Stack Launcher (Linux/Mac)
# Starts:
#   [1] XGBoost Python Service  (port 3030)
#   [2] Next.js Web App         (port 3000)
set -e

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
XGB_DIR="$ROOT/mini-services/xgboost-service"

echo "============================================================"
echo "  Roulette AI Predictor - Full Stack Launcher"
echo "============================================================"
echo

# ---- Find Python (prefer 3.11/3.12/3.13 — avoid 3.14+/beta) ----
# Python 3.14+ and beta versions do NOT have pre-built wheels for
# numpy / xgboost / scikit-learn. We MUST use a stable version.
PYTHON=""
PYTHON_VER=""
for candidate in python3.12 python3.11 python3.13 python3 python; do
  if command -v "$candidate" >/dev/null 2>&1; then
    PYTHON="$candidate"
    PYTHON_VER=$("$candidate" -c "import sys;print('%d.%d'%sys.version_info[:2])" 2>/dev/null)
    break
  fi
done
if [ -z "$PYTHON" ]; then
  echo "[ERROR] Python not found. Install Python 3.12 (stable)."
  echo "        Python 3.14+ / beta versions do NOT have wheels for numpy/xgboost."
  exit 1
fi
echo "[OK] Python: $PYTHON ($PYTHON_VER)"

# Validate version
case "$PYTHON_VER" in
  3.11|3.12|3.13) : ;; # OK
  *)
    echo "============================================================"
    echo " [WARNING] Incompatible Python version: $PYTHON_VER"
    echo "============================================================"
    echo " numpy / xgboost / scikit-learn do NOT have pre-built wheels"
    echo " for Python $PYTHON_VER. Install will likely FAIL."
    echo " SOLUTION: Install Python 3.12 (stable)."
    echo "============================================================"
    sleep 3
    ;;
esac
echo

# ---- Find Node / Bun ----
RUNNER=""
if command -v bun >/dev/null 2>&1; then
  RUNNER=bun
elif command -v npm >/dev/null 2>&1; then
  RUNNER=npm
fi
if [ -z "$RUNNER" ]; then
  echo "[ERROR] Neither bun nor npm found. Install Node.js 18+."
  exit 1
fi
echo "[OK] JS runner: $RUNNER"
echo

# ---- Install Python deps ----
echo "[1/4] Installing Python dependencies..."
if [ -f "$XGB_DIR/requirements.txt" ]; then
  "$PYTHON" -m pip install --upgrade pip --quiet 2>/dev/null || true
  "$PYTHON" -m pip install -r "$XGB_DIR/requirements.txt" --quiet 2>/dev/null || \
    "$PYTHON" -m pip install -r "$XGB_DIR/requirements.txt" --quiet
else
  "$PYTHON" -m pip install --quiet xgboost flask flask-cors numpy scikit-learn requests psycopg2-binary 2>/dev/null || true
fi
echo "      Done."
echo

# ---- Install Node deps if needed ----
if [ ! -d "$ROOT/node_modules" ]; then
  echo "[2/4] Installing Node dependencies..."
  cd "$ROOT"
  if [ "$RUNNER" = bun ]; then bun install; else npm install; fi
  echo "      Done."
else
  echo "[2/4] Node dependencies already installed. Skipping."
fi
echo

# ---- Load .env ----
ENV_FILE="$ROOT/.env"
if [ -f "$ENV_FILE" ]; then
  echo "[3/4] Loading .env from $ENV_FILE"
  set -a
  # shellcheck disable=SC1090
  source "$ENV_FILE"
  set +a
  if [ -n "$NEXT_PUBLIC_SUPABASE_URL" ]; then
    echo "      NEXT_PUBLIC_SUPABASE_URL is set → ONLINE Supabase learning DB"
  else
    echo "      NEXT_PUBLIC_SUPABASE_URL is empty → local SQLite fallback"
  fi
else
  echo "[3/4] WARNING: .env not found — xgboost-service will use local SQLite"
fi
echo

# ---- Start XGBoost service in background ----
echo "[4/4] Starting XGBoost service (port 3030) in background..."
cd "$XGB_DIR"
nohup "$PYTHON" index.py > /tmp/xgboost-service.log 2>&1 &
XGB_PID=$!
echo "      XGBoost PID: $XGB_PID (log: /tmp/xgboost-service.log)"
sleep 3
echo

# ---- Trap cleanup ----
cleanup() {
  echo
  echo "Stopping services..."
  kill "$XGB_PID" 2>/dev/null || true
  exit 0
}
trap cleanup INT TERM

echo "============================================================"
echo "  Starting Next.js Web App on port 3000..."
echo
echo "  >> Open your browser to:  http://localhost:3000"
echo
echo "  (Server URL http://localhost:3030 is auto-detected by the app."
echo "   You do NOT need to type it manually.)"
echo
echo "  Press Ctrl+C to stop all services."
echo "============================================================"
echo

cd "$ROOT"
if [ "$RUNNER" = bun ]; then bun run dev; else npm run dev; fi
