# Changelog

All notable changes to **Forget Me Not** are listed here, newest first.
Versions follow [semantic versioning](https://semver.org/).

## Unreleased

### Added

- Simplified Chinese translation of the README (`README.zh-CN.md`), with language links across all
  three READMEs.

## 3.2.0 — 2026-12-28

The version in this repository: rewritten lean inside QwenWork.

### Changed

- The whole method now fits in one self-contained `SKILL.md`. Ledger shapes (`task.md` and the
  checkpoint), the resume ladder and the paid-job rules are written inline, so nothing has to be
  loaded from separate reference files.
- Replaced the four `references/`, three `assets/` templates and the two finder/checker scripts
  with inline guidance and one guard-railed helper.
- Completion is now a gate: a task's ledger is sent to the Recycle Bin automatically once the task
  is truly finished (final checkpoint is the tip with `status: done`, deliverables verified and
  handed over, nothing open, own ledger only). `scripts/clear-ledger.ps1` refuses anything else.
- Added the **Verify, don't assume** table: what to re-check live versus what to trust from the
  checkpoint, folded into the first call of the next action instead of separate probe calls.
- Added a closing **Failure modes to avoid** checklist.
- Stated the timing rule explicitly: a checkpoint is written before the reply is composed.

## 3.1.2 — 2026-12-20

### Changed

- Paid-job retrieval: `artifact_purpose` stays unchanged for a given job, `output_name` is a
  semantic base name, and the actual returned path is recorded as `downloaded_path` instead of
  being assumed.
- Resume prompt uses the `{{task name}}` placeholder.
- Manual fallback when scripts are blocked now names the host's document and file tools and
  requires checking the whole recorded range, holes included.
- Packaged as `forget-me-not-v3.1.2.skill`.

## 3.1.0 — 2026-12-20

### Changed

- Resuming happens only when the user names the skill; a bare "continue" (in a new conversation or
  a live one) no longer triggers it. The L0 rung was updated to match.
- Checkpoint file names are explicitly `cp-<yyyyMMddTHHmmssZ>-<chatId>.md` (UTC, `-2` suffix on
  collision).
- Job records carry `artifact_purpose`, `output_name`, `fetch_with` and an optional `request_ref`
  file.
- `find-artifacts.ps1` warns about checkpoints it could not read or recognise; `check-artifact.ps1`
  is documented as a limited structure check that does not prove the file opens in Office.
- Added localized metadata fields (`name_en`, `name_zh`, `description_en`, `description_zh`,
  `argument-hint-en`, `argument-hint-zh`).

## 3.0.0 — 2026-12-20

### Added

- Opt-in, per-task model: checkpointing is off unless the user enables the skill for that task by
  name.
- Write-once ledger: `task.md` plus immutable checkpoints linked by `parent:`. The newest
  unreferenced checkpoint is the tip; two tips are a fork, which is surfaced and never merged.
- Resume ladder L0–L5 with a budget of about 10 tool calls, the stop-probing rule, the Resume
  Brief, "inconclusive is not nothing found", reuse-or-rebuild, and the paid-job rules.
- Two PowerShell helpers (`find-artifacts.ps1`, `check-artifact.ps1`), reference documents,
  templates and test fixtures.

### Changed

- Rebuilt the original two-sided guidance around the opt-in ledger design.

## 1.0.0 — 2026-12-18

### Added

- First structured version, written by Mohammad Pahlavanian with Claude: `SKILL.md`,
  `references/` (state format, resume ladder, failure modes), `assets/` (templates) and
  `scripts/find-artifacts.ps1`.
