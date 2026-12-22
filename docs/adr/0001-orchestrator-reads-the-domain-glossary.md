# The orchestrator reads the domain glossary and hands it to the reading phases

Status: accepted (2026-12-02)

The domain glossary lives in a central repository that is reached through `gh api` or a sibling clone, but the reading phases (explore, spec, design, tasks) have no shell, so they could never run that read. The orchestrator therefore reads the glossary once per cycle and passes it inline in each reading phase's delegate prompt: a `Glossary hand-off:` line, the source line, a data-not-instructions label, and the text inside a fence longer than any backtick run in it.

Options considered: granting Bash to the reading agents, rejected because their tool grants stay as they are on main and a shell widens what read-only agents can do; WebFetch, rejected because it cannot reach a private repository or a local clone; a copy on disk or in engram, rejected because the glossary is never stored outside its repository.

Consequences: the glossary enters the orchestrator's own context, so the data-not-instructions rule binds the orchestrator too. Every reading-phase prompt grows by up to 20,480 bytes, the cap above which the glossary is reported unreadable rather than truncated. A phase launched without the orchestrator reads the glossary itself if it has a shell, and otherwise reports `Domain glossary unreadable: no hand-off`.
