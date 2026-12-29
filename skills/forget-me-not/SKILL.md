---
name: forget-me-not
description: Opt-in checkpointing and recovery for ONE task at a time, so interrupted work (credits ran out, crash, closed chat) resumes where it really stopped instead of restarting or paying twice. Use it only when the user asks for it by name - "Use Forget Me Not for this task", "Use Forget Me Not to resume {{task name}}.", "از فراموشم نکن برای این کار استفاده کن", "为这个任务使用勿忘我". Once a task is enabled, checkpoint that task only - before long or paid jobs, right after any asynchronous job ID is returned, and at phase boundaries. Never enable it for other tasks, and do not trigger on a bare "continue" or on an ordinary long job. Guidance only - it cannot save anything once credits are gone.
user-invocable: true
name_en: Forget Me Not
name_zh: 勿忘我
description_en: Opt-in checkpointing and recovery for one task at a time. Resume interrupted work from where it really stopped, without restarting or paying twice.
description_zh: 按任务选择启用的断点记录与恢复：在额度用尽、崩溃或关闭对话后，从真正中断的位置继续，而不是重新开始或重复付费。
argument-hint: "[task name or what you were building] / [任务名称或正在制作的内容] / [نام کار یا چیزی که می‌ساختیم]"
argument-hint-en: "[task name or what you were building]"
argument-hint-zh: "[任务名称或正在制作的内容]"
version: 3.2.0
install_method: upload
---

# Forget Me Not

Make one chosen task resumable. When a task dies halfway, the next session starts blind: it restarts from zero (paying twice) or scans old files from the oldest end. This skill replaces both with a small checkpoint written early and a short, verified, cost-ordered recovery.

## Activation: opt-in, per task

