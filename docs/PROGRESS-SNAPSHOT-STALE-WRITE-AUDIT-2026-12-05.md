# Progress Snapshot Stale-Write Protection Audit — 2026-12-05

## Scope

Reviewed the relationship between runtime scene instances, confirmed progress revisions, backup recovery, and the SaveRepository write path. The specific question was whether a stale LevelFlow/scene instance could overwrite newer player progress after a scene reload or runtime replacement.

## Finding: valid snapshots were accepted without revision conflict checks

Before this change, SaveRepository validated snapshot schema and content, but did not compare the incoming revision with the currently persisted primary or recoverable backup. A still-live older scene/runtime instance could therefore submit an older snapshot and replace newer confirmed milestones.

This is a repository-level integrity issue. It is not expected in the current single-scene happy path, but it becomes relevant when scenes are detached/reloaded, runtime instances overlap, or future chapter transitions retain old owners.

## Repair

SaveRepository.save_snapshot() now applies these rules before writing:

1. Read the valid primary snapshot; if unavailable, read the valid backup.
2. Reject an incoming revision lower than the current persisted revision with `stale_snapshot`.
3. If revisions are equal, accept only an identical serialized snapshot. A different payload using the same revision is rejected with `revision_conflict`.
4. An identical same-revision retry against a valid primary is a no-op success. It does not rewrite disk or rotate the backup.
5. If the primary is corrupt/missing but the backup is valid and the incoming snapshot exactly matches it, continue through the repair path so the primary is restored. Do not mistake backup recovery for an already-valid primary.

Higher revisions continue through the existing temp-write, read-back verification, backup rotation, and atomic replacement flow.

## Recovery and reset boundary

- Normal scene restore/respawn continues to restore the current LevelFlow snapshot.
- Restoring an older snapshot in memory does not silently authorize overwriting a newer durable save. If the game later needs an explicit player-facing progress reset, it must be a deliberate repository operation with clear UX and semantics; it must not be implemented by bypassing revision checks.
- No new save schema, file, cloud sync, player identity system, chapter namespace, or generic memory framework was introduced.
- The existing A-Xiao learning milestone remains one confirmed fact in the current first-chapter snapshot. Partial learning counters remain transient.

## Regression coverage

Progress repository tests now cover:
- Older runtime snapshot rejected after a newer revision is saved.
- Rejection reason is explicit.
- Latest confirmed milestone remains persisted after stale write rejection.
- Identical same-revision retry succeeds idempotently.
- Idempotent retry does not rotate the previous valid snapshot out of `.bak`.
- Divergent payload with an existing revision is rejected.
- Same-revision conflict leaves the primary unchanged.
- An identical snapshot recovered from a valid backup repairs a corrupt primary.
- Backup remains valid during repair and subsequent recovery.

## Validation

Godot 4.7.2 Stable CI: [Run 47456463561](https://github.com/felixliu0110-coder/biaoqingbao-dazuozhan/actions/runs/47456463561), completed / success.

- InputRouter: 41/41
- TouchControls layout: 49/49
- Player runtime: 89/89
- PulseToken lifetime: 8/8
- Seed bounce integration: 483/483
- First encounter scene: 108/108
- Completion-zone physics: 18/18
- Progress repository: 40/40
- LevelFlow save transactions: 25/25
- Cross-process persistence writer/reader: 14/14

**Total: 875/875 assertions passed, 0 failed.**

No Godot script/runtime ERROR, ObjectDB leak, or resource leak was reported. The only warning was the pre-existing nested `prototype/godot-gate0` project being ignored during the root project scan.

## Unchanged

- No movement, jump, camera, pulse, or seed-bounce tuning changed.
- No Android export configuration or APK changed.
- No user device retest is required for this repository-only persistence guard.
- ENG-00J remains unsigned; ENG-01 remains blocked pending the existing gate review.
