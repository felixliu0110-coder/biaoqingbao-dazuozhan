# Chapter Progress Namespace — Architecture Decision — 2026-12-05

## Decision

**Keep the current single-chapter save model unchanged for the first playable slice. Do not introduce chapter IDs, per-chapter namespaces, or a campaign-save container before a second playable chapter exists.**

At the same time, explicitly treat the current `ProgressSnapshot` and `progress_v1.json` as a **single-chapter implementation**, not a multi-chapter-ready save architecture.

This is a deliberate scope boundary, not a claim that chapter isolation has already been implemented.

## Current implementation facts

- `ProgressSnapshot` schema v1 contains one checkpoint ID/transform, one flat `confirmed_milestones` collection, and one revision.
- `SaveRepository` defaults to one file: `user://progress_v1.json`.
- The known milestone allowlist currently contains first-encounter facts: `met_a_xiao`, `a_xiao_learned_not_to_assume`, seed activation/landing, and reaching the high platform.
- `LevelFlow` validates the one authored checkpoint for the loaded scene. If the persisted checkpoint does not match that scene's authored checkpoint, it repairs the snapshot to the current scene's checkpoint and saves it.
- A-Xiao's durable learning fact is currently represented by one first-chapter milestone. Partial reaction counts and pulse-token deduplication remain transient.

These choices are valid for the currently shipped single-scene/single-chapter graybox.

## Concrete multi-chapter hazard

The current file cannot safely represent two independently resumable chapters.

If a future chapter reuses the same default repository file:
1. Chapter A saves its checkpoint and milestones.
2. Chapter B loads the same snapshot. Its authored checkpoint differs, so LevelFlow's current checkpoint validation repairs the checkpoint to B's start and persists that change.
3. Returning to Chapter A causes the reverse checkpoint repair.
4. The flat milestone list remains shared, so chapter-specific facts have no ownership boundary.

The stale-revision guard prevents an older revision from overwriting a newer one, but it does **not** provide chapter isolation. Revision ordering and chapter ownership solve different problems.

Therefore, do not connect a second chapter to the existing default save path and assume it is safe.

## Target shape when a second chapter becomes real

Before implementing the second playable chapter, introduce a versioned campaign save with explicit ownership boundaries. The intended conceptual shape is:

- **Campaign-level facts:** player-wide discoveries, permanently unlocked expression abilities, and collection-book entries that genuinely belong to the player across chapters.
- **Chapter progress map:** keyed by stable `chapter_id`; each entry owns its own checkpoint, chapter-local milestone set, completion state, and revision.
- **Character memory facts:** keyed by stable character identity and fact ID, with explicit scope indicating whether the fact is chapter-local or campaign-persistent. Do not infer persistence merely because an NPC instance exists.
- **Event provenance:** facts are confirmed by authoritative gameplay events and remain idempotent. A presentation instance may request a fact confirmation but is never the save authority.
- **Migration:** schema version changes must preserve the existing first-chapter save as the first chapter entry, rather than silently resetting or flattening it.

Possible conceptual identifiers:
- `chapter_01` — stable chapter ID.
- `chapter_01.met_a_xiao` — chapter-local encounter fact.
- `character.axiao.learned_not_to_assume` — character learning fact, with explicit chapter/campaign scope.

These are examples for the future migration design, not IDs accepted by the current code.

## Character-memory policy

For the current first chapter:
- A-Xiao's completed learning change remains durable in the existing first-chapter snapshot.
- Partial laugh reaction count is transient and may restart if the unfinished encounter is abandoned or the scene is fully reconstructed.
- The same A-Xiao learning fact must not be copied into a campaign-wide character profile until there is a real cross-chapter character continuity requirement.
- Replaying a chapter must eventually have an explicit policy: preserve campaign facts, reset chapter-local progress, and decide whether character memory is replayed, retained, or branched. Do not let scene reload accidentally define this product behavior.

## Current safeguards and limits

- The stale-write protection in SaveRepository prevents older revisions from replacing newer persisted progress.
- It does not prevent two different chapters from sharing one file or one checkpoint field.
- The current flat milestone allowlist is intentionally small and first-chapter-specific.
- No new schema, save file, namespace, or runtime behavior is added by this decision.
- No code behavior changes and no Android retest are required.

## Exit criteria before a second chapter is connected

Do not integrate another chapter into the current repository path until all of the following exist:
1. Stable chapter IDs and explicit chapter ownership for checkpoint/milestone facts.
2. Campaign-level versus chapter-local fact classification.
3. A versioned migration from the current schema v1 first-chapter snapshot.
4. Independent chapter checkpoint restore tests (A → B → A) proving no checkpoint or milestone bleed.
5. Replay/reset semantics approved in product design.
6. Save conflict tests covering chapter-local revisions and campaign-level facts.

## Validation status

This is a read-only architecture decision based on the current implementation. It does not claim multi-chapter behavior is implemented or tested. The current 875/875 CI result remains the validation baseline for the existing single-chapter code; this document itself introduces no executable changes.
