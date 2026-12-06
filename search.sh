#!/usr/bin/env bash
# Печатает число буквальных вхождений строки в файле.
set -euo pipefail

print_usage() {
  cat <<'EOF'
Использование: search.sh --file <путь> --search <строка>

Считает все буквальные вхождения строки, в том числе несколько в одной строке.
Поиск чувствителен к регистру. Если вхождений нет, печатает сообщение
«Не найдено ни одного совпадения в файле <абсолютный путь>».

Пример:
  search.sh --file notes.txt --search TODO
EOF
}

file=""
search=""

if [[ $# -eq 0 ]]; then
  print_usage >&2
  exit 1
fi

while [[ $# -gt 0 ]]; do
  case "$1" in
    --file)
      [[ $# -ge 2 ]] || { print_usage >&2; exit 1; }
      file=$2
      shift 2
      ;;
    --file=*)
      file=${1#*=}
      shift
      ;;
    --search)
      [[ $# -ge 2 ]] || { print_usage >&2; exit 1; }
      search=$2
      shift 2
      ;;
    --search=*)
      search=${1#*=}
      shift
      ;;
    -h|--help)
      print_usage
      exit 0
      ;;
    *)
      print_usage >&2
      exit 1
      ;;
  esac
done

if [[ -z "$file" || -z "$search" ]]; then
  print_usage >&2
  exit 1
fi

if [[ ! -e "$file" ]]; then
  echo "Файл не найден: $file" >&2
  exit 1
fi
if [[ ! -f "$file" ]]; then
  echo "Ожидался обычный файл: $file" >&2
  exit 1
fi

abs=$(realpath -- "$file")

if matches=$(grep -a -o -F -- "$search" "$file"); then
  count=$(printf '%s\n' "$matches" | wc -l)
  count=${count//[[:space:]]/}
  printf '%s\n' "$count"
else
  status=$?
  if [[ "$status" -eq 1 ]]; then
    printf 'Не найдено ни одного совпадения в файле %s\n' "$abs"
    exit 0
  fi
  echo "Не удалось прочитать файл: $abs" >&2
  exit 1
fi
