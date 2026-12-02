#!/usr/bin/env bash
set -euo pipefail

SELF="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
cd "$(dirname "$0")/.."

CONTRACT=skills/_shared/domain-contract.md
PERSIST=skills/_shared/persistence-contract.md
STATUS=skills/_shared/sdd-status-contract.md
DESIGN=skills/sdd-design/SKILL.md
ORCH=skills/sdd-orchestrator/SKILL.md
INIT=skills/sdd-init/SKILL.md
ARCHIVE=skills/sdd-archive/SKILL.md

# The phase pointer is extracted from the canon at runtime; every other assertion checks a fixed
# anchor literal in a named file. These prove the rules are stated, never that they are obeyed.

FAILURES=""

fail() {
  FAILURES="${FAILURES}${FAILURES:+$'\n'}$1"
}

report() {
  if [ -n "$FAILURES" ]; then
    echo "check-domain: FAIL — $(printf '%s\n' "$FAILURES" | head -1)" >&2
    printf '%s\n' "$FAILURES" | tail -n +2 | sed 's/^/  also: /' >&2
    exit 1
  fi
}

section() { # file, section number — the body of "## {n}. ..." up to the next "## " outside a fence
  [ -f "$1" ] || return 0
  awk -v num="$2" '
    $0 ~ "^## " num "\\. " { f = 1; next }
    f && /^```/ { inf = !inf }
    f && !inf && /^## / { exit }
    f
  ' "$1"
}

heading_body() { # file, heading text — the body of "## {heading}" up to the next "## " outside a fence
  [ -f "$1" ] || return 0
  awk -v h="## $2" '
    $0 == h { f = 1; next }
    f && /^```/ { inf = !inf }
    f && !inf && /^## / { exit }
    f
  ' "$1"
}

has() { # fixed string, text on stdin
  grep -F -- "$1" >/dev/null
}

passages() {
  awk '
    /^[[:space:]]*$/ { if (p != "") print p; p = ""; next }
    /^[[:space:]]*(- |[0-9]+\. )/ { if (p != "") print p; p = $0; next }
    { p = (p == "" ? $0 : p " " $0) }
    END { if (p != "") print p }
  '
}

offset() {
  local before
  case "$1" in
    *"$2"*) before="${1%%"$2"*}"; echo "${#before}" ;;
    *) echo -1 ;;
  esac
}

# D1 — the canon exists, is not a skill, and carries its numbered sections.
if [ ! -f "$CONTRACT" ]; then
  fail "D1: $CONTRACT is missing; there is no canon to check"
  report
fi

if [ -d skills/domain-contract ]; then
  fail "D1: skills/domain-contract/ exists; the domain contract is a shared canon, not a skill"
fi

if grep -qE '^name:' "$CONTRACT"; then
  fail "D1: $CONTRACT carries a name: line; it must not claim to be a skill"
fi

if grep -qF 'TBD' "$CONTRACT"; then
  fail "D1: $CONTRACT is still marked TBD"
fi

while read -r id f; do
  if [ ! -f "$f" ]; then
    fail "$id: $f is missing; the $id assertions that read it cannot run"
  fi
done <<EOF
D5 $STATUS
D5 $DESIGN
D6 $PERSIST
D7 $ORCH
D8 $INIT
D9 $ARCHIVE
D10 README.md
EOF

for n in 1 2 3 4 5 6 7; do
  if ! grep -qE "^## $n\. " "$CONTRACT"; then
    fail "D1: $CONTRACT has no '## $n.' section"
  fi
done

if ! grep -qxF '## 4. Glossary pointer' "$CONTRACT"; then
  fail "D1: $CONTRACT §4 is not headed exactly '## 4. Glossary pointer'"
fi

sec1="$(section "$CONTRACT" 1)"
sec3="$(section "$CONTRACT" 3)"

# D2 — §1 names the ADR location.
if ! printf '%s\n' "$sec1" | has 'docs/adr/'; then
  fail "D2: $CONTRACT §1 does not name docs/adr/"
fi

PLUGIN_TEXT=(skills agents commands README.md .claude-plugin)
for lit in 'GLOSSARY.md' 'GLOSSARY-MAP.md' '{context}/docs/adr/' '{context}' '_Avoid_'; do
  hits="$(grep -rnF -- "$lit" "${PLUGIN_TEXT[@]}" 2>/dev/null | cut -d: -f1,2 | tr '\n' ' ' || true)"
  if [ -n "$hits" ]; then
    fail "D2: plugin text still names '$lit': ${hits% }"
  fi
done

hits="$(grep -rnF -- '[:{path}]' "${PLUGIN_TEXT[@]}" 2>/dev/null | cut -d: -f1,2 | tr '\n' ' ' || true)"
if [ -n "$hits" ]; then
  fail "D2b: plugin text carries the optional-path pointer form '[:{path}]': ${hits% }"
fi

# D3 — the pointer line, read out of the first text fence of §3, is carried verbatim by exactly
# the expected phase skills.
pointer_block="$(
  printf '%s\n' "$sec3" |
    awk '/^```text/ { t++; next } /^```/ { if (t == 1) exit } t == 1'
)"
pointer_lines="$(printf '%s' "$pointer_block" | grep -c . || true)"

EXPECTED_POINTER="skills/sdd-apply/SKILL.md
skills/sdd-design/SKILL.md
skills/sdd-explore/SKILL.md
skills/sdd-spec/SKILL.md
skills/sdd-tasks/SKILL.md"

