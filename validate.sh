#!/usr/bin/env bash
# validate.sh — самопроверка конфигурации opencode перед/после цикла улучшения.
# Запуск: bash /root/projects/opencode-self-improvement/validate.sh
set -u
CFG="/root/.config/opencode"
FAIL=0

echo "=== 1. JSONC config ==="
if command -v python3 >/dev/null; then
  python3 - "$CFG/opencode.jsonc" <<'EOF'
import json, re, sys
txt = open(sys.argv[1]).read()
# strip // comments and /* */ blocks (naive but fine for this file)
txt = re.sub(r"/\*.*?\*/", "", txt, flags=re.S)
txt = re.sub(r"(?m)^\s*//.*$", "", txt)
json.loads(txt)
print("JSONC OK")
EOF
  [ $? -ne 0 ] && { echo "JSONC FAIL"; FAIL=1; }
else
  echo "python3 missing — skip"
fi

echo "=== 2. Model id exists ==="
if command -v opencode >/dev/null; then
  opencode models 2>/dev/null | grep -q "deepseek-v4-flash-free" && echo "model OK" || { echo "model NOT FOUND"; FAIL=1; }
else
  echo "opencode missing — skip"
fi

echo "=== 3. Config resolution ==="
opencode debug config >/dev/null 2>&1 && echo "config resolve OK" || { echo "config resolve FAIL"; FAIL=1; }

echo "=== 4. YAML frontmatter ==="
python3 - "$CFG" <<'EOF'
import os, sys
root = sys.argv[1]
errs = 0
checked = 0
for base in ("agent", "memory", "skills"):
    d = os.path.join(root, base)
    for dp, _, fs in os.walk(d):
        for f in fs:
            if f.endswith(".md"):
                checked += 1
                txt = open(os.path.join(dp, f)).read()
                if txt.startswith("---") and "\n---" not in txt[3:]:
                    print(f"  BAD frontmatter: {dp}/{f}")
                    errs += 1
print(f"  checked {checked} md, {errs} errors")
sys.exit(1 if errs else 0)
EOF
[ $? -ne 0 ] && FAIL=1

echo "=== 5. Memory graph links (supports typed edges target#T) ==="
python3 - "$CFG/memory" <<'EOF'
import os, re, sys
root = sys.argv[1]
bad = 0
typed = 0
for dp, _, fs in os.walk(root):
    for f in fs:
        if not f.endswith(".md"):
            continue
        p = os.path.join(dp, f)
        txt = open(p).read()
        m = re.search(r"^links:\s*\[(.*?)\]", txt, re.M | re.S)
        if not m:
            continue
        for l in [x.strip() for x in m.group(1).split(",") if x.strip()]:
            ref = l.split("#")[0]  # typed edge: target.md#T
            if "#" in l:
                typed += 1
            if not os.path.exists(os.path.normpath(os.path.join(root, ref))):
                print(f"  BROKEN: {os.path.relpath(p, root)} -> {l}")
                bad += 1
print(f"  links: {bad} broken, {typed} typed (transfers)")
sys.exit(1 if bad else 0)
EOF
[ $? -ne 0 ] && FAIL=1

echo "=== 5d. Transfer edges are typed & interfaces declared ==="
python3 - "$CFG/memory" <<'EOF'
import os, re, sys
root = sys.argv[1]
untyped = []
iface_missing = []
for dp, _, fs in os.walk(root):
    if os.path.basename(dp) == "index":
        continue
    for f in fs:
        if not f.endswith(".md"):
            continue
        rel = os.path.relpath(os.path.join(dp, f), root)
        txt = open(os.path.join(dp, f)).read()
        # nodes that emit transfers should declare goals; receivers should declare needs
        if rel != "core/supersystem.md" and rel != "core/methodology.md":
            if "ЦЕЛЬ" not in txt and "цели" not in txt.lower() and "цель" not in txt.lower():
                iface_missing.append(f"{rel} (no goal)")
        m = re.search(r"^links:\s*\[(.*?)\]", txt, re.M | re.S)
        if not m:
            continue
        for l in [x.strip() for x in m.group(1).split(",") if x.strip()]:
            if "#" not in l and l != "index/index.md" and not l.startswith("index/"):
                untyped.append(f"{rel} -> {l}")
