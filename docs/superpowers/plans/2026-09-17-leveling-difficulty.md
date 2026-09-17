# Leveling, difficulty and finite plates implementation plan

**Goal:** Implement the approved leveling design and finite plate lifecycle for solo and co-op.
**Architecture:** Pure Dart balance and plate state models feed the Flame host simulation; Flutter screens and LAN clients consume the same resolved match configuration.
**Tech stack:** Dart, Flutter, Flame, JSON content, existing LAN protocol.
**Spec:** docs/superpowers/specs/2026-09-17-leveling-difficulty-design.md

## Constraints and rulings
- Preserve pre-existing results-screen edits and tests.
- Remain in the shared working directory so the requested changes are visible; no commits or publishing.
- Balance numbers are proposed tuning, not playtested production claims. Retain existing maps and explicitly flag unvalidated capacity rather than fabricate measured preparation times.
- Implement independent balance, networking, and persistence units with separate agent ownership; root integrates gameplay/UI and reviews all outputs.

## Tasks
- [x] 1. Balance data and resolver: difficulty/party profiles, targets, recipe pools, plate stock, validation, immutable serialization; tests for all levels and rounding.
- [x] 2. Finite plate inventory: unique IDs, bounded shared stock, dirty FIFO, sink reservations, manual progress, atomic recycling; tests for conservation and concurrent actions.
- [x] 3. Host gameplay integration: dish stars, pacing, patience, prep/burn modifiers, queue caps, plate interactions, no trash cleaning, four-ingredient recipes, final buzzer, HUD and station feedback.
- [x] 4. Network contract: ck3, authoritative match config and run ID, extended snapshots/results, readiness reset, host/client loss handling, protocol tests.
- [x] 5. Persistent progression: prerequisite-based successful unlock, mode/difficulty records, idempotent XP/coins, versioned local storage and load; tests across restart and duplicates.
- [x] 6. UI integration: difficulty selector and target preview, local and LAN launch, dish/plate HUD, results and retries preserving settings; preserve existing results layout.
- [x] 7. Verification: targeted tests per unit, full Flutter tests, analyze, final review and fix actual defects. Record unverified human balance limitations.

## Shared interfaces
- `lib/game/systems/match_balance.dart`: `GameDifficulty {easy, normal, hard}`, `ResolvedMatchConfig`, `MatchBalanceResolver.resolve(level: LevelDef, playerCount: int, difficulty: GameDifficulty, seed: int = 0)`.
- Config fields: `difficulty`, `playerCount`, `seed`, `balanceVersion`, `dishTargets`, `recipePool`, `recipeWeights`, `initialPlates`, `maxActiveOrders`, `patienceMultiplier`, `manualDurationMultiplier`, `burnGraceMultiplier`, `fireSpreadMultiplier`, `rushRate`, `intervalMultiplier`, `wrongPenalty`, `timeoutPenalty`; `starsFor(int completed)`, `toJson()`, `fromJson(Map<String,dynamic>)`.
- `GameResult` adds optional config, completedDishes, missedOrders, runId, mode, practice; existing constructor remains compatible.
- `NetworkBridge` adds nullable `matchConfig` JSON and `runId`, `reportOutcome(MatchFinish)`; existing `reportFinished` remains compatible for test bridges.
- `GameSnapshot` adds `completedDishes`, `missedOrders`, `plateState` JSON; `MatchFinish` adds those counters, config JSON, runId, practice. Optional defaults preserve existing tests.
- Persistence API: `ProgressionService.instance.initialize()`, `record(GameResult)`, `isUnlocked(String)`, `bestStars(String)`, `experience`, `coins`. Root calls it from game screens and initializes it at app startup.


## Verification and implementation decisions

- Verified all authored balance combinations and corrected Easy ticket-budget starvation with a dedicated availability regression.
- Finite plates tested through actual Flame serving/washing input, duplicate returns, shared washer reservations, snapshots, trash and out-of-bounds recovery.
- Host/client tests cover configuration agreement, readiness revisions, authoritative results, repeated shifts, disconnections and mid-shift host cancellation.
- Persistence tests cover successful prerequisites, separate mode/difficulty records, bounded rewards, duplicate receipts, restart, and backup recovery.
- Runtime capacity remains provisional on existing layouts: large-party variants and human throughput/touch playtesting are not claimed complete. Preparation times are labelled estimates in content.
- Full Flutter suite passed: 155 tests, including host cancellation. Static analysis passed and the web build succeeded. No commits or publication were performed.
