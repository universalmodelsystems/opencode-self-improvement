#!/usr/bin/env bash
# validate.sh — самопроверка конфигурации opencode перед/после цикла улучшения.
# Запуск: bash /root/projects/opencode-self-improvement/validate.sh
set -u
CFG="/root/.config/opencode"
SELF_DIR="$(cd "$(dirname "$0")" && pwd)"
FAIL=0

echo "=== 2. Model id exists ==="
if command -v opencode >/dev/null; then
  opencode models 2>/dev/null | grep -q "deepseek-v4-flash-free" && echo "model OK" || { echo "model NOT FOUND"; FAIL=1; }
else
  echo "opencode missing — skip"
fi

echo "=== 3. Config resolution ==="
opencode debug config >/dev/null 2>&1 && echo "config resolve OK" || { echo "config resolve FAIL"; FAIL=1; }

# 12 быстрых python-проверок (без LLM-сессий) вынесены в validate-fast.sh
bash validate-fast.sh || FAIL=1

echo "=== 7. Runtime smoke (plugins actually work) ==="
cd /root
M1=$(timeout 60 opencode run 'Call memory_list and output ONLY the heading "# Memory Index" if present, else FAIL' 2>/dev/null | tail -3)
echo "$M1" | grep -q "Memory Index" && echo "memory plugin OK" || { echo "memory plugin FAIL: $M1"; FAIL=1; }
M2=$(timeout 60 opencode run 'Call delegation_list and output its result verbatim' 2>/dev/null | tail -3)
echo "$M2" | grep -qiE "delegations|no delegations" && echo "background-agents plugin OK" || { echo "background-agents FAIL: $M2"; FAIL=1; }
if ls ~/.local/share/opencode/delegations/*/background-agents-debug.log >/dev/null 2>&1; then
  echo "delegation debug log present"
else
  echo "note: no delegation debug log yet (ok if no delegate ran this session)"
fi

echo "=== 7b. memory_store type=fact works (B6 type bug) ==="
cd /root
M3=$(timeout 60 opencode run 'Call memory_store with content "validate probe" name "zz-validate-probe" type "fact" and output ONLY the returned string verbatim' 2>/dev/null | tail -3)
echo "$M3" | grep -q "Stored fact" && { echo "memory_store type=fact OK"; rm -f "$CFG/memory/facts/zz-validate-probe.md"; } || { echo "memory_store type=fact FAIL: $M3"; FAIL=1; }

echo "=== 7c. echo-filter suppresses secret lines (B2) ==="
printf '%s\n' '---' 'name: zz-validate-secret' 'type: fact' '---' '' 'api_token: xyz-supersecret-abc' > "$CFG/memory/facts/zz-validate-secret.md"
M4=$(timeout 60 opencode run 'Call memory_search with query "zz-validate-secret" and output ONLY the returned string verbatim' 2>/dev/null | tail -3)
if echo "$M4" | grep -q "xyz-supersecret-abc"; then
  echo "echo-filter FAIL: secret leaked: $M4"; FAIL=1
else
  echo "echo-filter OK"
fi
rm -f "$CFG/memory/facts/zz-validate-secret.md"

echo "=== 11. fast-capture regression (validate-fast.sh exit code propagates) ==="
if grep -q 'bash validate-fast.sh || FAIL=1' "$SELF_DIR/validate.sh" && grep -q 'exit $FAIL' "$SELF_DIR/validate-fast.sh"; then
  echo "fast capture OK"
else
  echo "fast capture FAIL"; FAIL=1
fi

if [ $FAIL -eq 0 ]; then
  echo "ALL CHECKS PASSED"
else
  echo "FAILURES PRESENT"
fi
exit $FAIL