print(f"  interfaces missing: {len(iface_missing)} (info)")
if untyped:
    print("  UNTYPED transfer edges (no #T):", *untyped[:10], sep="\n    ")
    print("  -> use target.md#transferred_system (goal-of-source ≡ need-of-receiver)")
    sys.exit(1)
print("  all non-index edges typed (transfers)")
sys.exit(0)
EOF
[ $? -ne 0 ] && FAIL=1

echo "=== 5b. Stale facts (valid:false / valid_to in past) ==="
python3 - "$CFG/memory" <<'EOF'
import os, re, sys
from datetime import date
root = sys.argv[1]
today = date.today().isoformat()
stale = []
invalid = []
for dp, _, fs in os.walk(os.path.join(root, "facts")):
    for f in fs:
        if not f.endswith(".md"):
            continue
        txt = open(os.path.join(dp, f)).read()
        vt = re.search(r"^valid_to:\s*(\d{4}-\d{2}-\d{2})", txt, re.M)
        if vt and vt.group(1) < today:
            stale.append(f"{f} (valid_to {vt.group(1)})")
        if re.search(r"^valid:\s*false", txt, re.M):
            invalid.append(f)
if stale:
    print("  STALE (valid_to past):", *stale, sep="\n    ")
    print("  -> update or archive, or bump valid_to")
if invalid:
    print("  INVALID (valid:false):", *invalid, sep="\n    ")
    print("  (info only, not an error)")
print(f"  stale: {len(stale)}, invalid: {len(invalid)}")
sys.exit(1 if stale else 0)
EOF
[ $? -ne 0 ] && FAIL=1

echo "=== 5c. Orphan detection (no incoming links) ==="
python3 - "$CFG/memory" <<'EOF'
import os, re, sys
from collections import defaultdict
root = sys.argv[1]
incoming = defaultdict(int)
nodes = []
for dp, _, fs in os.walk(root):
    if os.path.basename(dp) == "index":
        continue
    for f in fs:
        if not f.endswith(".md"):
            continue
        rel = os.path.relpath(os.path.join(dp, f), root)
        nodes.append(rel)
        txt = open(os.path.join(dp, f)).read()
        m = re.search(r"^links:\s*\[(.*?)\]", txt, re.M | re.S)
        if not m:
            continue
        for l in [x.strip() for x in m.group(1).split(",") if x.strip()]:
            incoming[l] += 1
orphans = [n for n in nodes if incoming.get(n, 0) == 0]
if orphans:
    print("  ORPHANS (no incoming links):", *orphans, sep="\n    ")
    print("  (info only — index/index.md and core/supersystem.md are the root hubs)")
print(f"  nodes: {len(nodes)}, orphans: {len(orphans)}")
sys.exit(0)
EOF
[ $? -ne 0 ] && FAIL=1

echo "=== 6. Secrets leak scan (memory + repo) ==="
python3 - "$CFG" <<'EOF'
import os, re, sys
root = sys.argv[1]
pat = re.compile(r"(ghp_|tvly-|fc-[0-9a-f]{20,}|sk-[A-Za-z0-9]{20,})")
hits = []
for dp, _, fs in os.walk(os.path.join(root, "memory")):
    for f in fs:
        if f.endswith(".md"):
            p = os.path.join(dp, f)
            for i, line in enumerate(open(p), 1):
                if pat.search(line):
                    hits.append(f"{os.path.relpath(p, root)}:{i}")
if hits:
    print("  SECRETS FOUND in memory:", *hits, sep="\n    ")
    sys.exit(1)
print("  no secrets in memory")
EOF
[ $? -ne 0 ] && FAIL=1

echo "=== 6b. Hardcoded keys in tools/plugins ==="
python3 - "$CFG" <<'EOF'
import os, re, sys
root = sys.argv[1]
pat = re.compile(r"(?:const\s+\w*\s*=\s*|token\s*[:=]\s*)['\"](fc-[0-9a-f]{20,}|tvly-[A-Za-z0-9]{20,}|sk-[A-Za-z0-9]{20,}|AKIA[A-Z0-9]{16})['\"]")
hits = []
for base in ("tools", "plugins"):
    for dp, _, fs in os.walk(os.path.join(root, base)):
        for f in fs:
            if f.endswith(".ts"):
                p = os.path.join(dp, f)
                for i, line in enumerate(open(p), 1):
                    if pat.search(line):
                        hits.append(f"{os.path.relpath(p, root)}:{i}")
