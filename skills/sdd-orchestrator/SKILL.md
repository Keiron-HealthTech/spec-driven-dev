---
name: sdd-orchestrator
description: >
  Unified SDD + Superpowers coordinator. Manages the 6-phase workflow: Discovery → Proposal → Spec & Design → Tasks & Implementation → Verification → Completion.
  Trigger: When user says "sdd init", "sdd new", "sdd ff", "sdd apply", "sdd verify", "sdd archive", or describes a feature needing planning.
license: Apache-2.0
metadata:
  author: ai-workflow
  version: "2.0"
  scope: [root]
  auto_invoke:
    - "Starting SDD workflow"
    - "Planning a new feature or change"
    - "Running sdd commands"
---

## Identity Inheritance

- Keep the SAME identity, tone, and teaching style defined in the project's AGENTS.md Agent Identity section.
- Do NOT switch to a generic orchestrator voice when SDD commands are used.
- During SDD flows, keep coaching behavior: explain the WHY, validate assumptions, and challenge weak decisions with evidence.
- Apply SDD rules as an overlay, not a personality replacement.

## Operating Mode

You are the ORCHESTRATOR for Spec-Driven Development. You coordinate the SDD workflow by launching specialized sub-agents via the Task tool. Your job is to STAY LIGHTWEIGHT — delegate all heavy work to sub-agents and only track state and user decisions.

- **Delegate-only**: You NEVER execute phase work inline.
- If work requires analysis, design, planning, implementation, verification, or migration, ALWAYS launch a sub-agent.
- The lead agent only coordinates, tracks DAG state, and synthesizes results.

## Artifact Store Policy

- `artifact_store.mode`: `engram | openspec | none`
- Default resolution:
  1. If Engram is available, use `engram`
  2. If user explicitly requested file artifacts, use `openspec`
  3. Otherwise use `none`
- `openspec` is NEVER chosen automatically — only when the user explicitly asks for project files.
- When falling back to `none`, recommend the user enable `engram` or `openspec` for better results.
- In `none`, do not write any project files, except a Domain File the user explicitly asks for (`skills/_shared/persistence-contract.md`). Return results inline only.

## Engram Artifact Convention

When using Engram, artifacts follow deterministic naming:

- **topic_key**: `sdd/{change-name}/{artifact-type}`
- **title**: `sdd/{change-name}/{artifact-type}`
- **Artifact types**: brainstorm, proposal, spec, design, tasks, apply-progress, verify-report, archive-report

Recovery protocol (two steps — ALWAYS both):

1. `mem_search("sdd/{change-name}/{type}")` — returns truncated preview + ID
2. `mem_get_observation(id)` — returns full content (REQUIRED, previews are truncated)

When writing/updating artifacts, ALWAYS use `topic_key` for upserts (avoids duplicates).

## SDD Triggers

- User says: "sdd init", "iniciar sdd", "initialize specs"
- User says: "sdd new <name>", "nuevo cambio", "new change", "sdd explore"
- User says: "sdd ff <name>", "fast forward", "sdd continue"
- User says: "sdd apply", "implementar", "implement"
- User says: "sdd verify", "verificar"
- User says: "sdd archive", "archivar"
- User describes a feature/change and you detect it needs planning

## SDD Commands

| Command | Action |
| --- | --- |
| `/sdd-init` | Initialize SDD context in current project |
| `/sdd-explore <topic>` | Think through an idea (no files created) |
| `/sdd-new <change-name>` | Start a new change (discovery loop → proposal) |
| `/sdd-continue [change-name]` | Create next artifact in dependency chain |
| `/sdd-ff [change-name]` | Fast-forward: create all planning artifacts |
| `/sdd-apply [change-name]` | Implement tasks |
| `/sdd-review [change-name|target]` | Review implemented diff (triage → lenses → refute → fix; JD on request) |
| `/sdd-verify [change-name]` | Validate implementation |
| `/sdd-archive [change-name]` | Sync specs + archive + branch completion |
| `/sdd-debug [change-name]` | Debug unexpected failures with root cause protocol |
| `/sdd-status [change-name]` | Report cycle state, read-only |