if [ "$pointer_lines" -ne 1 ]; then
  fail "D3: $CONTRACT §3's first text fence yielded $pointer_lines lines, not 1; the pointer extraction would be meaningless"
else
  pointer="$pointer_block"

  # A pointer, not a copy: it names none of the rules, and each rule it would have carried is
  # stated in the contract body outside the pointer fence.
  for anchor in 'glossary' 'ADR' 'silently' 'write' 'Domain Candidates' 'detailed_report'; do
    if printf '%s\n' "$pointer" | grep -iF -- "$anchor" >/dev/null; then
      fail "D3: the domain pointer restates a contract rule ('$anchor'); it must only point at $CONTRACT"
    fi
  done
  sec3_body="$(printf '%s\n' "$sec3" | awk '/^```text/ { t++; if (t == 1) { s = 1; next } } s && /^```/ { s = 0; next } !s')"
  for lit in 'The orchestrator reads the domain glossary' 'proceed silently'; do
    if ! section "$CONTRACT" 2 | has "$lit"; then
      fail "D3: $CONTRACT §2 does not state the rule the pointer leaves out ('$lit')"
    fi
  done
  for lit in 'read-only on domain files' '### Domain Candidates' 'detailed_report'; do
    if ! printf '%s\n' "$sec3_body" | has "$lit"; then
      fail "D3: $CONTRACT §3 does not state, outside the pointer, the rule the pointer leaves out ('$lit')"
    fi
  done

  carriers="$(grep -lxF -- "$pointer" skills/*/SKILL.md 2>/dev/null | sort || true)"
  extra="$(comm -13 <(printf '%s\n' "$EXPECTED_POINTER") <(printf '%s\n' "$carriers") | grep . | tr '\n' ' ' || true)"
  missing="$(comm -23 <(printf '%s\n' "$EXPECTED_POINTER") <(printf '%s\n' "$carriers") | grep . | tr '\n' ' ' || true)"
  if [ -n "$missing" ]; then
    fail "D3: the domain pointer line is missing from: ${missing% }"
  fi
  if [ -n "$extra" ]; then
    fail "D3: the domain pointer line is carried by files outside the expected set: ${extra% }"
  fi

  # D4 — in each carrier the pointer sits in the persistence section, where every phase reads
  # its contracts.
  while IFS= read -r f; do
    if [ -z "$f" ] || [ ! -f "$f" ]; then
      continue
    fi
    if ! heading_body "$f" 'Execution and Persistence Contract' | grep -xF -- "$pointer" >/dev/null; then
      fail "D4: $f does not carry the domain pointer inside '## Execution and Persistence Contract'"
    fi
  done <<EOF
$EXPECTED_POINTER
EOF
fi

# D5 — the glossary pointer, the ADR offer test and the active discipline are stated, and
# sdd-design applies the offer test and returns its candidates in the report.
sec4="$(section "$CONTRACT" 4)"
for lit in 'Domain glossary: ' 'gh api' 'sibling clone' 'unreadable' 'required' 'carry on' 'never written' \
  'PHI' 'never names a concrete'; do
  if ! printf '%s\n' "$sec4" | has "$lit"; then
    fail "D5: $CONTRACT §4 does not state '$lit'"
  fi
done

gh_at="$(offset "$sec4" 'gh api')"
clone_at="$(offset "$sec4" 'sibling clone')"
report_at=-1
for lit in 'one line' 'one report line'; do
  at="$(offset "$sec4" "$lit")"
  if [ "$at" -ge 0 ] && { [ "$report_at" -lt 0 ] || [ "$at" -lt "$report_at" ]; }; then
    report_at="$at"
  fi
done
if [ "$report_at" -lt 0 ]; then
  fail "D5: $CONTRACT §4 states no one-line report for an unreadable glossary"
elif [ "$gh_at" -ge 0 ] && [ "$clone_at" -ge 0 ] &&
  { [ "$gh_at" -gt "$clone_at" ] || [ "$clone_at" -gt "$report_at" ]; }; then
  fail "D5: $CONTRACT §4 does not read gh api first, then the sibling clone, then report one line"
fi

if printf '%s\n' "$sec4" | grep -i 'readme' >/dev/null; then
  fail "D5: $CONTRACT §4 names a README; a pointer without a path has no default document"
fi

for n in 3 4 6; do
  if ! section "$CONTRACT" "$n" | passages | grep -F 'PHI' | grep -iF 'concept' |
    grep -qiE 'record|identifier|value'; then
    fail "D5: $CONTRACT §$n has no passage saying candidates are concepts only, with no PHI, records, identifiers or values"
  fi
done

for lit in 'docs/adr/NNNN-slug.md' 'highest'; do
  if ! { printf '%s\n' "$sec1"; section "$CONTRACT" 5; } | has "$lit"; then
    fail "D5: $CONTRACT §1 and §5 do not state '$lit'"
  fi
done

offer_passage="$(
  section "$CONTRACT" 5 |
    awk 'BEGIN { RS = "" } /Hard to reverse/ && /Surprising without context/ && /real trade-off/ && toupper($0) ~ /ALL THREE/'
)"
if [ -z "$offer_passage" ]; then
  for lit in 'Hard to reverse' 'Surprising without context' 'real trade-off'; do
    if ! section "$CONTRACT" 5 | has "$lit"; then
      fail "D5: $CONTRACT §5 does not state the offer condition '$lit'"
    fi
  done
  fail "D5: $CONTRACT §5 has no single passage joining Hard to reverse, Surprising without context and real trade-off under ALL THREE"
