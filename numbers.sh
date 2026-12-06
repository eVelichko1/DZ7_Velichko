#!/usr/bin/env bash
# Произведение первой половины ряда 1..n и сумма второй половины.
# У нечётного n середина не входит ни в произведение, ни в сумму.
set -euo pipefail

print_usage() {
  cat <<'EOF'
Использование: numbers.sh <положительное целое число>

Делит ряд 1..n пополам.
Печатает произведение чисел левой половины и сумму чисел правой.
У нечётного n число посередине пропускается.

Примеры:
  numbers.sh 8
  mult: 24
  sum: 26

  numbers.sh 9
  mult: 24
  sum: 30
EOF
}

if [[ $# -eq 1 && ( "$1" == "-h" || "$1" == "--help" ) ]]; then
  print_usage
  exit 0
fi

if [[ $# -ne 1 || ! "$1" =~ ^[0-9]+$ ]]; then
  print_usage >&2
  exit 1
fi

n=$((10#$1))
if (( n < 1 )); then
  print_usage >&2
  exit 1
fi

half=$((n / 2))

# 21! уже не помещается в знаковое 64-битное целое bash.
if (( half > 20 )); then
  echo "Произведение чисел 1..$half не помещается в целое число bash" >&2
  exit 1
fi

mult=1
for ((i = 1; i <= half; i++)); do
  mult=$((mult * i))
done

if (( n % 2 == 0 )); then
  start=$((half + 1))
else
  start=$((half + 2))
fi

sum=0
for ((i = start; i <= n; i++)); do
  sum=$((sum + i))
done

printf 'mult: %s\nsum: %s\n' "$mult" "$sum"