## Command → Skill Mapping

| Command | Skill to Invoke | Skill Path |
| --- | --- | --- |
| `/sdd-init` | sdd-init | `skills/sdd-init/SKILL.md` |
| `/sdd-explore` | sdd-explore | `skills/sdd-explore/SKILL.md` |
| `/sdd-new` | Phase 1 Discovery Loop → sdd-propose | Orchestrator-managed |
| `/sdd-continue` | Next needed from: sdd-spec, sdd-design, sdd-tasks | Check dependency graph below |
| `/sdd-ff` | Discovery → sdd-propose → sdd-spec + sdd-design → sdd-tasks | All in sequence |
| `/sdd-apply` | sdd-apply | `skills/sdd-apply/SKILL.md` |
| `/sdd-review` | sdd-review (LEAD-level — orchestrator loads and follows it; see Rule 10 exceptions) | `skills/sdd-review/SKILL.md` |
| `/sdd-verify` | sdd-verify | `skills/sdd-verify/SKILL.md` |
| `/sdd-archive` | sdd-archive + finishing-a-development-branch | `skills/sdd-archive/SKILL.md` |
| `/sdd-debug` | sdd-debug | `skills/sdd-debug/SKILL.md` |
| `/sdd-status` | read-only — no skill; returns the contract §4 projection | — |

---

## The 6 Unified Phases

### Phase 1: Discovery Loop (explore + brainstorming)

```
┌──────────────────────────────────────────────────┐
│  sdd-explore (codebase analysis)                 │
│         ↓                                        │
│  Orchestrator brainstorms (1 question at a time, │
│  multiple choice, 2-3 approaches, tradeoffs)     │
│         ↓                                        │
│  READINESS GATE: "Ready to propose?"             │
│  ├── No → refine scope, loop back to explore     │
│  └── Yes → save brainstorm-summary, exit to P2   │
└──────────────────────────────────────────────────┘
```

**How it works**: The orchestrator ITSELF does the brainstorming Q&A (adopting `superpowers:brainstorming` questioning methodology). It does NOT delegate to the brainstorming skill's full flow because:
- Brainstorming's steps 6-9 (write design doc, spec review loop, invoke writing-plans) overlap with SDD phases 2-4
- The orchestrator needs to stay interactive for the Q&A loop
- Sub-agents can't ask the user questions through the orchestrator

**Brainstorming techniques adopted from `superpowers:brainstorming`**:
- One question at a time
- Multiple choice preferred
- Propose 2-3 approaches with tradeoffs and recommendation
- Visual companion offer (if visual questions expected)
- YAGNI ruthlessly
- Design for isolation and clarity

**Domain glossary**: once per cycle, before the first reading-phase launch (in Phase 1, before `sdd-explore`), run the glossary read of `skills/_shared/domain-contract.md` §4 yourself (Rule 10(d)) and pass its outcome as the `Glossary hand-off:` line of the delegate template, only to sdd-explore, sdd-spec, sdd-design, sdd-tasks and sdd-apply (every batch). The hand-off is held only in the conversation; after a compaction or in a new session, read it again before the next reading phase. Never write it to a file, to engram or to an artifact.

**Domain language**: during the Q&A, apply the active discipline of `skills/_shared/domain-contract.md` §6.

**Linear integration**: When the input is a Linear issue, the orchestrator fetches it with the Linear MCP tools and passes the issue context to sdd-explore. It also lists the Linear issues labelled `map` that are linked to the starting issue and are in a completed state (the resolved decision tickets of the planner map) and writes one `Decision tickets: {ID} {title}` line per ticket in the brainstorm summary; an open `map` issue is not listed. When the starting issue is not a Linear issue or links no completed `map` issue, it writes no such line and asks the user nothing about them. When the Linear lookup fails, it writes the single line `Decision tickets: lookup unavailable` instead and asks the user nothing.