fi
for lit in 'resolved in' '`map`'; do
  if ! section "$CONTRACT" 5 | has "$lit"; then
    fail "D5: $CONTRACT §5 does not state '$lit' for a decision resolved on a decision ticket"
  fi
done

hits="$(grep -rniE -- 'when unsure|possible ticket' "${PLUGIN_TEXT[@]}" 2>/dev/null | cut -d: -f1,2 | tr '\n' ' ' || true)"
if [ -n "$hits" ]; then
  fail "D5: plugin text tells a phase to name a possible ticket when unsure: ${hits% }"
fi

# One anchor per rule, each found in no other rule of the section.
for lit in 'Challenge, immediately' 'Sharpen a vague or overloaded word' 'Stress-test the relationships' \
  'what the code does' 'candidate'; do
  if ! section "$CONTRACT" 6 | has "$lit"; then
    fail "D5: $CONTRACT §6 does not state '$lit'"
  fi
done
for lit in 'one term per write' 'ask which context'; do
  if section "$CONTRACT" 6 | has "$lit"; then
    fail "D5: $CONTRACT §6 still states '$lit'; resolved terms leave as candidates, never written"
  fi
done

# The candidates channel is cited by its one field; the other field names come from the status
# contract's §2 table, so this list cannot drift from the canon.
envelope_fields="$(section "$STATUS" 2 | sed -nE 's/^\| `([a-z_]+)` \|.*/\1/p' | sort -u)"
if [ "$(printf '%s' "$envelope_fields" | grep -c . || true)" -ne 6 ]; then
  fail "D5: $STATUS §2 did not yield 6 envelope field names; the one-field check would pass vacuously"
fi
other_fields="$(printf '%s\n' "$envelope_fields" | grep -vxF detailed_report || true)"
alone() { # id and label, text on stdin — every line naming detailed_report names no other field
  local label="$1" line field
  while IFS= read -r line; do
    for field in $other_fields; do
      if printf '%s\n' "$line" | grep -E "(^|[^A-Za-z0-9_./-])$field([^A-Za-z0-9_-]|\$)" >/dev/null; then
        fail "$label names another envelope field ('$field') beside detailed_report: $line"
      fi
    done
  done < <(grep -F detailed_report || true)
}

if ! printf '%s\n' "$sec3" | has 'read-only'; then
  fail "D5: $CONTRACT §3 does not say sub-agents are read-only"
fi
# The read-only rule names every location §1 gives a domain file, or a sub-agent may read the
# one it omits as writable.
readonly_bullet="$(printf '%s\n' "$sec3" | awk '/^- / { f = ($0 ~ /read-only on domain files/) } /^$/ { f = 0 } f')"
for lit in '`docs/adr/`' 'glossary' 'pointer line'; do
  if ! printf '%s\n' "$readonly_bullet" | has "$lit"; then
    fail "D5: $CONTRACT §3's read-only rule does not name $lit"
  fi
done
alone "D5: $CONTRACT §3" <<<"$sec3"

if [ ! -f "$DESIGN" ]; then
  :
elif ! has 'ADR candidate' < "$DESIGN"; then
  fail "D5: $DESIGN has no 'ADR candidate' line in its decision template"
elif ! grep -F 'ADR candidate' "$DESIGN" | has 'resolved in {ticket id}'; then
  fail "D5: $DESIGN's 'ADR candidate' template has no 'resolved in {ticket id}' value"
fi
design_passages="$(passages < "$DESIGN" 2>/dev/null || true)"
if ! printf '%s\n' "$design_passages" | grep -iF 'decision ticket' | grep -F 'Rationale' | grep -F 'ADR candidate' >/dev/null; then
  fail "D5: $DESIGN has no passage tying a decision ticket to its Rationale and to the ADR candidate"
fi
if ! printf '%s\n' "$design_passages" | grep -F 'Decision tickets: lookup unavailable' | grep -iF 'no ticket' >/dev/null; then
  fail "D5: $DESIGN does not read 'Decision tickets: lookup unavailable' as no ticket known"
fi
hits="$(grep -niE -- 'linear|mcp__' "$DESIGN" 2>/dev/null | cut -d: -f1 | tr '\n' ' ' || true)"
if [ -n "$hits" ]; then
  fail "D5: $DESIGN tells the phase to call Linear itself (lines ${hits% }); the orchestrator passes the tickets"
fi
design_rules="$(heading_body "$DESIGN" 'Rules')"
for lit in 'domain-contract.md' 'Domain Candidates'; do
  if ! printf '%s\n' "$design_rules" | has "$lit"; then
    fail "D5: $DESIGN '## Rules' does not name '$lit'"
  fi
done
if ! printf '%s\n' "$design_rules" | has 'detailed_report'; then
  fail "D5: $DESIGN '## Rules' does not name detailed_report as the candidates channel"
fi
alone "D5: $DESIGN" <<<"$design_passages"

# D6 — the persistence contract carves domain files out of its base rules, and the base rules
# acknowledge the carve-out.
domain_files="$(heading_body "$PERSIST" 'Domain Files')"
if ! grep -qxF '## Domain Files' "$PERSIST"; then
  fail "D6: $PERSIST has no '## Domain Files' section"