if hits:
    print("  HARDCODED KEYS in source:", *hits, sep="\n    ")
    print("  -> move to env (process.env) and rotate")
    sys.exit(1)
print("  no hardcoded keys in tools/plugins")
EOF
[ $? -ne 0 ] && FAIL=1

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

echo "=== 8. Index size vs max (consolidation) ==="
python3 - "$CFG/memory/index/index.md" <<'EOF'
import sys
MAX = 60
lines = [l for l in open(sys.argv[1]).read().splitlines() if l.strip() and not l.startswith("---")]
n = len(lines)
print(f"  index.md: {n} content lines (max {MAX})")
sys.exit(1 if n > MAX else 0)
EOF
[ $? -ne 0 ] && { echo "  -> index exceeded max: consolidate (move stable rows to core/, volatile to cycle log)"; FAIL=1; }

echo "=== 8b. Supersystem (system-as-element) in context ==="
python3 - "$CFG" <<'EOF'
import json, os, re, sys
cfg = sys.argv[1]
txt = open(os.path.join(cfg, "opencode.jsonc")).read()
txt = re.sub(r"/\*.*?\*/", "", txt, flags=re.S)
txt = re.sub(r"(?m)^\s*//.*$", "", txt)
data = json.loads(txt)
instr = data.get("instructions", [])
sup = os.path.join(cfg, "memory", "core", "supersystem.md")
idx = os.path.join(cfg, "memory", "index", "index.md")
ok = True
if not os.path.exists(sup):
    print(f"  FAIL: supersystem missing: {sup}"); ok = False
if not any(s == sup for s in instr):
    print(f"  FAIL: supersystem not in instructions"); ok = False
if any(s == idx for s in instr):
    print(f"  FAIL: index still injected in instructions (should be on demand only)"); ok = False
if not ok:
    sys.exit(1)
# O(1) size check: supersystem must not grow with node count
lines = [l for l in open(sup).read().splitlines() if l.strip() and not l.startswith("---")]
n = len(lines)
print(f"  supersystem.md: {n} content lines (max 60), injected, index NOT injected")
sys.exit(1 if n > 60 else 0)
EOF
[ $? -ne 0 ] && { echo "  -> supersystem check FAIL"; FAIL=1; }

echo "=== 9. Search log quality (feedback loop) ==="
if [ -f "$CFG/memory/stats/search.log" ]; then
python3 - "$CFG/memory/stats/search.log" <<'EOF'
import json, sys
rows = [json.loads(l) for l in open(sys.argv[1]) if l.strip()]
total = len(rows)
hits = sum(1 for r in rows if r.get("hits", 0) > 0)
if total == 0:
    print("  no searches logged yet"); sys.exit(0)
miss = total - hits
print(f"  {total} searches, {hits} with hits ({100*hits//total}%), {miss} empty")
sys.exit(1 if (total >= 10 and miss > total // 2) else 0)
EOF
[ $? -ne 0 ] && { echo "  -> >50% empty searches: memory may lack relevant nodes"; FAIL=1; }
else
  echo "  no search log yet (first search will create it)"
fi

echo "=== 10. Memory is git-versioned (ECO/traceability) ==="
if [ -d "$CFG/memory/.git" ]; then
  cd "$CFG/memory"
  UNCOMMITTED=$(git status --porcelain | grep -v "^??" | wc -l)
  if [ "$UNCOMMITTED" -gt 0 ]; then
    echo "  UNCOMMITTED memory changes (modifications) — commit at end of wave"
    echo "  -> run: cd ~/.config/opencode/memory && git add -A && git commit -m \"wave N\""
    FAIL=1
  else
    N=$(git log --oneline | wc -l)
    echo "  memory git OK: $N snapshots, working tree clean (stats/ ignored)"
  fi
else
  echo "  memory NOT git-versioned — init: cd ~/.config/opencode/memory && git init && git add -A && git commit"
  FAIL=1
fi

if [ $FAIL -eq 0 ]; then
  echo "ALL CHECKS PASSED"
else
  echo "FAILURES PRESENT"
fi
exit $FAIL