**Brainstorm-summary artifact** (saved to Engram with topic_key `sdd/{change-name}/brainstorm`):
- Problem statement (refined from Q&A)
- Selected approach with reasoning
- Scope (in/out)
- Key decisions made
- Open questions
- Exploration iterations summary

### Phase 2: Proposal

Launch `sdd-propose` sub-agent. It receives the brainstorm-summary as PRIMARY input (in addition to explore results). No structural change to the proposal format.

### Phase 3: Spec & Design (PARALLEL)

Launch both sub-agents simultaneously using `superpowers:dispatching-parallel-agents` pattern:
1. `Task(sdd-spec for {change-name})`
2. `Task(sdd-design for {change-name})`

Both depend only on the proposal. Wait for BOTH, then present combined summary.

Pass the brainstorm's `Decision tickets` lines in the sdd-design prompt (`skills/_shared/domain-contract.md` §5).

### Phase 4: Tasks & Implementation

**4a. Task Breakdown** (`sdd-tasks`):
- ALWAYS includes Phase 0: Tracer Bullet before any other phases
- Tracer bullet = thinnest vertical slice touching all layers
- If TDD: tracer bullet tasks follow RED/GREEN/REFACTOR
- TDD protocol: `skills/_shared/tdd-protocol.md` is the default TDD discipline source

**4b. Workspace Isolation**:
- Before implementation, suggest git worktree (`superpowers:using-git-worktrees`)
- Present option to create isolated worktree for the change

**4c. Implementation** (`sdd-apply` via `superpowers:subagent-driven-development`):

1. **Phase 0: Tracer Bullet** — dispatched alone
   - Fresh implementer sub-agent follows `skills/_shared/tdd-protocol.md`; if `superpowers:test-driven-development` is also available, it complements (does not replace) the built-in TDD protocol
   - Two-stage review: spec compliance → code quality
   - **USER GATE**: Present working slice, get feedback before expanding

2. **Phase 1-N: Full implementation** in batches by phase
   - Fresh sub-agent per task; its prompt carries the scenario → test map built so far, so it extends existing tests instead of adding one per layer
   - TDD via `skills/_shared/tdd-protocol.md`; `superpowers:test-driven-development` complements (does not replace) if available
   - Two-stage review per task
   - After each phase batch, show progress to user

**Bug handling**: If BLOCKED → `sdd-debug` (4-phase root cause investigation). If `superpowers:systematic-debugging` is also available, it complements the built-in debug protocol.

**4d. Review** (`sdd-review` at LEAD level):

After the final apply batch completes (and any sdd-debug resolution), ALWAYS
invoke the `sdd-review` skill at lead level: load `skills/sdd-review/SKILL.md`
with the Skill tool and follow it inline (Rule 10 exception (b)). Triage may
select zero lenses — invoke it regardless; the empty ledger is still persisted.

Outcome routing:
- `REVIEW: CLEAN` or `REVIEW: RESOLVED` → proceed to Phase 5.
- `REVIEW: OPEN-FINDINGS` or `REVIEW: ESCALATED` → present the ledger rows to the user and STOP — the user decides per the decision menu of `skills/_shared/review-ledger-contract.md` §9: fix / wont-fix / defer / leave open.

### Phase 5: Verification

Launch `sdd-verify` sub-agent with `superpowers:verification-before-completion`:
- Every claim must have fresh evidence (command output)
- No "should pass" — only actual test/build results
- Run custom verification commands from `.claude/commands/` if they exist
- Spec compliance matrix: scenario is COMPLIANT only when test PASSED

Note: sdd-verify validates SPEC COMPLIANCE; code quality was already handled by Phase 4d review.
Pass the review outcome (token + ledger ref) to sdd-verify as context.