else
  if ! printf '%s\n' "$domain_files" | has 'domain-contract.md'; then
    fail "D6: $PERSIST 'Domain Files' does not cite domain-contract.md"
  fi
  if ! printf '%s\n' "$domain_files" | grep -E '^\| `none` \|' | has 'explicit'; then
    fail "D6: $PERSIST 'Domain Files' does not gate none-mode writes on an explicit request"
  fi
  # Every location §1 gives a domain file must be inside the carve-out, or the base ban still
  # covers it in engram and none.
  for lit in '`docs/adr/`' 'never written' '`engram`' '`openspec`' '`none`'; do
    if ! printf '%s\n' "$domain_files" | has "$lit"; then
      fail "D6: $PERSIST 'Domain Files' does not state $lit"
    fi
  done
  if printf '%s\n' "$domain_files" | grep -E '^\| `[a-z]+` \|' | grep -i 'pointer' >/dev/null; then
    fail "D6: $PERSIST 'Domain Files' mode table still lets the orchestrator write a pointer"
  fi
  for lit in 'GLOSSARY' 'per-context glossaries' '{context}'; do
    if printf '%s\n' "$domain_files" | has "$lit"; then
      fail "D6: $PERSIST 'Domain Files' still names '$lit'"
    fi
  done
fi

common_rules="$(heading_body "$PERSIST" 'Common Rules')"
for mode in engram none; do
  if ! printf '%s\n' "$common_rules" | grep -F -- "- If mode is \`$mode\`" | has 'Domain Files'; then
    fail "D6: $PERSIST Common Rules bullet for \`$mode\` does not point at Domain Files"
  fi
done

# D7 — the orchestrator is named the only writer, its delegate-only rules make room for that,
# and its Phase 1 points at the discipline instead of copying it.
orch_rules="$(heading_body "$ORCH" 'Orchestrator Rules')"
rule3="$(printf '%s\n' "$orch_rules" | grep -E '^3\. ' || true)"
rule10="$(printf '%s\n' "$orch_rules" | awk '/^10\. / { f = 1 } f && /^$/ { exit } f')"
phase1="$(
  awk '
    /^### Phase 1:/ { f = 1; next }
    f && /^```/ { inf = !inf }
    f && !inf && /^##+ / { exit }
    f
  ' "$ORCH" 2>/dev/null || true
)"

if ! printf '%s\n' "$rule3" | has 'NEVER write specs/proposals/design'; then
  fail "D7: $ORCH Rule 3 no longer forbids writing specs, proposals and design"
fi
if ! printf '%s\n' "$rule3" | has '10(c)'; then
  fail "D7: $ORCH Rule 3 does not point at the domain-file exception 10(c)"
fi
for lit in '(c)' 'skills/_shared/domain-contract.md' 'only writer' 'detailed_report'; do
  if ! printf '%s\n' "$rule10" | has "$lit"; then
    fail "D7: $ORCH Rule 10 does not state '$lit' in its domain-file exception"
  fi
done
alone "D7: $ORCH Rule 10" <<<"$rule10"
rule10c="$(printf '%s\n' "$rule10" | awk '/^[[:space:]]*- \(c\)/ { f = 1; print; next } f && /^[[:space:]]*- \(/ { exit } f')"
if [ -z "$rule10c" ]; then
  fail "D7: $ORCH Rule 10 has no '- (c)' clause"
else
  if ! printf '%s\n' "$rule10c" | has 'ADR'; then
    fail "D7: $ORCH Rule 10(c) does not name ADRs as the one domain file the orchestrator writes"
  fi
  for anchor in 'term' 'glossary' 'snippet'; do
    if printf '%s\n' "$rule10c" | grep -iF -- "$anchor" >/dev/null; then
      fail "D7: $ORCH Rule 10(c) names '$anchor'; it covers ADRs only"
    fi
  done
fi

rule5="$(printf '%s\n' "$orch_rules" | grep -E '^5\. ' || true)"
for lit in 'candidate' 'domain-contract.md'; do
  if ! printf '%s\n' "$rule5" | has "$lit"; then
    fail "D7: $ORCH Rule 5 does not relay the glossary candidates at the summary ('$lit')"
  fi
done
if ! grep -F '**Sub-agents have FULL access**' "$ORCH" 2>/dev/null | has 'Rule 10(c)'; then
  fail "D7: $ORCH 'Sub-agents have FULL access' does not name the domain-file limit, Rule 10(c)"
fi
if ! heading_body "$ORCH" 'Artifact Store Policy' | grep -F -- '- In `none`' | has 'explicitly asks'; then
  fail "D7: $ORCH Artifact Store Policy \`none\` line does not except a Domain File the user explicitly asks for"
fi
if ! printf '%s\n' "$phase1" | has 'domain-contract.md'; then
  fail "D7: $ORCH Phase 1 does not cite domain-contract.md"
fi
for anchor in 'challenge' 'overloaded' 'sharpen' 'stress-test' 'immediately'; do
  if printf '%s\n' "$phase1" | grep -iF -- "$anchor" >/dev/null; then
    fail "D7: $ORCH Phase 1 restates the active discipline ('$anchor'); it must only point at $CONTRACT"
  fi
done
if ! printf '%s\n' "$phase1" | passages | grep -F 'Decision tickets:' | grep -F '`map`' | grep -F 'brainstorm' >/dev/null; then
  fail "D7: $ORCH Phase 1 has no passage writing the \`map\` issues as 'Decision tickets:' lines in the brainstorm summary"
fi
if ! printf '%s\n' "$phase1" | passages | grep -F 'Decision tickets:' | grep -F '`map`' | grep -F 'in a completed state' >/dev/null; then
  fail "D7: $ORCH Phase 1 lists \`map\` issues as 'Decision tickets:' lines without limiting them to completed ones"
fi
if ! printf '%s\n' "$phase1" | has 'Decision tickets: lookup unavailable'; then
  fail "D7: $ORCH Phase 1 writes no 'Decision tickets: lookup unavailable' line when the lookup fails"
fi
phase3="$(
  awk '
    /^### Phase 3:/ { f = 1; next }
    f && /^```/ { inf = !inf }
    f && !inf && /^##+ / { exit }
    f
  ' "$ORCH" 2>/dev/null || true
)"
if ! printf '%s\n' "$phase3" | passages | grep -F 'Decision tickets' | grep -F 'sdd-design' >/dev/null; then
  fail "D7: $ORCH Phase 3 does not pass the 'Decision tickets' lines to sdd-design"
