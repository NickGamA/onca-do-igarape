#!/bin/sh
# Roda toda a bateria de testes do projeto.
#   ./tests/rodar_todos.sh
cd "$(dirname "$0")/.." || exit 1
GODOT="$(pwd)/../../tools/godot/run.sh"
FALHA=0
for t in tests/test_e*.gd; do
	SAIDA=$(timeout 200 "$GODOT" --headless --path . -s "$t" 2>&1)
	RES=$(echo "$SAIDA" | grep -oE 'RESULTADO: [0-9]+ ok, [0-9]+ falhas' | tail -1)
	printf '%-16s %s\n' "$(basename "$t")" "$RES"
	case "$RES" in
		*"0 falhas"*) ;;
		*) FALHA=$((FALHA+1)); echo "$SAIDA" | grep "FALHA " | head -5 ;;
	esac
done
echo ""
[ "$FALHA" = "0" ] && echo "== TUDO VERDE ==" || echo "== $FALHA arquivo(s) com falha =="