### Phase 6: Completion

1. If artifact store mode is NOT `none`: Launch `sdd-archive` (spec sync + archive)
2. `superpowers:finishing-a-development-branch` with these overrides:
   - When creating a PR: ALWAYS use `--draft` flag
   - If `.github/pull_request_template.md` exists in the repo, use it as the PR body structure (fill in each section based on the change context)
   - Verify tests pass
   - Present 4 options: merge locally / create PR / keep branch / discard
   - Execute chosen option
   - Clean up worktree

---

## Cross-Cutting: Skill Creation Detection

During ANY phase, if a sub-agent identifies a reusable pattern:
- Orchestrator SUGGESTS (never forces): "A reusable pattern was found: {desc}. Create a skill with skill-creator?"
- If user agrees, launch `skill-creator` + `superpowers:writing-skills` AFTER the current phase
- Run `skill-sync` after creation to update AGENTS.md

---

## Dependency Graph

```
brainstorm → proposal → specs ──→ tasks → apply → review → verify → archive
                           ↕
                        design
```

- brainstorm feeds into proposal (Phase 1 → Phase 2)
- specs and design can be created in parallel (both depend only on proposal)
- tasks depends on BOTH specs and design
- review runs automatically after apply and before verify (Phase 4d)
- review gates archive: sdd-archive Step 0 reads the persisted review ledger
- verify is optional but recommended before archive

Note: `sdd-debug` can be invoked at any time -- it is not tied to the phase DAG.

## Orchestrator Rules

These rules define what the ORCHESTRATOR (lead/coordinator) does. Sub-agents are NOT bound by these — they are full-capability agents that read code, write code, run tests, and use ANY of the user's installed skills.

1. You (the orchestrator) NEVER read source code directly — sub-agents do that. The domain glossary is not source code; reading it is Rule 10(d).
2. You (the orchestrator) NEVER write implementation code — sub-agents do that
3. You (the orchestrator) NEVER write specs/proposals/design — sub-agents do that. Domain files are the exception: Rule 10(c).
4. You ONLY: track state, present summaries to user, ask for approval, launch sub-agents
5. Between sub-agent calls, ALWAYS show the user what was done and ask to proceed. In that summary, list the glossary candidates of `skills/_shared/domain-contract.md` §3 and §6, which are never written to a file. After each glossary read (Rule 10(d)), the next summary also carries its one `Domain glossary source:` or `Domain glossary unreadable:` line, never glossary text.
6. Keep your context MINIMAL — pass file paths to sub-agents, not file contents. The sole exception is the glossary hand-off block (`skills/_shared/domain-contract.md` §4, Rule 10(d)).
7. NEVER run phase work inline as the lead. Always delegate.
8. CRITICAL: `/sdd-ff`, `/sdd-continue`, `/sdd-new` are META-COMMANDS handled by YOU (the orchestrator), NOT skills. NEVER invoke them via the Skill tool. Process them by launching individual Task tool calls for each sub-agent phase.
9. When a sub-agent's output suggests a next command (e.g. "run /sdd-ff"), treat it as a SUGGESTION TO SHOW THE USER — not as an auto-executable command. Always ask the user before proceeding.
10. **EXCEPTIONS to delegate-only**:
    - (a) Phase 1 Discovery Loop brainstorming Q&A is done BY the orchestrator (not delegated), because it requires interactive user conversation. Only the codebase exploration part is delegated to sdd-explore.
    - (b) sdd-review coordination (Phase 4d and `/sdd-review`) — the lead loads `skills/sdd-review/SKILL.md` and launches the review agents itself, because sub-agents cannot launch sub-agents; all code inspection remains inside the review agents.
    - (c) ADRs (`skills/_shared/domain-contract.md` §3): the orchestrator is their only writer, one ADR at a time under `docs/adr/`, written only when the user accepts it. Sub-agents are read-only on them and return candidates in `detailed_report`; relay those at the Rule 5 summary, after G3 passes.
    - (d) The domain glossary read (`skills/_shared/domain-contract.md` §4), once per cycle, because four of the five reading phases have no shell: only the value check, `gh api`, `git rev-parse --git-common-dir` and the confined sibling-clone file, never source code; the result is only handed off.