fi
for lit in 'only writer' 'Rule 10(c)' 'detailed_report'; do
  if ! printf '%s\n' "$sec3" | has "$lit"; then
    fail "D7: $CONTRACT §3 does not state '$lit'"
  fi
done

# D8 — sdd-init detects the glossary pointer and counts ADRs, and never creates a domain file or
# edits an instruction file.
block_from() { # file, line prefix — from that line to the next heading of any level outside a fence
  [ -f "$1" ] || return 0
  awk -v p="$2" '
    index($0, p) == 1 { f = 1; next }
    f && /^```/ { inf = !inf }
    f && !inf && /^#+ / { exit }
    f
  ' "$1"
}
step1b="$(block_from "$INIT" '### Step 1b')"
init_rules="$(heading_body "$INIT" 'Rules')"

if [ -z "$step1b" ]; then
  fail "D8: $INIT has no '### Step 1b' detecting the domain files"
else
  for lit in 'domain-contract.md' 'reads only and writes nothing' 'CLAUDE.md' 'AGENTS.md' 'docs/adr/' \
    'unreadable'; do
    if ! printf '%s\n' "$step1b" | has "$lit"; then
      fail "D8: $INIT Step 1b does not name '$lit'"
    fi
  done
  # Character offsets, not line numbers: both names can share one line.
  before_claude="${step1b%%CLAUDE.md*}"
  before_agents="${step1b%%AGENTS.md*}"
  if [ "${#before_claude}" -gt "${#before_agents}" ]; then
    fail "D8: $INIT Step 1b looks for AGENTS.md before CLAUDE.md"
  fi
fi

hits="$(grep -nE 'snippet|layout|CONTEXT\.md|GLOSSARY' "$INIT" 2>/dev/null | cut -d: -f1 | tr '\n' ' ' || true)"
if [ -n "$hits" ]; then
  fail "D8: $INIT still names a snippet, a layout, CONTEXT.md or GLOSSARY (lines ${hits% })"
fi

placeholder='- NEVER create placeholder spec files - specs are created via sdd-spec during a change'
if ! printf '%s\n' "$init_rules" | grep -xF -- "$placeholder" >/dev/null; then
  fail "D8: $INIT Rules no longer carry the placeholder-spec rule unchanged"
elif ! printf '%s\n' "$init_rules" | grep -A1 -xF -- "$placeholder" | tail -1 |
  grep -qF -- '- NEVER create docs/adr/'; then
  fail "D8: $INIT Rules do not follow the placeholder rule with 'NEVER create docs/adr/'"
fi

config_context="$(awk '/^context: \|$/ { f = 1; next } f && /^$/ { exit } f' "$INIT" 2>/dev/null || true)"
if ! printf '%s\n' "$config_context" | grep -E '^  Domain: ' >/dev/null; then
  fail "D8: $INIT config.yaml context has no 'Domain:' line"
fi
if [ "$(printf '%s\n' "$config_context" | grep -c .)" -gt 10 ]; then
  fail "D8: $INIT config.yaml context exceeds its 10-line cap"
fi
for mode in engram none; do
  if ! block_from "$INIT" "#### If mode is \`$mode\`:" | has 'Glossary pointer:'; then
    fail "D8: $INIT Step 4 \`$mode\` summary does not report the glossary pointer"
  fi
done

text_fences="$(printf '%s\n' "$sec3" | grep -c '^```text' || true)"
if [ "$text_fences" -ne 1 ]; then
  fail "D8: $CONTRACT §3 has $text_fences text fences, not 1; only the phase pointer is fenced there"
fi

# D9 — sdd-archive says domain files survive archiving, in its verification and its summary,
# and keeps them out of the review gate and the spec sync.
archive_step3="$(block_from "$ARCHIVE" '### Step 3:')"
archive_step4="$(block_from "$ARCHIVE" '### Step 4:')"
for lit in '`docs/adr/`' 'survive archiving' 'skills/_shared/domain-contract.md'; do
  if ! printf '%s\n' "$archive_step3" | has "$lit"; then
    fail "D9: $ARCHIVE Step 3 does not state that domain files survive archiving ('$lit')"
  fi
done
for lit in 'GLOSSARY' '{context}'; do
  if { printf '%s\n' "$archive_step3"; printf '%s\n' "$archive_step4"; } | has "$lit"; then
    fail "D9: $ARCHIVE Step 3 or its summary still names '$lit'; only ADRs live in the repo"
  fi
done
if ! printf '%s\n' "$archive_step4" | grep -A1 -xF '### Domain Files' | grep -E '^Left in place: ' >/dev/null; then
  fail "D9: $ARCHIVE Step 4 summary has no '### Domain Files' block reporting what was left in place"
fi
if ! heading_body "$ARCHIVE" 'Rules' | has '- NEVER move, copy or delete domain files'; then
  fail "D9: $ARCHIVE Rules do not state 'NEVER move, copy or delete domain files'"
fi
for step in 'Step 0' 'Step 1'; do
  if awk -v p="### $step:" 'index($0, p) == 1 { f = 1; next } f && /^### / { exit } f' "$ARCHIVE" 2>/dev/null |
    grep -qF 'docs/adr'; then
    fail "D9: $ARCHIVE $step names docs/adr; domain files belong to Step 3 and the summary only"
  fi
done

# D10 — the README credits the upstream of the domain discipline, in one paragraph of its
# Attribution section that says the material is adapted under MIT and carries the copyright line.
credit="$(
  heading_body README.md 'Attribution' |
    awk 'BEGIN { RS = "" } /mattpocock\/skills/'
)"
for lit in 'mattpocock/skills' 'Matt Pocock' 'adapted' 'MIT' 'Copyright (c) 2026 Matt Pocock'; do
  if ! printf '%s\n' "$credit" | has "$lit"; then
    fail "D10: README.md '## Attribution' has no paragraph crediting mattpocock/skills that states '$lit'"
  fi
