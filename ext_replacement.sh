#!/usr/bin/env bash
# Меняет расширение переданных файлов и печатает абсолютные пути результата.
set -euo pipefail

print_usage() {
  cat <<'EOF'
Использование: ext_replacement.sh --file <путь> [--file <путь> ...] --extension <старое> --replacement <новое>

Меняет расширение только у файлов, которые заканчиваются на <старое>.
Остальные переданные файлы не переименовываются.
На стандартный вывод печатается абсолютный путь каждого переданного файла
уже с итоговым расширением.

Пример:
  ext_replacement.sh --file test.txt --file test2.sh --extension txt --replacement sh
EOF
}

normalize_extension() {
  local value="${1#.}"
  if [[ -z "$value" || "$value" == */* ]]; then
    echo "Некорректное расширение: $1" >&2
    return 1
  fi
  printf '%s' "$value"
}

files=()
raw_extension=""
raw_replacement=""

if [[ $# -eq 0 ]]; then
  print_usage >&2
  exit 1
fi

while [[ $# -gt 0 ]]; do
  case "$1" in
    --file)
      [[ $# -ge 2 ]] || { print_usage >&2; exit 1; }
      files+=("$2")
      shift 2
      ;;
    --file=*)
      files+=("${1#*=}")
      shift
      ;;
    --extension)
      [[ $# -ge 2 ]] || { print_usage >&2; exit 1; }
      raw_extension="$2"
      shift 2
      ;;
    --extension=*)
      raw_extension="${1#*=}"
      shift
      ;;
    --replacement)
      [[ $# -ge 2 ]] || { print_usage >&2; exit 1; }
      raw_replacement="$2"
      shift 2
      ;;
    --replacement=*)
      raw_replacement="${1#*=}"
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

if [[ ${#files[@]} -eq 0 || -z "$raw_extension" || -z "$raw_replacement" ]]; then
  print_usage >&2
  exit 1
fi

extension=$(normalize_extension "$raw_extension") || exit 1
replacement=$(normalize_extension "$raw_replacement") || exit 1

sources=()
targets=()

for file in "${files[@]}"; do
  if [[ -z "$file" ]]; then
    echo "Пустой путь к файлу" >&2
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
  base=$(basename -- "$abs")
  dir=$(dirname -- "$abs")
  suffix=".$extension"

  if [[ "$base" == *"$suffix" ]]; then
    stem=${base%"$suffix"}
    new_base="${stem}.${replacement}"
  else
    new_base=$base
  fi

  sources+=("$abs")
  targets+=("${dir}/${new_base}")
done

for ((i = 0; i < ${#targets[@]}; i++)); do
  for ((j = i + 1; j < ${#targets[@]}; j++)); do
    if [[ "${targets[$i]}" == "${targets[$j]}" ]]; then
      echo "Несколько файлов получают одно имя: ${targets[$i]}" >&2
      exit 1
    fi
  done
done

for ((i = 0; i < ${#sources[@]}; i++)); do
  src=${sources[$i]}
  dst=${targets[$i]}
  if [[ "$src" != "$dst" && -e "$dst" ]]; then
    echo "Файл уже существует: $dst" >&2
    exit 1
  fi
done

for ((i = 0; i < ${#sources[@]}; i++)); do
  src=${sources[$i]}
  dst=${targets[$i]}
  if [[ "$src" != "$dst" ]]; then
    mv -- "$src" "$dst"
  fi
  printf '%s\n' "$dst"
done