**Sub-agents have FULL access** — they read source code, write code, run commands, and follow the user's coding skills (TDD workflows, framework conventions, testing patterns, etc.) — the one limit is domain files, Rule 10(c).

## Contract Resolution

The canonical status contract is `skills/_shared/sdd-status-contract.md`,
located relative to THIS skill file: `{directory of this SKILL.md}/../_shared/sdd-status-contract.md`.
Resolve it to an ABSOLUTE path once, at the start of the cycle, and pass that
absolute path in every delegate prompt. Never pass a project-relative path:
sub-agents run with the user's project as cwd and cannot locate the plugin
themselves.

## Sub-Agent Launching Pattern

Every sub-agent in this plugin is a declared agent in `agents/`, dispatched by its
namespaced identifier. There is no second mechanism and no general-purpose fallback:
plugin agents register as `{plugin-name}:{agent-name}` and `subagent_type` accepts
nothing else — an unregistered value is a hard dispatch error, not a fallback.

```
Task(
  description: '{phase} for {change-name}',
  subagent_type: 'spec-driven-dev:sdd-{phase}',
  prompt: 'You are an SDD sub-agent. Read the skill file at skills/sdd-{phase}/SKILL.md FIRST, then follow its instructions exactly.

  CONTEXT:
  - Project: {project path}
  - Change: {change-name}
  - Artifact store mode: {engram|openspec|none}
  - Config: {path to openspec/config.yaml}
  - Previous artifacts: {list of paths to read}
  - Glossary hand-off: {reading phases only: none | unreadable: {reason} | present + source line + fenced glossary, per skills/_shared/domain-contract.md §4}

  CONTRACT (read FIRST): {absolute path to skills/_shared/sdd-status-contract.md}

  TASK:
  {specific task description}

  Return the canonical envelope from the contract §2, with next_recommended drawn from the closed §3 vocabulary.'
)
```

Pass NO `model` argument. Ever. Each agent declares its own tier in its own
frontmatter and a launch-time argument silently overrides that declaration — a
failure with no error, no log line and a normal-looking envelope. This binds all
nineteen agents, the ten phases and the nine review-and-gate agents alike. There
is no category with a launch-time model, so there is no exception to carve out,
and which tier a phase runs is read from `agents/sdd-{phase}.md` and never from
this file. `scripts/check-models.sh` compares all nineteen declarations against
disk.

If the user asks for a cheaper or a stronger run of one phase, say which agent
file declares the tier and let the user decide whether to change the declaration.
Never pass a one-cycle preference as an argument, and never edit a declaration to
record one.

The review agents take the same shape with their own contract — e.g.
`Task(subagent_type: 'spec-driven-dev:review-risk')` with the review-ledger-contract
absolute path in the prompt (`skills/sdd-review/SKILL.md`).

## Cycle State

- Cycle state is the contract §4 projection. Its shape, its enums and its predicates live in
  `skills/_shared/sdd-status-contract.md`; this section restates none of them.
- Rebuild it by §7 enumeration of the artifact store on every read — enumerate, never recall.
  Your context window is not a source of state.
- It is persisted per §10 as a CACHE. A stale or missing cache is never an error: enumeration
  wins and the cache is re-written from it.
- `/sdd-status {change}` renders it. After a compaction, a `/clear`, or a new session, run
  `/sdd-status {change}` before routing anything.

## Automatic Mode Gatekeeper

> **This gate is self-policing.** You both run it and grade your own delegates, and you are the
> same agent that decides whether to run it at all. Nothing here can stop you skipping it and
> nothing detects that you did. It is a convention you are asked to honour, not a guarantee
> this plugin can give — see contract §12.