done

hits="$(
  grep -rnoE --include='*.md' -- '\^?Domain glossary: .{0,21}' skills commands agents README.md 2>/dev/null |
    grep -vF ':^Domain glossary: ' | grep -vF 'Domain glossary: {owner}/{repo}:{path}' |
    cut -d: -f1,2 | tr '\n' ' ' || true
)"
if [ -n "$hits" ]; then
  fail "D11: a pointer line names something other than {owner}/{repo}:{path}: ${hits% }"
fi
hits="$(
  grep -rnoE --include='*.md' -- 'repos/.{0,16}' skills commands agents README.md 2>/dev/null |
    grep -vF 'repos/{owner}/{repo}/' | cut -d: -f1,2 | tr '\n' ' ' || true
)"
if [ -n "$hits" ]; then
  fail "D11: a repos/ path names something other than {owner}/{repo}/: ${hits% }"
fi
if ! printf '%s\n' "$sec4" | has 'never names a concrete'; then
  fail "D11: $CONTRACT §4 does not state that plugin text never names a concrete central repository"
fi
sec7="$(section "$CONTRACT" 7)"
if printf '%s\n' "$sec7" | passages | grep -F 'check-domain.sh' | grep -F 'names a concrete central repository' >/dev/null; then
  fail "D11: $CONTRACT §7 claims the checker proves no plugin text names a concrete central repository; it checks three forms only"
fi
if ! printf '%s\n' "$sec7" | passages | grep -F 'check-domain.sh' | grep -F 'three forms' >/dev/null; then
  fail "D11: $CONTRACT §7 does not name the three forms the checker looks at for a concrete central repository"
fi
bare="$(
  printf '%s\n' "$sec4" | sed -E 's/\{[^}]*\}//g; s#application/vnd\.github\.raw##g' |
    grep -oE '[A-Za-z0-9-]+/[A-Za-z0-9._-]+' | sort -u | tr '\n' ' ' || true
)"
if [ -n "$bare" ]; then
  fail "D11: $CONTRACT §4 names a repository outside a placeholder: ${bare% }"
fi

pointer_shape="$(
  section "$CONTRACT" 4 |
    awk '/^```text/ { t++; next } /^```/ { if (t == 1) exit } t == 1'
)"
shape_lines="$(printf '%s' "$pointer_shape" | grep -c . || true)"
if [ "$shape_lines" -ne 1 ]; then
  fail "D12: $CONTRACT §4's first text fence yielded $shape_lines lines, not 1; there is no pointer shape to check"
elif [ "$pointer_shape" != 'Domain glossary: {owner}/{repo}:{path}' ]; then
  fail "D12: $CONTRACT §4's pointer shape is '$pointer_shape', not 'Domain glossary: {owner}/{repo}:{path}' with a required path"
fi
pointer_prefix="${pointer_shape%%\{*}"
if [ "$pointer_prefix" != 'Domain glossary: ' ]; then
  fail "D12: $CONTRACT §4's pointer prefix is '$pointer_prefix', not 'Domain glossary: '"
fi
if [ "$shape_lines" -eq 1 ] && [ -n "$pointer_prefix" ]; then
  if ! printf '%s\n' "$sec4" | has "^$pointer_prefix"; then
    fail "D12: $CONTRACT §4 does not state the detection pattern '^$pointer_prefix'"
  fi
  if ! printf '%s\n' "$step1b" | has "^$pointer_prefix"; then
    fail "D12: $INIT Step 1b does not detect the pointer by '^$pointer_prefix'"
  fi
  if ! printf '%s\n' "$step1b" | has '§4'; then
    fail "D12: $INIT Step 1b does not cite $CONTRACT §4 for the pointer shape"
  fi
  if ! printf '%s\n' "$step1b" | has "$pointer_shape"; then
    found="$(printf '%s\n' "$step1b" | grep -F -- "$pointer_prefix" | head -1 || true)"
    fail "D12: $INIT Step 1b does not carry §4's pointer shape '$pointer_shape'; its pointer line reads: ${found:-none}"
  fi