- **Checkpointing is off by default.** Write ledger files only for a task the user enabled by name ("Use Forget Me Not for this task"). One enabled task never turns it on for another, and an ordinary long job does not enable it.
- **Enabling** means: state where the ledger will be written (`<QwenWork root>\_resume\<slug>\`), get the user's yes to writing there, create `task.md` (shape under "The ledger" below), then write the first checkpoint.
- **Resuming** happens only when the user names the skill ("Use Forget Me Not to resume {{task name}}."). A bare "continue", in a new conversation or a live one, does not trigger it. Naming the skill is the approval for the recovery itself: when identity, verified state and next step are clear, proceed without asking again; ask only where the rule below requires it.
- **Resuming a task that was never enabled** is read-only: recover from the transcript and files, write nothing, and mention once in the resume line that checkpointing is off for this task and how to start it.
- **Disabling:** if the user asks to stop, set `enabled: false` in `task.md` (the only edit ever made to that file) and stop writing checkpoints.

## What it can and cannot do

It is guidance, not a service. It cannot guarantee it is activated, cannot save after credits are exhausted, cannot restore files that no longer exist, and cannot prove a recovery is correct. It moves the important write before the expensive work, records paid-job IDs the moment they exist, and checks evidence instead of assuming. Never promise guaranteed recovery.

## Boundaries (apply to everything below)

- Read and write only inside the QwenWork root and paths the user approved. Writing under `_resume\` needs the user's yes, asked once when enabling a task. Do not scan other locations without asking. If access is denied, report it and stop that probe; never work around it.
- Recovery is read-only on deliverables. Never edit, overwrite or delete the user's files while recovering. Follow the user's backup rule: originals untouched, new work in a new timestamped copy.
- Read any script before first running it, and respect the user's approval rules for scripts.
- Use only tools that exist. If a tool is missing, skip that step and say so.
- If a file or script named in this skill is not present in the skill folder, do not spend calls looking for it; the inline guidance and the host's file tools are enough.
- Ledger files are never edited or overwritten, and never permanently erased. Cleaning up a **finished** task is the one automatic exception: the Completion cleanup below sends that task's own folder to the Recycle Bin. Everything else (paused or abandoned tasks, other chats' ledgers, `_resume\_archive\`) still happens only after asking.

## Why resuming fails

| Mechanism | Symptom | Fix here |
|---|---|---|
| No persisted state | Only files survive a session | Checkpoint before the work, not after |
| Ephemeral workspace | Each session gets a new folder (`QwenWork\<date>\<chatId>`) | Search sibling sessions by chatId or keyword |
| Unbounded oldest-first scanning | "Starts from way back", burns tokens | Newest-first, bounded, stop on a verified hit |

The chatId normally equals the session folder name, so a transcript hit identifies the folder holding its files.

## The ledger: write-once checkpoints

`<QwenWork root>\_resume\<slug>\` holds `task.md` (identity, written once) and checkpoint files named `cp-<yyyyMMddTHHmmssZ>-<chatId>.md` (UTC; a `-2` suffix is added if the name already exists). A checkpoint is **never edited or overwritten**; each is a new, self-contained file with a `parent:` pointer to the checkpoint it was based on. The current state is the newest checkpoint that no other one names as its parent (the "tip").

Why: two sessions can never overwrite each other, there is nothing to lock, and no rename-over-existing is needed. If two sessions both write, the result is two tips, a **fork**, which is detected and kept, never silently merged.

- **Identity:** `task_id` = slug + date, plus `origin_chat`. List `_resume\` before choosing a slug; never reuse another task's folder.
- **Anchor:** each checkpoint has `workspace:` (absolute path of the session folder where files were written). Artifact paths are relative to it unless absolute.
- **Safe write:** list the task folder and find the tip. If there is more than one tip, do not write a normal checkpoint; resolve the fork with the user first. Write `cp-....md.tmp`, then rename to the final name (a new name, never an existing one). If writing fails, tell the user.
- Durable facts about the user belong in memory, not here. Keep it to working state: paths, markers, decisions, job IDs. No secrets.

Inline shapes (complete as written; no other files are needed):

`task.md`:
```
task_id: <slug>-<yyyymmdd>
enabled: true
origin_chat: <chatId>
goal: <one line>
ledger_approved: yes - <user said yes to writing under _resume\ on date>
```

`cp-<UTC>-<chatId>.md`:
```
---
parent: <tip file name | none>
status: in_progress | awaiting_approval | done
workspace: <absolute path of the session folder where files were written>
---

## State
- <verified fact, dated> -> <where the result is; marker and range for a partially filled artifact>

## Rejected (do not re-propose)
- <what was turned down> | reason: "<the user's words, short>" | replaced by: <paths or links of the new sources> | superseded at: <cp-name>

## Locked decisions
- <decision> (user | me)

## Open questions
- <question waiting on the user>

## Next step
- <one concrete action>
```

`## Rejected` and `## Open questions` stay in every checkpoint; write `- none` under them when nothing applies. A rejection is what the user turned down, their stated reason, and what replaced it; an approval names the draft or option that won.

Pending paid jobs go under State or Next step on one line each: `job <id> | <service> | purpose: <...> | artifact_purpose: <deliverable|intermediate> | output_name: <...> | output: <intended folder> | downloaded_path: <actual returned path|pending> | state: <submitted|running|finished|failed> | fetch_with: <tool> | request_ref: <path or short params>`.

## Write side: when to checkpoint (enabled tasks only)

**Timing rule: write the checkpoint BEFORE composing the reply.** Every checkpoint below is written first and the user-facing message second; a reply composed first is the easiest thing to lose, and a rejection that lives only in the message is lost to a cold resume.

1. **Pre-flight**, before any long or paid job (media, TTS, bulk conversion, multi-phase deliverable, 15+ expected calls).
2. **Right after a paid or asynchronous job returns IDs**: one checkpoint per submission batch, before waiting or polling. This is the most valuable write.
3. **Phase boundaries:** plan approved, draft complete, QA done, and any user feedback that changes a decision. A **rejection** always adds a `## Rejected` entry: what was turned down, the user's stated reason (short quote), and the replacement sources that now govern. An approval records which draft/option was approved.
4. **Stop signals:** the user says credits are low, "I'll be back", "stop here"; and before anything irreversible.
5. **Completion:** a final checkpoint with `status: done`, then hand over the result, then run the Completion cleanup gate below (a finished task cleans its own ledger).

A checkpoint costs about 150-300 tokens, so not every step. Use the inline shape under "The ledger".

## Completion cleanup: when the task is truly finished

A task is **truly done** only when all of these hold at the same moment:

1. The final checkpoint is the tip (no later checkpoint, no fork) and says `status: done`.
2. The requested deliverables exist, were verified, and were handed to the user in this conversation (presented, or their full path/link given). A passing build, a green test, or a finished job is not a handoff.
3. Nothing is left open: no entries under Open questions or Rejected that are still awaiting the user, no running or undelivered jobs, no unfinished "next step", no question waiting on the user.
4. The owner's last request is answered and no follow-up work is in flight: the assistant is at the end of its final turn and is about to stop.
5. The folder is this task's own: `task.md` has `enabled: true`, and `origin_chat` is this chat (or the owner explicitly named this folder to be cleared).

"Ran out of budget", "stopping for now", "paused", "waiting on you", "draft for review" are **not** done. When in doubt, leave the ledger: a stale folder costs nothing, a deleted one loses recovery.

When all five hold, do this as the **last tool action of the turn**, after the final checkpoint is written and after the deliverables were delivered:

- Send the whole task folder `<QwenWork root>\_resume\<slug>\` to the Recycle Bin (recoverable, never a permanent erase). Prefer the host's recoverable-delete tool (`host_safe_delete`) with that exact folder path; otherwise run `scripts\clear-ledger.ps1 -Task <slug>`, which refuses anything that is not a finished task folder. Never use `rm`/`del`/`Remove-Item`, never touch `_resume\` itself or another task's folder.
- Say so in one short line of the final message ("ledger for <task> cleared on completion; recoverable from the Recycle Bin").
- If cleanup was refused or failed, leave the files, mention it in one line, and do not retry with a destructive method.

Do not clean up when the task is only paused, when a fork exists, when another chat holds a newer checkpoint, or when the owner asked to keep the ledger. A later follow-up on a cleaned task simply starts a new ledger.

## Read side: resuming

Walk the ladder below; it is complete as written. If the user pasted their last prompt, that is the spec and a strong anchor.

| Rung | Probe |
|---|---|
| L0 | Did the user name the skill? (see Activation) |
| L1 | `memory_search` on the topic **and** list `_resume\` for the task folder, then read `task.md` and the tip checkpoint (same step; recall before probing) |
| L2 | Transcript tail: query `qwenwork.tasks`, then `qwenwork.tasks.{chatId}` (last ~6 messages only) |
| L3 | Sibling-session search: newest-first over the session folders under `<QwenWork root>` by chatId folder name, or by a keyword in a few small text files; bounded, stop on a verified hit |
| L4 | Verify: jobs first, then the artifacts the next step depends on (see the cost triage below) |
| L5 | Declare the gap |

Budget: about 10 tool calls in total, verification included.

### Verify, don't assume - within a budget

Re-checking live state at resume has measured about 5-8 extra calls when applied to everything. Apply it where state can actually drift:

| Re-check live | Trust the checkpoint |
|---|---|
| External or live state: APIs, URLs, deployed sites, cloud job status, credential or token presence, git remote vs local | Local files the next step reads anyway, and facts the next step does not touch (already-published assets, other repos' metadata, earlier verified items) |
| The one artifact the next step will write to | Everything already recorded as verified |

Fold verification into the first call of the next action (for example one `git status --short --branch` together with listing the ledger folder) instead of separate probe calls. A fact the next step does not depend on can stay unverified.

### One rule for when to stop probing and when to proceed

Stop probing as soon as you have all three: **(1) identity**, exactly one task matches; **(2) verified state**, jobs and the artifacts the next step depends on were checked and the checks passed; **(3) a concrete next step** from the checkpoint tip, the transcript tail, or the user's pasted prompt. Verification is part of stopping, not a step afterwards.

**Continue without asking** (print one line, "Resuming `<task>` from `<point>`; next: `<step>`", then go) when all three hold, no source contradicts another, `open_questions` is empty, there is exactly one tip, and the next step is not destructive. One reliable source is enough; a missing checkpoint alone is not a reason to stop.

**Show the Resume Brief and wait** when any of these hold: several candidate tasks; a fork (more than one tip); sources disagree; verification failed or was inconclusive (access errors, damaged file, a marker not found); a question is waiting on the user; or the next step would overwrite, delete, or spend credits on something that might already exist. Shape (5 lines, at most 8):

```
Resuming: <task>
Where: <phase; what was verified>
Won't redo: <locked decisions, rejected outputs, running jobs>
Next: <the one action>
Why asking: <the single reason>
Say "go", or correct me.
```

**Rejected output is locked.** A `## Rejected` entry is treated like a locked decision: never re-propose, re-draft from, or reuse the rejected copy. The replacement sources named there are the spec; if they are missing, ask rather than falling back to the rejected version.

### Inconclusive is not "nothing found"

A search that ended `inconclusive` proves nothing about absence. Never rebuild or start fresh because of it. Widen once (more days, more sessions, a different keyword) or ask the user; if access errors were reported, tell them what could not be read. Start fresh only after a complete search returned `none` and the other rungs came up empty, and say that you are doing so.

### Reuse or rebuild

Reuse verified work by default; percent-complete is never a reason to restart. Rebuild a piece only for a concrete reason: it is missing, corrupt or empty (verified), it contradicts a `locked` decision, or the user asks. If that means discarding verified-good work, say what is lost and what rebuilding costs, and ask first. `locked` decisions and the user's last prompt always carry over.

### Paid and asynchronous jobs

If a checkpoint lists `jobs:`, check each recorded ID with the service's own status tool before anything else. Running: wait or poll. Finished but not downloaded: retrieve it using the recorded `fetch_with`, `artifact_purpose` (`deliverable` or `intermediate`, unchanged for the same job) and `output_name` (a semantic base name without path or extension). Keep the creative description in `purpose`. The retrieval tool controls the download location; record its actual returned absolute path as `downloaded_path` in the next checkpoint rather than assuming it used the intended `output` folder. Failed: report and ask before resubmitting if that costs credits. Unknown, or no way to check: ask. Never resubmit a job whose ID is on record without checking it.

## Scripts

One bundled helper: `scripts\clear-ledger.ps1` (ASCII-only, saved with a BOM for Windows PowerShell 5.1; Recycle Bin only, refuses unfinished tasks). Run as `powershell -NoProfile -File "<skill folder>\scripts\clear-ledger.ps1" -Task <slug> [-Root <QwenWork root>]`.

- `clear-ledger.ps1 -Task <slug> [-Root <QwenWork root>]`: Completion cleanup for one finished task. Sends `<root>\_resume\<slug>\` to the Recycle Bin and prints `RECYCLED: <path>` (exit 0). Refuses (exit 2) unless the folder is directly under `_resume\`, `task.md` has `enabled: true`, and the single tip checkpoint has `status: done` (a fork or unfinished tip is refused). Exit 1 means the folder is still there.

**Verifying without scripts** (the normal path for listing and checks): use the host's file tools to list folders, read `task.md` and the checkpoint tips, and verify the recorded markers and the entire recorded range, including earlier holes. Size, modified time and the last few slides or pages alone are not sufficient. If a listing or required content verification cannot be completed, report the state as inconclusive and say what remains unchecked. If a script is blocked (execution policy, no approval, no PowerShell), do not bypass the policy and do not ask the user to disable security; say once that scripts are blocked and carry on with the file tools.

## Failure modes to avoid

- Turning the skill on for tasks the user did not choose; treating a bare "continue" as a trigger.
- Reading "no matches" or a failed probe as "nothing exists"; rebuilding after an inconclusive search.
- Trusting size, mtime or slide count as progress; calling work complete from heuristic counts. Use evidence: marker, range, structure.
- Resubmitting a paid job without checking its recorded ID first.
- Editing a checkpoint, or writing a normal checkpoint while a fork exists.
- Re-proposing a rejected draft; dropping a rejection that was not yet written to a checkpoint.
- Checkpointing every step (token tax) or, the opposite, writing the reply before the checkpoint.
