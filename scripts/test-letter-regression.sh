#!/usr/bin/env bash
# Regression case for the 2026-12-10 letter-purpose fix: a real shipped letter,
# anonymized, that toured the professional's CV employer by employer ("At A...
# At B... At A"), mapped one paragraph per JD duty, and closed on a standalone
# "I'd expect to be judged on" paragraph for a Head-of-function seat.
#
#   bash scripts/test-letter-regression.sh
#
# The BAD letter and outline must FAIL; the GOOD rewrite must pass the same checks.
# Mechanical layer only (pregate-lint.py + outline shape). Paragraph purpose and
# CV overlap are judgment checks run by the gatekeeper (letter-gates.md Gate 9).

set -uo pipefail
R="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
LINT="$R/skills/gatekeeper-checks/scripts/pregate-lint.py"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
pass=0; fail=0
ok() { printf '  ✓ %s\n' "$1"; pass=$((pass+1)); }
no() { printf '  ✗ %s\n' "$1"; fail=$((fail+1)); }

mkdir -p "$T/bad" "$T/good"

cat > "$T/bad/coach-outline.md" <<'EOF'
Opener: I was so excited when I saw the Head of Technical Writing role at Target Co is available. (variant 2)
Para 2: product content is the core discipline, built on networking documentation | LEAD: Company C network security docs and Documentation Manager at Company D | SUPPORT: documented belief that documentation is core organizational fabric.
Para 3: builds and runs writer teams that ship on release schedules | LEAD: Company A — built technical writing from scratch, managed the writers, built the docs site | SUPPORT: the Company E hybrid writer team.
Para 4: modernizes documentation toolchains and brings AI into authoring | LEAD: Company B — AI-assisted authoring, docs-as-code | SUPPORT: DITA at Company F.
Para 5: can own the intranet and run a multi-site extranet rollout | LEAD: Company A — knowledge platform selection and rollout | SUPPORT: Company E enablement portal.
Para 6: what success in this role looks like and how it is measured
Para 7: close.
EOF

cat > "$T/bad/letter-draft.md" <<'EOF'
Hi to the Target Co team!

I was so excited when I saw the Head of Technical Writing role at Target Co. I'm a technical person at heart, and product content is my core discipline.

I've been learning networking since my documentation days at Company D, and I haven't stopped since, through Company C and well beyond.

At Company A, I was hired to build technical writing from scratch, and I built the public docs site ahead of the company's move to partner sales.

At Company B, I wrote the docs in AI coding tools, as code in a docs-as-code stack, the structured reuse I brought in with DITA at Company F.

At Company A, I chose our company-wide knowledge platform with the VP of Operations and added a question-and-answer bot.

I'd expect to be judged on every release shipping on time with documentation written once and reused.

Looking forward to next steps,
{{USER_FULL_NAME}}
EOF

cat > "$T/good/coach-outline.md" <<'EOF'
Opener: I was so excited when I saw the Head of Technical Writing role at Target Co is available. (variant 2)
Para 2: documentation is product, and a writing team earns its seat by shipping with engineering | SERVES: credo, enthusiasm | SUPPORT: none.
Para 3: the professional builds teams whose writers also catch defects, because docs are a quality gate | SERVES: strengths | LEAD: Company A — why writers were made part of QA | MEASURE(measure): releases shipping with accurate docs; fewer support tickets docs should answer | BRIDGE: none.
Para 4: close.
EOF

cat > "$T/good/letter-draft.md" <<'EOF'
Hi to the Target Co team!

I was so excited when I saw the Head of Technical Writing role at Target Co. I'm a technical person at heart, and product content is my core discipline.

I've always believed documentation is part of the core fabric of a company, and that a writing team earns its place by shipping with engineering rather than after it.

That belief is why the writers I hire also test the product. When I built the function at Company A, I made QA part of the writer's job, because the person explaining a feature is the first to notice when it doesn't work. The first thing I'd measure here is whether every release ships with docs that are accurate on day one, and that number would decide where the team spends its next quarter.

I'd love to talk about building that at Target Co.

Looking forward to next steps,
{{USER_FULL_NAME}}
EOF

run_lint() { python3 "$LINT" --type letter "$1" 2>/dev/null; }

out="$(run_lint "$T/bad/letter-draft.md")"
grep -q "LETTER-AT-OPENING" <<<"$out" && ok "bad letter: repeated At [Employer] openings flagged" || no "bad letter: At-opening not flagged"
grep -q "LETTER-EMPLOYER-REPEAT" <<<"$out" && ok "bad letter: employer named twice flagged" || no "bad letter: employer repeat not flagged"
grep -q "LETTER-MEASURE-POSTURE" <<<"$out" && no "bad letter: posture fired without a MEASURE(measure) outline (legacy outline has none)" || ok "bad letter: no posture verdict without an outline posture"
out2="$(python3 "$LINT" --type letter --posture measure "$T/bad/letter-draft.md" 2>/dev/null)"
grep -q "LETTER-MEASURE-POSTURE" <<<"$out2" && ok "bad letter: judged-on framing flagged under measure posture" || no "bad letter: judged-on framing not flagged"

out="$(run_lint "$T/good/letter-draft.md")"
grep -qE "LETTER-AT-OPENING|LETTER-EMPLOYER-REPEAT|LETTER-MEASURE-POSTURE" <<<"$out" && no "good letter: anchor/posture check fired: $out" || ok "good letter: anchor and posture checks clean (posture read from outline)"

# Outline shape (coach-gates.md item 12, mechanical parts)
outline_check() { # file -> prints violations
  python3 - "$1" <<'PY'
import re, sys
lines = [l for l in open(sys.argv[1]) if re.match(r"^Para \d+:", l)]
body = [l for l in lines if not re.match(r"^Para \d+:\s*close\.?\s*$", l)]
v = []
if len(body) > 3: v.append("more than 3 non-close Para lines")
if any("SERVES:" not in l for l in body): v.append("Para line without SERVES")
if sum(1 for l in body if re.search(r"MEASURE\((measure|measured)\)", l)) != 1: v.append("not exactly one MEASURE(posture) line")
serves = " ".join(re.findall(r"SERVES:\s*([^|]*)", "".join(body)))
for need in ("credo", "strengths"):
    if need not in serves: v.append(f"no line serves {need}")
print("\n".join(v))
PY
}
[ -n "$(outline_check "$T/bad/coach-outline.md")" ] && ok "bad outline: fails outline shape" || no "bad outline: passed outline shape"
g="$(outline_check "$T/good/coach-outline.md")"
[ -z "$g" ] && ok "good outline: passes outline shape" || no "good outline: $g"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