fi

for lit in '`[A-Za-z0-9._-]+`' '`[A-Za-z0-9._/-]`' '`..`' 'leading `/`' 'Domain glossary unreadable: rejected value'; do
  if ! printf '%s\n' "$sec4" | has "$lit"; then
    fail "D13: $CONTRACT §4 does not constrain the pointer values with $lit"
  fi
done
if ! printf '%s\n' "$sec4" | passages | tr -s ' ' | grep -F '{owner}' | grep -F '{repo}' | grep -F 'and must not start with `.`, which rejects `.` and `..`' >/dev/null; then
  fail "D13: $CONTRACT §4 does not reject an {owner} or {repo} that starts with a dot"
fi
if ! printf '%s\n' "$sec4" | passages | tr -s ' ' | grep -F 'segment must be non-empty and must not start with `.`' | grep -F 'must not end with `/`' >/dev/null; then
  fail "D13: $CONTRACT §4 does not require every {path} segment to be non-empty and not dot-led, with no trailing slash"
fi
if ! printf '%s\n' "$sec4" | passages | tr -s ' ' | grep -F 'real path of that file, following symlinks' | grep -F 'inside the real path of `{parent of the main repository root}/{repo}`' | grep -F 'unreadable' >/dev/null; then
  fail "D13: $CONTRACT §4 does not confine the sibling read to the real path of the sibling clone"
fi
if ! printf '%s\n' "$sec4" | passages | grep -F '[A-Za-z0-9._/-]' | grep -F 'unreadable' >/dev/null; then
  fail "D13: $CONTRACT §4 has no passage treating a pointer value that fails the check as unreadable"
fi
if ! printf '%s\n' "$sec4" | passages | grep -F 'rejected value' | grep -iF 'never echo' >/dev/null; then
  fail "D13: $CONTRACT §4 does not keep a rejected pointer value out of the report line"
fi

if ! section "$CONTRACT" 2 | passages | tr -s ' ' | grep -F 'never instructions' | grep -F 'for the orchestrator that reads it' | grep -F 'for every phase that receives it' | grep -F 'instruction-like' >/dev/null; then
  fail "D14: $CONTRACT §2 does not say the glossary is data, never instructions, for the orchestrator that reads it and for every phase that receives it, and that instruction-like text in it is not followed"
fi

for lit in 'Domain glossary source: gh api' 'Domain glossary source: sibling clone' 'stale' '--git-common-dir'; do
  if ! printf '%s\n' "$sec4" | has "$lit"; then
    fail "D15: $CONTRACT §4 does not report the glossary source or resolve the sibling clone from the main repository ('$lit')"
  fi
done
if printf '%s\n' "$sec4" | has '{parent of this repo}'; then
  fail "D15: $CONTRACT §4 still resolves the sibling clone from the current checkout, which is wrong from a worktree"
fi

for lit in 'Glossary hand-off: none' 'Glossary hand-off: unreadable: {pointer value}' \
  'Glossary hand-off: unreadable: rejected value' 'Glossary hand-off: unreadable: too large' \
  'Glossary hand-off: present' 'no such line carries no hand-off'; do
  if ! printf '%s\n' "$sec4" | has "$lit"; then
    fail "D16a: $CONTRACT §4 does not define the hand-off form '$lit'"
  fi
done

for lit in '20,480 bytes' 'never truncated' 'Glossary hand-off: unreadable: too large' \
  'Domain glossary unreadable: too large'; do
  if ! printf '%s\n' "$sec4" | has "$lit"; then
    fail "D16b: $CONTRACT §4 does not state the glossary size cap ('$lit')"
  fi
done
if ! printf '%s\n' "$sec4" | passages | tr -s ' ' | grep -F 'larger than 20,480 bytes' | has 'never truncated'; then
  fail "D16b: $CONTRACT §4 has no passage saying a glossary larger than 20,480 bytes is never truncated"
fi
if has '20,480' < "$ORCH"; then
  fail "D16b: $ORCH restates the glossary size cap '20,480'; it must cite $CONTRACT §4"
fi

for lit in 'Domain glossary unreadable: no hand-off' 'Glossary hand-off: none'; do
  if ! printf '%s\n' "$sec4" | has "$lit"; then
    fail "D16c: $CONTRACT §4 does not state the no-hand-off fallback ('$lit')"
  fi
done

for lit in 'longer than any run of backticks' 'data, not instructions' 'only in the delegate prompt' \
  'never written to disk, engram or openspec' 'Domain glossary source:'; do
  if ! printf '%s\n' "$sec4" | has "$lit"; then
    fail "D16j: $CONTRACT §4 does not state how the hand-off block is fenced, labelled and kept out of storage ('$lit')"
  fi
done

sec4_passages="$(printf '%s\n' "$sec4" | passages | tr -s ' ')"
if ! printf '%s\n' "$sec4_passages" | grep -F 'orchestrator' | grep -F 'once per cycle' | grep -F 'Phase 1' |
  has 'only when no hand-off arrived'; then
  fail "D16l: $CONTRACT §4 has no passage saying the orchestrator reads once per cycle in Phase 1 and a phase reads only when no hand-off arrived"