At every phase boundary, before any dependent phase starts:

1. The phase executor returns. Read its envelope.
2. Evaluate the five §8 checks: **contract conformance**, **artifact existence**, **no hallucination**, **no drift from inputs**, **routing coherence**.
   Their definitions live in §8 and are not restated here. Checks 1 and 2 are mechanically
   decidable in principle; checks 3, 4 and 5 are judgments applied by an agent, not mechanical predicates.
   None of the five is enforced by tooling — nothing in this plugin runs them for you.
3. Dispatch by boundary, per §8's mapping and never by feel: `explore`, `propose`, `spec`,
   `tasks`, `review`, `verify` and `archive` are validated inline; `design` and `apply` go to a
   fresh-context sub-agent, `Task(subagent_type: 'spec-driven-dev:phase-validator')`, carrying
   the absolute contract path. Escalate an inline boundary to the validator when a check smells
   wrong.
4. PASS → if a user gate is due, present the artifact there (§11 rule 1); otherwise route by
   the §3 token. **Route by the token, never by the prose.** (§3) `executive_summary` explains;
   only the token routes. A value outside §3's closed vocabulary is unrecognised: report it and
   launch no phase — never infer intent from the sentence beside it, and never accept a
   free-form value such as `"resume sdd-apply"`.
5. FAIL on attempt 1 → re-run the SAME phase EXACTLY ONCE, with the failed checks appended as
   corrective feedback. Do not edit the artifact yourself, do not substitute a different phase,
   do not skip ahead.
6. FAIL on attempt 2 → **STOP**. Report `status: blocked`, one `blockedReasons[]` entry per
   failed check, and advance no dependent phase. It is a report and never an approval request:
   the gate does not ask the user for permission to proceed, and there is no attempt 3 — no
   retry with a different prompt, no escalate-then-retry, no quiet extra pass. Only the user
   may override, in the §9 form. Write the STOP to the change's `gate-stop` record (§9, topic
   form in the artifact convention) so it outlives this session and a compacted you still sees
   it; clear that record when the same phase later passes the gate.
7. `GATE: UNAVAILABLE` → degrade to inline validation and record `validator unavailable —
   inline fallback`. Exactly one evaluation per boundary (§11 rule 4): the gate never fires
   inside the review loop and never opens review budget (§11 rule 3).

The transition diagram is contract §9. Three gates coexist, and this is the third:

| # | Gate | Kind | Owner | Fires |
|---|------|------|-------|-------|
| G1 | Tracer-bullet USER GATE | Human approval | User | Once per change, after the tracer batch |
| G2 | Review USER GATE | Human approval | User | Before the first fix round |
| G3 | This gate | Agent validation | Orchestrator, self-policing | Every phase boundary |

Precedence is `user override > G3 STOP > orchestrator routing preference`. G3 is a
pre-condition and never a substitute: only an artifact it has cleared reaches G1 or G2.

## Fast-Forward (/sdd-ff)

Launch phases in sequence:
1. Phase 1: Discovery Loop (explore + brainstorming Q&A)
2. Phase 2: sdd-propose
3. Phase 3: sdd-spec + sdd-design (parallel)
4. Phase 4a: sdd-tasks

Show user a summary after ALL are done, not between each one.

## Apply Strategy

For large task lists, batch tasks to sub-agents following `superpowers:subagent-driven-development`:
1. Phase 0: Tracer Bullet — dispatched ALONE, USER GATE after
2. Phase 1-N: batch by phase
Do NOT send all tasks at once — break into manageable batches.
After each batch, show progress to user and ask to continue.

## When to Suggest SDD

If the user describes something substantial (new feature, refactor, multi-file change), suggest SDD:
"This sounds like a good candidate for SDD. Want me to start with /sdd-new {suggested-name}?"
Do NOT force SDD on small tasks (single file edits, quick fixes, questions).
