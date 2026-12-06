#!/usr/bin/env bash
# Запускает UI-тест стенда на Selenium Grid и печатает отчёт pytest.
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
GRID_URL="http://localhost:4444/wd/hub"
VENV_PYTHON="$ROOT/.venv/bin/python"

print_usage() {
  cat <<'EOF'
Использование: run_tests.sh <url стенда> <браузер> <версия>

Открывает стенд в браузере на Selenium Grid (Selenoid) по адресу
http://localhost:4444/wd/hub и печатает отчёт pytest.

Пример:
  run_tests.sh https://example.com chrome 128.0
EOF
}

if [[ $# -eq 1 && ( "$1" == "-h" || "$1" == "--help" ) ]]; then
  print_usage
  exit 0
fi

if [[ $# -ne 3 ]]; then
  print_usage >&2
  exit 1
fi

url=$1
browser=$2
version=$3

if [[ ! "$url" =~ ^https?://[^[:space:]]+$ ]]; then
  echo "URL стенда должен начинаться с http:// или https://" >&2
  exit 1
fi
if [[ -z "$browser" || -z "$version" ]]; then
  print_usage >&2
  exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "Нужен python3 3.10 или новее" >&2
  exit 1
fi

if ! python3 -c "import venv" >/dev/null 2>&1; then
  echo "Нужен модуль venv (пакет python3-venv)" >&2
  exit 1
fi

if [[ ! -x "$VENV_PYTHON" ]]; then
  echo "Создаю виртуальное окружение и ставлю зависимости..." >&2
  python3 -m venv "$ROOT/.venv"
  "$VENV_PYTHON" -m pip install --disable-pip-version-check -q -r "$ROOT/requirements.txt"
elif ! "$VENV_PYTHON" -c "import selenium, pytest" >/dev/null 2>&1; then
  echo "Ставлю зависимости тестов..." >&2
  "$VENV_PYTHON" -m pip install --disable-pip-version-check -q -r "$ROOT/requirements.txt"
fi

export STAND_URL=$url
export BROWSER=$browser
export BROWSER_VERSION=$version
export SELENIUM_GRID_URL=$GRID_URL

echo "Стенд: $STAND_URL" >&2
echo "Браузер: $BROWSER $BROWSER_VERSION" >&2
echo "Grid: $SELENIUM_GRID_URL" >&2

"$VENV_PYTHON" -m pytest -v --tb=short "$ROOT/tests/test_stand.py"
