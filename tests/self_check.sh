#!/usr/bin/env bash
# Проверяет скрипты пунктов 1, 2 и 4 без Selenium Grid.
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

expect_stdout() {
  local name=$1
  local expected=$2
  shift 2
  local stdout stderr status
  stdout=$TMP/stdout
  stderr=$TMP/stderr
  set +e
  "$@" >"$stdout" 2>"$stderr"
  status=$?
  set -e
  if [[ "$status" -ne 0 ]]; then
    echo "Команда завершилась с кодом $status: $*" >&2
    echo "stderr:" >&2
    cat "$stderr" >&2
    fail "$name"
  fi
  if ! diff -u <(printf '%s' "$expected") "$stdout" >/dev/null; then
    echo "Несовпадение вывода: $name" >&2
    diff -u <(printf '%s' "$expected") "$stdout" >&2 || true
    fail "$name"
  fi
}

expect_fail() {
  local name=$1
  shift
  set +e
  "$@" >/dev/null 2>&1
  local status=$?
  set -e
  if [[ "$status" -eq 0 ]]; then
    fail "$name: команда должна была завершиться с ошибкой"
  fi
}

# --- numbers.sh ---
expect_stdout "numbers 8" $'mult: 24\nsum: 26\n' "$ROOT/numbers.sh" 8
expect_stdout "numbers 9" $'mult: 24\nsum: 30\n' "$ROOT/numbers.sh" 9
expect_stdout "numbers 2" $'mult: 1\nsum: 2\n' "$ROOT/numbers.sh" 2
expect_stdout "numbers 3" $'mult: 1\nsum: 3\n' "$ROOT/numbers.sh" 3
expect_stdout "numbers 1" $'mult: 1\nsum: 0\n' "$ROOT/numbers.sh" 1
expect_fail "numbers без аргумента" "$ROOT/numbers.sh"
expect_fail "numbers ноль" "$ROOT/numbers.sh" 0
expect_fail "numbers текст" "$ROOT/numbers.sh" abc
expect_fail "numbers отрицательное" "$ROOT/numbers.sh" -5

# --- ext_replacement.sh ---
mkdir -p "$TMP/work/sub dir"
printf 'alpha\n' > "$TMP/work/test.txt"
printf 'beta\n' > "$TMP/work/test2.sh"
printf 'keep\n' > "$TMP/work/sub dir/archive.tar.txt"
printf 'note\n' > "$TMP/work/notes.txt.bak"

ext_out=$("$ROOT/ext_replacement.sh" \
  --file "$TMP/work/test.txt" \
  --file "$TMP/work/test2.sh" \
  --extension txt \
  --replacement sh)
expected_ext=$(printf '%s\n%s\n' "$TMP/work/test.sh" "$TMP/work/test2.sh")
[[ "$ext_out" == "$expected_ext" ]] || fail "пути после замены расширения: [$ext_out]"
[[ ! -e "$TMP/work/test.txt" ]] || fail "старый test.txt должен исчезнуть"
[[ -f "$TMP/work/test.sh" ]] || fail "test.sh не создан"
[[ $(cat "$TMP/work/test.sh") == "alpha" ]] || fail "содержимое файла потеряно"
[[ -f "$TMP/work/test2.sh" ]] || fail "файл с другим расширением исчез"
[[ $(cat "$TMP/work/test2.sh") == "beta" ]] || fail "чужой файл изменён"

tar_out=$("$ROOT/ext_replacement.sh" \
  --file "$TMP/work/sub dir/archive.tar.txt" \
  --extension .txt \
  --replacement sh)
[[ "$tar_out" == "$TMP/work/sub dir/archive.tar.sh" ]] || fail "замена только последнего расширения"
[[ $(cat "$TMP/work/sub dir/archive.tar.sh") == "keep" ]] || fail "содержимое archive.tar потеряно"

bak_out=$("$ROOT/ext_replacement.sh" \
  --file "$TMP/work/notes.txt.bak" \
  --extension txt \
  --replacement sh)
[[ "$bak_out" == "$TMP/work/notes.txt.bak" ]] || fail "расширение в середине имени менять нельзя"

printf 'one\n' > "$TMP/work/clash.txt"
printf 'two\n' > "$TMP/work/clash.sh"
expect_fail "не затирать существующий файл" \
  "$ROOT/ext_replacement.sh" --file "$TMP/work/clash.txt" --extension txt --replacement sh
[[ -f "$TMP/work/clash.txt" ]] || fail "исходный файл удалён после отказа перезаписи"

expect_fail "ext без файлов" "$ROOT/ext_replacement.sh" --extension txt --replacement sh
expect_fail "ext нет файла" \
  "$ROOT/ext_replacement.sh" --file "$TMP/missing.txt" --extension txt --replacement sh

# --- search.sh ---
printf 'foo foo\nbar foo\n' > "$TMP/work/notes.txt"
expect_stdout "три вхождения" $'3\n' \
  "$ROOT/search.sh" --file "$TMP/work/notes.txt" --search foo

printf 'a.b\na.b\n' > "$TMP/work/dots.txt"
expect_stdout "точка ищется как текст" $'2\n' \
  "$ROOT/search.sh" --file "$TMP/work/dots.txt" --search "."

missing_abs=$(realpath -- "$TMP/work/notes.txt")
"$ROOT/search.sh" --file "$TMP/work/notes.txt" --search "нет такой строки" \
  >"$TMP/search_out" 2>"$TMP/search_err"
[[ ! -s "$TMP/search_err" ]] || fail "сообщение о пустом поиске попало в stderr"
[[ $(cat "$TMP/search_out") == "Не найдено ни одного совпадения в файле $missing_abs" ]] \
  || fail "сообщение о пустом поиске: [$(cat "$TMP/search_out")]"

space_dir="$TMP/work/папка с пробелом"
mkdir -p "$space_dir"
printf 'aa aa\n' > "$space_dir/файл.txt"
expect_stdout "два вхождения в пути с пробелами" $'2\n' \
  "$ROOT/search.sh" --file "$space_dir/файл.txt" --search aa

expect_fail "search без аргументов" "$ROOT/search.sh"
expect_fail "search каталог" "$ROOT/search.sh" --file "$TMP/work" --search a

if [[ "$(id -u)" -ne 0 ]]; then
  printf 'secret\n' > "$TMP/work/secret.txt"
  chmod 000 "$TMP/work/secret.txt"
  expect_fail "search без прав на чтение" \
    "$ROOT/search.sh" --file "$TMP/work/secret.txt" --search secret
  chmod 644 "$TMP/work/secret.txt"
fi

# --- run_tests.sh: только разбор аргументов, без Grid ---
expect_fail "run_tests без аргументов" "$ROOT/run_tests.sh"
expect_fail "run_tests плохой url" "$ROOT/run_tests.sh" ftp://example.com chrome 128.0
"$ROOT/run_tests.sh" --help >/dev/null

python3 -m py_compile "$ROOT/tests/test_stand.py"

echo "Все проверки пройдены"
