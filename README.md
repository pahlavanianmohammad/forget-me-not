<div align="center">

# Forget Me Not

**Opt-in checkpointing and recovery for long agent tasks.**

When credits run out, a chat is closed, or the app crashes mid-task, the next session resumes
where the work really stopped — instead of restarting from zero and paying twice.

![version](https://img.shields.io/badge/version-3.2.0-1f6feb?style=flat-square)
![license](https://img.shields.io/badge/license-MIT-2ea44f?style=flat-square)
![built for](https://img.shields.io/badge/built%20for-QwenWork-8957e5?style=flat-square)
![helper](https://img.shields.io/badge/helper-Windows%20PowerShell-0078d4?style=flat-square)

**English** · [فارسی](README.fa.md) · [简体中文](README.zh-CN.md)

</div>

---

## Contents

- [Why you might need this](#why-you-might-need-this)
- [What it does](#what-it-does)
- [How it works](#how-it-works)
  - [Activation: opt-in, per task](#activation-opt-in-per-task)
  - [The ledger on disk](#the-ledger-on-disk)
  - [Write side: when to checkpoint](#write-side-when-to-checkpoint)
  - [Read side: the resume ladder](#read-side-the-resume-ladder)
  - [Verify, don't assume](#verify-dont-assume)
  - [When to go, when to ask](#when-to-go-when-to-ask)
  - [Completion cleanup](#completion-cleanup)
- [Design principles](#design-principles)
- [What it can and cannot do](#what-it-can-and-cannot-do)
- [Install](#install)
- [Use it](#use-it)
- [Repository layout](#repository-layout)
- [How it was built](#how-it-was-built)
- [Version history](#version-history)
- [Credits and licence](#credits-and-licence)

---

## Why you might need this

Agent sessions are fragile in one specific way: **the work happens in the conversation, but the
conversation is not where the work lives.** A long job — a multi-part report, a batch of generated
images, a rendered film, a reviewed deck — passes through dozens of steps and paid calls. Then one
of these happens:

- the credits run out at 80%;
- QwenWork crashes, or the chat is closed by accident;
- you come back the next morning and start a new session, and the context is simply gone.

The next session wakes up blind. It cannot see the old conversation, and every session writes to its
own workspace folder (`QwenWork\<date>\<chatId>`). So it does one of two things:

| What happens next | What it costs you |
|---|---|
| **It starts over.** Re-plans, re-generates, re-buys every asset. | You pay twice for work that already exists on disk. |
| **It goes digging.** Scans old session folders from the oldest end, guessing at filenames. | Tokens burn before anything is found — and a paid job ID it cannot find gets submitted again, and billed again. |

Forget Me Not closes that gap. It asks the agent to write a small, verified record of where the work
stands **while things are still going well** — before the expensive calls, not after — and gives the
next session a short, cost-ordered way to pick the work up.

**You probably want this if:**

- you run long, multi-step tasks in QwenWork and have ever been cut off halfway;
- your tasks spend credits on asynchronous jobs (image, video, TTS, bulk conversions);
- you have typed "continue" in a fresh chat and watched the agent start from scratch;
- you write skills for QwenWork and want a worked example of an opt-in, low-token, guard-railed one.

---

## What it does

- **Opt-in, one task at a time.** Nothing is written unless you enable the skill by name for that
  task. A long job by itself never switches it on.
- **A write-once ledger.** State lives in small checkpoint files under
  `<QwenWork root>\_resume\<slug>\` — never edited, never overwritten. The newest unreferenced file
  is the truth; two competing writers show up as a visible **fork** instead of silently clobbering
  each other.
- **A budgeted resume.** The next session walks a fixed ladder (L0 → L5, about 10 tool calls),
  trusts the checkpoint for what cannot drift, re-checks what can, and stops probing the moment
  identity, verified state and next step all line up.
- **A clean finish.** When the task is truly done, one small helper moves the task's ledger folder
  to the Recycle Bin — recoverable, and only when the ledger itself proves the task is finished.

---

## How it works

```mermaid
flowchart TD
    A["You enable the skill for this task"] --> B["task.md + first checkpoint written"]
    B --> C["Work proceeds: checkpoints at phase boundaries and right after paid job IDs"]
    C --> D{"Interrupted?"}
    D -- No --> G["Final checkpoint: status done"]
    D -- Yes --> E["Next session: 'Use Forget Me Not to resume ...'"]
    E --> F["Resume ladder L0 to L5, about 10 calls"]
    F --> H{"Identity, verified state and next step all found?"}
    H -- "Yes, one tip" --> C
    H -- "Fork, ambiguity, inconclusive" --> I["Resume Brief: wait for you"]
    I --> C
    G --> J["Ledger folder to the Recycle Bin"]
```

### Activation: opt-in, per task

- **Off by default.** Ledger files are written only for a task you enable by name
  (*"Use Forget Me Not for this task"*). One enabled task never turns it on for another.
- **Enabling** means: the agent says where the ledger will live, gets your yes to write there,
  creates `task.md`, then writes the first checkpoint.
- **Resuming** happens only when you name the skill (*"Use Forget Me Not to resume {{task name}}."*).
  A bare "continue" — in a new conversation or a live one — does not trigger it.
  Naming the skill is the approval for the recovery itself; the agent asks again only where a rule
  below requires it.
- **Resuming a task that was never enabled is read-only**: recover from the transcript and files,
  write nothing, and say once how checkpointing could have been on.
- **Disabling**: set `enabled: false` in `task.md` — the only edit ever made to that file.

### The ledger on disk

```text
<QwenWork root>\_resume\<slug>\
├── task.md                                     identity, written once
├── cp-20261229T081500Z-mx12ab34cd56ef78.md     parent: none              ← first
├── cp-20261229T093042Z-mx12ab34cd56ef78.md     parent: cp-…081500Z       ← second
└── cp-20261229T101510Z-mx12ab34cd56ef78.md     parent: cp-…093042Z       ← tip: status done
```

A checkpoint is a new file named `cp-<yyyyMMddTHHmmssZ>-<chatId>.md` (UTC; a `-2` suffix is added if
the name already exists). It is **never edited or overwritten**; it names the checkpoint it builds
on in `parent:`. The **tip** is the newest checkpoint that no other one names as its parent. If two
sessions write at the same time you get two tips — a **fork** — which is detected and kept, never
silently merged.

Why write-once? Because then two sessions can never overwrite each other, there is nothing to lock,
and no rename-over-existing is needed.

**`task.md` — written once**

```yaml
task_id: launch-deck-20261229
enabled: true
origin_chat: mx12ab34cd56ef78
goal: Build the 12-slide investor update deck and export the PDF
ledger_approved: yes - user said yes to writing under _resume\ on 2026-12-29
```

**A checkpoint**

```markdown
---
parent: cp-20261229T081500Z-mx12ab34cd56ef78.md
status: in_progress
workspace: C:\Users\you\Documents\QwenWork\2026-12-29\mx12ab34cd56ef78
---

## State
- 2026-12-29: outline approved; slides 1-6 built -> deck/part1.pptx
- job job_7f3a91 | image service | purpose: cover art | artifact_purpose: deliverable | output_name: deck-cover | output: deck\assets | downloaded_path: pending | state: running | fetch_with: media_task

## Rejected (do not re-propose)
- Dark theme | reason: "too heavy for a Monday board" | replaced by: deck\skin-light.md | superseded at: cp-20261229T093042Z-mx12ab34cd56ef78.md

## Locked decisions
- 12 slides, English only (user)

## Open questions
- none

## Next step
- Fetch deck-cover, put it on slide 1, then build slides 7-12
```

### Write side: when to checkpoint

| Moment | What gets written |
|---|---|
| **Pre-flight**, before any long or paid job (media, TTS, bulk conversion, multi-phase deliverable, 15+ expected calls) | The plan and the next step, so an interruption before the first result costs nothing. |
| **Right after a paid or asynchronous job returns IDs** | One checkpoint per submission batch, with the job line filled in — before waiting or polling. This is the most valuable write. |
| **Phase boundaries** | Plan approved, draft complete, QA done, feedback that changes a decision. |
| **Stop signals** | "Credits are low", "I'll be back", "stop here" — and before anything irreversible. |
| **Completion** | A final checkpoint with `status: done`, then hand-over, then [completion cleanup](#completion-cleanup). |

Two rules keep this honest:

- **Checkpoint before the reply.** Every checkpoint is written first and the user-facing message
  second — a reply composed first is the easiest thing to lose.
- **A rejection always leaves a trace.** What was turned down, your reason in your own words, and
  what replaced it. The next session never re-proposes a rejected draft.

A checkpoint costs about 150–300 tokens, so it is written at those moments — not on every step.

### Read side: the resume ladder

| Rung | Probe |
|---|---|
| **L0** | Did the user name the skill? If not, the skill is not active. |
| **L1** | `memory_search` on the topic **and** list `_resume\` → read `task.md` and the tip checkpoint (same step; recall before probing). |
| **L2** | Transcript tail: the task list, then that task's last ~6 messages. |
| **L3** | Sibling-session search: newest-first over the session folders, by chatId or a keyword in a few small text files; bounded, stop on a verified hit. |
| **L4** | Verify: jobs first, then the artifacts the next step depends on. |
| **L5** | Declare the gap. |

**Budget: about 10 tool calls in total, verification included.**

### Verify, don't assume

Re-checking everything at resume costs more than it saves, so the skill splits state by how it can
drift:

| Re-check live | Trust the checkpoint |
|---|---|
| External or live state: APIs, URLs, deployed sites, cloud job status, credential or token presence, git remote vs local | Local files the next step reads anyway; facts the next step does not touch (already-published assets, other repos' metadata, earlier verified items) |
| The one artifact the next step will write to | Everything already recorded as verified |

Verification is folded into the first call of the next action — one `git status` together with
listing the ledger, not two extra probe calls. And it is evidence-based: size, modified time and
"the last few pages look right" are never progress. Checkpoints record markers and ranges;
verification checks the whole range, holes included.

### When to go, when to ask

- **Continue without asking** when identity, verified state and a concrete next step all hold, the
  sources agree, no question is open, there is exactly one tip, and the next step is not
  destructive. The agent prints one line — `Resuming <task> from <point>; next: <step>` — and goes.
- **Show a Resume Brief and wait** when there are several candidate tasks, a fork, sources that
  disagree, failed or inconclusive verification, a question waiting on you, or a next step that
  would overwrite, delete, or spend credits on something that might already exist.
- **Rejected output is locked.** A rejection is treated like a locked decision; the replacement
  sources named with it are the spec.
- **Inconclusive is not "nothing found".** A search that failed or was cut short never justifies
  rebuilding; widen once or ask.
- **Reuse by default.** Rebuild only for a concrete reason: the piece is missing, corrupt or empty
  (verified), it contradicts a locked decision, or you ask. Percent complete is never a reason to
  restart.
- **Paid jobs are checked, never resubmitted blind.** Every recorded job ID is looked up with the
  service's own status tool before anything is re-run. Running → wait. Finished but not downloaded
  → fetch it with the recorded tool, purpose and output name. Failed → report and ask first.

### Completion cleanup

A task is **truly finished** only when all of these hold at once:

1. The final checkpoint is the tip, there is no fork, and it says `status: done`.
2. The deliverables exist, were verified, and were handed over in this conversation.
3. Nothing is open: no pending question, no running job, no unfinished next step.
4. The owner's last request is answered and no follow-up is in flight.
5. The folder is this task's own ledger and `task.md` is still enabled.

Only then does `scripts/clear-ledger.ps1` send `<QwenWork root>\_resume\<slug>\` to the Recycle
Bin — recoverable, never a permanent erase. The script refuses (exit `2`) anything that is not a
single finished, enabled task folder: a paused task, a fork, an orphan, a wrong path. If cleanup
is refused, the files stay and the agent says so.

---

## Design principles

| Principle | What it means in practice |
|---|---|
| **Opt-in by design** | No surprise files, no background behaviour. The skill appears only when you call it by name, for one task. |
| **Write before you need it** | The checkpoint that saves you is written when the job ID comes back — not when the session is already failing. |
| **Immutable records** | Checkpoints are append-only; history is never rewritten, and conflicting writers stay visible. |
| **Evidence over heuristics** | A marker found, a range verified, a job status checked. Never "the file is big, it must be done". |
| **Cost-ordered recovery** | Paid jobs first, then the artifact the next step reads, then everything else — bounded, newest-first, stopping on a verified hit. |
| **Human at the fork** | The agent continues on its own only when nothing is ambiguous; otherwise it shows a short brief and waits. |
| **Recoverable cleanup** | Deleting is the one irreversible act in the loop, so it is narrow, guarded, and goes to the Recycle Bin. |
| **Honest limits** | The skill states what it cannot do instead of promising guaranteed recovery. |

---

## What it can and cannot do

It is guidance, not a service.

| It does | It does not |
|---|---|
| Moves the important write before the expensive work | Guarantee that it gets activated |
| Records paid-job IDs the moment they exist | Save anything after the credits are already gone |
| Recovers in a bounded, cost-ordered way | Restore files that no longer exist |
| Checks evidence instead of assuming | Prove that a recovery is correct |
| Surfaces forks instead of merging them | Run in the background — it lives only inside a session that has the skill |

Good to know:

- **Built for QwenWork.** The paths (`<QwenWork root>\_resume\`) and probes (`qwenwork.tasks`) follow
  QwenWork's layout. The method ports easily, but those names would need a small edit.
- **The helper is Windows PowerShell.** `clear-ledger.ps1` is ASCII-only and uses the Recycle Bin;
  it is one file and easy to read before running. On other platforms everything else works the same
  way through the agent's own file tools.
- **Ledger root.** `clear-ledger.ps1` defaults `-Root` to `%USERPROFILE%\Documents\QwenWork`. If your
  QwenWork root is elsewhere (for example `%USERPROFILE%\.qwenwork`), pass `-Root` explicitly.

---

## Install

### Option A — install the packaged skill (recommended)

1. Download **`forget-me-not-3.2.0.skill`** from the
   [latest release](https://github.com/pahlavanianmohammad/forget-me-not/releases/latest).
2. Open it in QwenWork and choose **Save skill** to install it. It arrives as `forget-me-not`.

### Option B — copy the skill folder from this repo

```powershell
git clone https://github.com/pahlavanianmohammad/forget-me-not.git "$env:TEMP\forget-me-not"
Copy-Item -Recurse -Force "$env:TEMP\forget-me-not\skills\forget-me-not" "$env:USERPROFILE\.qwenwork\skills\forget-me-not"
```

Then check that `%USERPROFILE%\.qwenwork\skills\forget-me-not\SKILL.md` exists and its front matter
says `version: 3.2.0`. Adjust the destination if your QwenWork keeps its skills somewhere else.

---

## Use it

| You say | What happens |
|---|---|
| `Use Forget Me Not for this task — build the investor deck.` | The ledger path is stated and approved, `task.md` and the first checkpoint are written, and the task is now checkpointed. |
| `Use Forget Me Not to resume the investor deck.` | Resume ladder → verification → a one-line continue, or a short Resume Brief if anything is ambiguous. |
| `Use Forget Me Not to show where the investor deck stands.` | Read-only: the last checkpoint and any running jobs, nothing changed. |
| `Stop using Forget Me Not for this task.` | `enabled: false` in `task.md`; checkpointing ends. |

> **A real run, condensed.** This very repository was published on a Forget Me Not ledger. The
> publishing job was enabled before the work started; checkpoint 1 recorded the verified GitHub
> identity and the clean source files, with the plan and next step. A second checkpoint followed
> once the README and metadata were in place, before the push and release. If the session had died
> in between, "Use Forget Me Not to resume skill-release" would have found the tip at L1, checked
> the live GitHub state at L4, and carried on from the first unfinished step — without re-reading
> the skill files or redoing what was already verified. When the repo was live and verified, the
> final checkpoint said `status: done`, and the ledger folder went to the Recycle Bin.

---

## Repository layout

```text
forget-me-not/
├── README.md                     ← you are here
├── README.fa.md                  ← Persian translation
├── README.zh-CN.md               ← Simplified Chinese translation
├── CHANGELOG.md
├── LICENSE
├── .gitattributes
└── skills/
    └── forget-me-not/
        ├── SKILL.md              ← the skill (v3.2.0, byte-identical to the installed copy)
        └── scripts/
            └── clear-ledger.ps1  ← completion cleanup helper
```

`skills/forget-me-not/` is the skill exactly as it is installed in the author's QwenWork. The rest
of the repository is documentation.

---

## How it was built

**The idea — Mohammad Pahlavanian.** I kept getting cut off in the middle of long jobs: credits
gone, a crash, a chat closed by mistake. Every time, the next session either started from zero and
billed me twice, or went rummaging through old folders guessing where it had stopped. The design
came out of fixing that for myself: opt-in per task, a ledger of write-once checkpoints, a budgeted
resume ladder, forks surfaced instead of merged, finished ledgers recycled instead of deleted.

**v1 — with Claude.** I handed that design to Claude and we turned it into a structured skill: a
`SKILL.md`, a `references/` folder (state format, resume ladder, failure modes), `assets/`
templates and a PowerShell finder, `find-artifacts.ps1`.

**v3.0.0 – v3.1.2 — reviewed and tested.** The next passes rebuilt the core around the per-task
opt-in model and the write-once ledger: `task.md` plus immutable checkpoints linked by `parent:`,
fork detection, the L0–L5 ladder with a ~10-call budget, the Resume Brief, and paid-job records.
A second helper (`check-artifact.ps1`) came in, reviewed against fixture ledgers — clean, orphaned,
forked, damaged — and the activation rule was tightened so a bare "continue" no longer triggers the
skill. The line ended packaged as `forget-me-not-v3.1.2.skill`.

**v3.2.0 — sharpened inside QwenWork.** The version in this repository was rewritten inside
QwenWork, over several iterations and real runs. The whole method now fits in one self-contained
`SKILL.md` — ledger shapes, ladder and job rules are inline, so nothing has to be loaded from
separate reference files — and exactly one helper script remains: `clear-ledger.ps1`, with hard
guard rails around the single operation that deletes anything. The *Verify, don't assume* table,
the completion-cleanup gate and the closing *Failure modes to avoid* checklist came out of this
round.

**The QwenWork loop.** The best part of building it here is that the loop does not end when a run
ends. In QwenWork, the skill is evaluated as it is used and possible additions and improvements are
proposed as suggestions; each one waits for me and I choose whether to apply it or skip it. So
every iteration is grounded in an actual run — the changelog reads like a list of lessons — and a
human stays in charge of what the skill becomes.

**Made with QwenWork.** This repository — README, Persian and Chinese translations, changelog, release — was
assembled by QwenWork, and the publishing run itself was checkpointed with Forget Me Not.

---

## Version history

| Version | Date | Highlights |
|---|---|---|
| **3.2.0** | 2026-12-28 | Lean rewrite in QwenWork: one self-contained `SKILL.md`, one guard-railed helper, budgeted verification table, completion-cleanup gate. |
| 3.1.2 | 2026-12-20 | Paid-job retrieval wording, manual fallback when scripts are blocked, packaged as `.skill`. |
| 3.1.0 | 2026-12-20 | Resume only when the skill is named, timestamped checkpoint names, richer job records. |
| 3.0.0 | 2026-12-20 | Opt-in per task, write-once ledger with fork detection, budgeted resume ladder. |
| 1.0.0 | 2026-12-18 | First structured version, built with Claude. |

Full notes: [CHANGELOG.md](CHANGELOG.md).

---

## Credits and licence

- **Author:** Mohammad Pahlavanian — [github.com/pahlavanianmohammad](https://github.com/pahlavanianmohammad)
- **v1 draft:** Claude · **v3.x iterations and this repository:** QwenWork
- **Licence:** [MIT](LICENSE) — use it, fork it, ship it.

If Forget Me Not saves you a rerun, a star or an issue about what broke is welcome.