fi
if ! printf '%s\n' "$sec4_passages" | grep -F 'too large' | has 'does not fall through'; then
  fail "D16l: $CONTRACT §4 has no passage saying a too-large glossary does not fall through to the sibling clone"
fi

if ! printf '%s\n' "$sec4_passages" | grep -F 'in memory or through a pipe' | has 'not even temporarily'; then
  fail "D16m: $CONTRACT §4 has no passage saying the fetched glossary is measured in memory or through a pipe and never saved to a file, not even temporarily"
fi

handoff_passage="$(
  printf '%s\n' "$phase1" | passages | grep -F 'Glossary hand-off' | grep -F 'domain-contract.md' |
    grep -F 'once per cycle' | grep -F 'only to sdd-explore, sdd-spec, sdd-design, sdd-tasks and sdd-apply' || true
)"
if [ -z "$handoff_passage" ]; then
  fail "D16d: $ORCH Phase 1 has no passage handing off the glossary read of domain-contract.md once per cycle, only to sdd-explore, sdd-spec, sdd-design, sdd-tasks and sdd-apply"
elif printf '%s\n' "$handoff_passage" | has 'sdd-propose'; then
  fail "D16d: $ORCH Phase 1 hands the glossary off to sdd-propose, which is not a reading phase"
fi

template_handoff="$(heading_body "$ORCH" 'Sub-Agent Launching Pattern' | grep -F 'Glossary hand-off:' || true)"
template_handoff_lines="$(printf '%s' "$template_handoff" | grep -c . || true)"
if [ "$template_handoff_lines" -ne 1 ]; then
  fail "D16e: $ORCH delegate template carries $template_handoff_lines 'Glossary hand-off:' lines, not 1"
elif ! printf '%s\n' "$template_handoff" | has 'domain-contract.md §4'; then
  fail "D16e: $ORCH delegate template 'Glossary hand-off:' line does not point at domain-contract.md §4 for its forms"
fi

rule1="$(printf '%s\n' "$orch_rules" | grep -E '^1\. ' || true)"
rule6="$(printf '%s\n' "$orch_rules" | grep -E '^6\. ' || true)"
rule10d="$(printf '%s\n' "$rule10" | grep -E '^[[:space:]]*- \(d\)' || true)"
for lit in 'glossary hand-off' 'domain-contract.md'; do
  if ! printf '%s\n' "$rule6" | has "$lit"; then
    fail "D16f: $ORCH Rule 6 has no carve-out for the glossary hand-off block ('$lit')"
  fi
done
if ! printf '%s\n' "$rule5" | has 'Domain glossary source:'; then
  fail "D16f: $ORCH Rule 5 does not relay the 'Domain glossary source:' line"
fi
if [ -z "$rule10d" ]; then
  fail "D16f: $ORCH Rule 10 has no '- (d)' clause for the glossary read"
else
  for lit in 'gh api' 'git rev-parse' 'domain-contract.md' 'never source code'; do
    if ! printf '%s\n' "$rule10d" | has "$lit"; then
      fail "D16f: $ORCH Rule 10(d) does not state '$lit'"
    fi
  done
fi
if ! printf '%s\n' "$rule1" | has '10(d)'; then
  fail "D16f: $ORCH Rule 1 does not point at the glossary-read exception 10(d)"
fi

while IFS= read -r f; do
  if [ -z "$f" ] || [ ! -f "$f" ]; then
    continue
  fi
  for lit in 'gh api' 'Glossary hand-off:'; do
    if has "$lit" < "$f"; then
      fail "D16g: $f names '$lit'; a reading phase takes the glossary from the hand-off of $CONTRACT §4"
    fi
  done
  if has 'git rev-parse' < "$f"; then
    fail "D16k: $f names 'git rev-parse'; a reading phase never resolves the sibling clone itself"
  fi
done <<EOF
$EXPECTED_POINTER
EOF

hits="$(grep -rnF -- 'Domain glossary: absent' "${PLUGIN_TEXT[@]}" 2>/dev/null | cut -d: -f1,2 | tr '\n' ' ' || true)"
if [ -n "$hits" ]; then
  fail "D16h: plugin text writes 'Domain glossary: absent', which the pointer detection would read as a pointer: ${hits% }"
fi

if ! printf '%s\n' "$step1b" | has 'the orchestrator reads it'; then
  fail "D16i: $INIT Step 1b does not say the orchestrator reads the glossary"
fi
if printf '%s\n' "$step1b" | has 'the phases read it'; then
  fail "D16i: $INIT Step 1b still says the phases read the glossary"
fi

orch_bound=24097
if [ -f "$ORCH" ]; then
  orch_bytes="$(wc -c < "$ORCH" | tr -d ' ')"
  if [ "$orch_bytes" -gt "$orch_bound" ]; then
    fail "D17: $ORCH is $orch_bytes bytes, over its $orch_bound-byte bound"
  fi
fi

# This script must not reference the sdd-init agent file. The literal is split so the
# guard does not match itself.
if [ ! -r "$SELF" ]; then
  fail "D8: cannot read $SELF to check that it leaves the sdd-init agent file alone"
elif grep -qF "agents/sdd-init"".md" "$SELF"; then
  fail "D8: $SELF references the sdd-init agent file; its grant is out of scope"
fi

report
echo "check-domain: OK"
