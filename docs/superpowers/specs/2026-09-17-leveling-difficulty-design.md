# Leveling and difficulty framework

Status: runtime framework implemented; balance remains provisional. See implementation notes below. All balance values below are initial tuning proposals requiring playtesting. Existing level durations are retained. This extends the current JSON content framework and Flutter/Flame runtime; it does not replace them.

## 1. Player contract

A shift asks the team to serve a visible number of complete dishes before time runs out. One star clears the shift; two and three stars reward additional dishes. Score remains a separate personal best, so recipes with different point values cannot make the dish objective ambiguous.

Keep three independent concepts:

- Campaign progression: which shifts are unlocked.
- Difficulty: Easy, Normal, or Hard, chosen before the shift.
- Chef rank: cosmetic account progression; never changes movement or kitchen power.

Use authored level targets plus shared difficulty and party-size profiles. Fully handcrafted settings for every combination would create 234 balance variants across today's 13 levels; a universal formula alone would ignore map bottlenecks. Shared profiles with explicit per-map overrides provide a manageable middle ground. Do not introduce hidden adaptive difficulty during scored runs.

## 2. Dish targets for every existing level

The Easy/Normal/Hard columns are solo one-star clear targets. Normal mastery lists two-star / three-star dish targets. These are completed orders, not distinct recipes or ingredients. Multiplayer scales these values using section 4.

| Level | Shift | Seconds | Easy | Normal | Hard | Normal mastery | Recipe variety E/N/H |
|---|---|---:|---:|---:|---:|---|---|
| 1-1 | First Shift | 150 | 3 | 4 | 5 | 6 / 8 | 1 / 2 / 2 |
| 1-2 | Lunch Rush | 180 | 4 | 5 | 6 | 7 / 10 | 2 / 3 / 3 |
| 1-3 | Hot Kitchen | 180 | 4 | 5 | 6 | 7 / 10 | 2 / 3 / 3 |
| 1-4 | Double Shift | 200 | 5 | 6 | 8 | 9 / 12 | 2 / 3 / 3 |
| 1-5 | Dishes Kitchen | 170 | 6 | 8 | 10 | 12 / 16 | 2 / 3 / 3 |
| 1-6 | Café Service | 170 | 6 | 8 | 10 | 12 / 16 | 3 / 5 / 7 |
| 1-Boss | Dinner Inferno | 210 | 6 | 8 | 10 | 12 / 16 | 2 / 3 / 3 |
| 2-1 | Maple Morning | 210 | 5 | 6 | 8 | 9 / 12 | 2 / 3 / 3 |
| 3-1 | Kopitiam Corner | 210 | 5 | 6 | 8 | 9 / 12 | 2 / 3 / 3 |
| 4-1 | Lantern Lane | 210 | 5 | 7 | 9 | 10 / 14 | 2 / 3 / 3 |
| 5-1 | Bubbling Courtyard | 210 | 5 | 7 | 9 | 10 / 14 | 2 / 3 / 3 |
| 6-1 | Flame-Grilled Rush | 210 | 6 | 8 | 10 | 12 / 16 | 2 / 3 / 3 |
| 7-1 | Satay Street | 210 | 6 | 8 | 10 | 12 / 16 | 2 / 3 / 3 |

Dishes Kitchen and Café Service have higher volume because their current recipes largely use prepared items. New cuisines start with lower targets to allow learning. Progression must increase skill demand, not blindly increase the dish count on every map.

Let B be the solo Normal clear target and M the party multiplier. Difficulty target multiplier D is 0.75 / 1.00 / 1.25 for Easy / Normal / Hard. Round once, at the end:

```text
oneStar   = max(1, roundHalfUp(B * D * M))
twoStars  = max(oneStar + 1, roundHalfUp(B * D * M * 1.45))
threeStars = max(twoStars + 1, roundHalfUp(B * D * M * 2.00))
```

Only an exact recipe match against an active order increments completed dishes. Partial, wrong, expired, and duplicate serve events never count. At time zero, freeze results and calculate the highest reached threshold. Reaching one star early does not end the shift. Unfinished tickets at the final buzzer are cancelled without timeout penalties; earlier expirations retain their penalties.

## 3. Difficulty changes

| Setting | Easy | Normal | Hard |
|---|---|---|---|
| Clear/mastery target multiplier | 0.75 | 1.00 | 1.25 |
| Customer patience multiplier | 1.35 | 1.00 | 0.85 |
| Order interval multiplier | 1.25 | 1.00 | 0.85 |
| Manual preparation/washing duration | 0.85 | 1.00 | 1.00 |
| Cooking duration | 1.00 | 1.00 | 1.00 |
| Cooked-to-burnt grace duration | 1.50 | 1.00 | 0.80 |
| Movement / dash speed | 1.00 | 1.00 | 1.00 |
| Wrong / expired order score penalty | 5 / 8 | 10 / 15 | 15 / 20 |
| Fire spread interval, where enabled | 1.50 | 1.00 | 0.85 |
| Boss rush arrival-rate multiplier | 1.15 | 1.30 | 1.50 |

Here “speed” primarily means service pace: Hard introduces customers faster and gives less time to respond. Stable movement and cooking times preserve learned controls. Easy shortens repetitive manual work. Burn tuning changes only timestamps after the cooked transition; preserve ordered warning/burn stages. A warning occurs at the same fraction of the resulting cooked-to-burnt window as in the source data.

Keep existing fire eligibility and activation times; never add fire to a map that lacks it. Tutorial 1-1 has no hazards on any difficulty. Boss rush begins at the existing 150 seconds, announces itself five seconds beforehand, and replaces the current abrupt 2x rate jump. Use the arrival floor in section 5.

Recipe pools are authored per difficulty using existing recipe IDs:

- 1-1: Easy salad; Normal/Hard salad and burger. Normal/Hard opening ticket is salad.
- 1-2 through 1-4 and 1-Boss: Easy salad/burger; Normal/Hard add deluxe.
- 1-5: Easy ramen/sushi; Normal/Hard add pizza.
- 1-6: Easy coffee/latte/milkshake; Normal adds matcha_latte/ramen; Hard adds sushi/pizza.
- 2-1 through 7-1: Easy uses each world's recipe_1 and recipe_2; Normal/Hard add recipe_3.

For each selected pool, author an explicit simple-to-complex order based on ingredient acquisition, manual work, cooking, and walking, not display name. Use first/middle/last relative weights 5:3:1 on Easy, 3:2:1 on Normal, and 2:3:3 on Hard. For one recipe use 1; for two use first/last weights; for longer pools all interior entries use the middle weight. First two tickets select the simplest eligible recipe. Limit identical consecutive recipes to two when alternatives exist. This is pacing protection, not performance-dependent difficulty.

Never silently remove an ingredient from a named recipe. Future simplified recipes need their own IDs, icons, and labels.

## 4. Solo, couch co-op, and LAN co-op

The existing runtime supports 1–2 local chefs and up to 6 LAN chefs. All use the same resolver and shared team goal.

| Active chefs at start | Workload multiplier M | Normal active ticket cap | Minimum reachable prep/cook capacity for recipes that need it |
|---:|---:|---:|---|
| 1 | 1.00 | 3 | 1 workstation of each required type |
| 2 | 1.60 | 4 | 1 workstation of each required type |
| 3 | 2.10 | 5 | 2 workstations of each required type |
| 4 | 2.55 | 6 | 2 workstations of each required type |
| 5 | 2.95 | 7 | 3 workstations of each required type |
| 6 | 3.30 | 8 | 3 workstations of each required type |

Easy cap = max(2, Normal cap - 1); Hard cap = min(9, Normal cap + 1). Patience is not divided by player count. No artificial preparation speed buff for multiplayer. Sublinear targets account for travel, congestion, and coordination.

Example: 1-4 Normal requires 6/9/12 dishes solo, 10/14/19 with two chefs, and 20/29/40 with six chefs. 1-4 Easy solo requires 5/7/9; Hard solo requires 8/11/15.

Six-player support requires usable kitchens, not merely six player sprites. Author compact variants for 1–2 chefs, medium for 3–4, and large for 5–6 where required. Validate distinct safe spawn positions, access to every recipe station, and working lanes. Station counts above are minimum gates, not proof of sufficient throughput. Show the supported party range on the level card; do not advertise six-player balance for an unvalidated map.

Freeze participant count, difficulty, targets, layout, and seed at match start. Disable late join for the initial release. A dropped guest immediately stops supplying input; the host may pause the whole simulation for up to 30 seconds to reconnect. If the roster cannot be restored, offer retry with the remaining chefs (fresh resolved settings) or continue as an unranked practice run. Never lower live targets to farm easy stars. Host loss aborts the run without progression rewards; host migration is out of scope.

## 4.1 Finite plates and automatic dirty returns

Replace unlimited plate dispensing with one finite, shared plate inventory per kitchen. Serving automatically transfers the used plate into the washer's dirty-return queue and leaves the chef's hands empty. Players can leave dirty plates queued and wash them later; washing remains a manual task.

Initial plate stock is a balance proposal:

| Chefs | Easy | Normal | Hard |
|---:|---:|---:|---:|
| 1 | 4 | 3 | 2 |
| 2 | 5 | 4 | 3 |
| 3 | 6 | 5 | 4 |
| 4 | 7 | 6 | 5 |
| 5 | 8 | 7 | 6 |
| 6 | 9 | 8 | 7 |

Normal stock = chefs + 2; Easy adds one plate; Hard removes one. Every clean-plate pickup point draws from the same stock, so multiple racks never multiply the supply. Empty racks display “No clean plates — wash dishes.” Clean plates can be returned to a rack without creating a new plate.

Plate lifecycle:

```text
Clean rack → carried / counter / plated → served
     ↑                                    ↓
     └──── manually washed ← dirty-return queue
```

- Every submitted nonempty clean plated dish returns its plate, whether graded perfect, partial, or wrong. Rejecting an empty plate, dirty plate, or unplated ingredient does not transfer anything. Order expiration does not consume a physical plate.
- Dirty returns enter one shared FIFO queue accessible at all washers. Each washer reserves one queued plate when an empty-handed chef holds interact. Only one chef contributes washing progress at a given washer; different washers can process different plates simultaneously.
- Keep the existing sink washing duration from content, multiplied by the difficulty's manual-work duration. Releasing interact preserves that washer's progress; no unattended washing occurs. Finishing returns the clean plate directly to the shared rack. Continuing to hold starts the next queued plate.
- A busy washer never blocks serving: dirty plates wait in the queue. Queue capacity equals the total physical plate stock, so every owned plate always has a return slot. Do not overwrite an in-progress plate.
- Scraping plated food into the trash leaves the plate dirty and held. It does not clean or destroy the plate. A chef can deposit that dirty plate at a washer to join the same queue; only washing makes it reusable. Trashing a clean empty plate leaves it clean and held.
- Plates on counters, carried by chefs, on the floor, or in flight remain part of the finite stock. Never destroy plates in trash or hazards. Recover a plate that leaves playable bounds or is stranded by a disconnect into the dirty queue, clearing its previous owner/location atomically. A retry resets inventory to the configured starting stock.

Invariant: `cleanStock + platesInWorldOrHandsOrFlight + dirtyQueued + washing = initialStock`. A plate occupies exactly one category. Give each plate a stable ID; pickup, serve, return, wash completion, and recovery are atomic host-owned transitions, including when two chefs act in the same frame.

Show clean stock on the rack and queued dirty count plus progress at each washer. Shared queue counts must be visually labelled as shared. Sync plate IDs, stock, queued returns, and washer reservations/progress in multiplayer snapshots. Late or repeated network inputs must never duplicate a plate or wash reward.

Every supported layout must have a reachable clean rack and washer. For 3–4 chefs provide at least two accessible washers; for 5–6 provide at least three, subject to throughput playtesting. Solo remains fully playable: the player chooses when to stop cooking and wash. Include washing travel, finite stock, and washer contention in target feasibility testing; do not assume the previous unlimited supply when approving dish targets.

## 5. Order pacing and capacity

Targets need enough actual tickets to be achievable. Do not merely reuse current intervals: several current arrival schedules cannot supply the proposed three-star workload.

Author a reference preparation budget T per recipe and layout, measured from ingredient acquisition through serving by one chef. Include walking and manual actions; account for overlapping passive cooking. These measurements are release inputs, not invented constants. For each resolved level:

```text
openingDelay = 3 seconds
closingReserve = maximum reference preparation budget in selected pool
arrivalWindow = duration - openingDelay - closingReserve
plannedTickets = ceil(threeStars * 1.20 * max(1, difficultyInterval))
meanInterval = arrivalWindow / max(1, plannedTickets - 1)
rampedInterval = meanInterval * lerp(1.15, 0.85, serviceProgress)
actualInterval = max(2 seconds, rampedInterval * difficultyInterval / rushRate)
```

`serviceProgress` is elapsed time since the opening ticket divided by arrivalWindow, clamped to 0–1. Divide intervals by the boss rush rate only during the rush. Party workload is already included in threeStars; do not multiply arrival rate by M again. The extra difficulty interval factor deliberately adds queue pressure beyond the increased targets and must be included in capacity testing. Slower-than-Normal intervals receive a compensating ticket budget so Easy cannot make three stars impossible merely by withholding orders.

Opening ticket appears after three seconds. When full, hold one pending arrival without accumulating a backlog; refill one slot when space becomes available. Never burst a hidden backlog onto the screen. Stop arrivals after `duration - closingReserve`. An order's initial patience is max(recipe timeLimit × difficulty patience, reference preparation budget × 1.20); store both initial and remaining patience on the live order for consistent HUD fractions and time bonuses.

Before release, simulate each recipe sequence and measure the constrained kitchen throughput. If the arrival floor, queue cap, station capacity, or closing reserve makes three stars infeasible, reject that configuration and lower targets or improve the layout. Do not silently weaken settings at runtime. Ticket availability alone is not proof that a chef can execute the work.

## 6. Unlocks, rank, and rewards

Unlock the next World 1 shift only after earning at least one star on any difficulty. Replace index-based unlock arithmetic with explicit prerequisite IDs. Destination worlds remain open, preserving current exploration behavior; subsequent shifts in each destination can use explicit prerequisites. Failed shifts never unlock successors.

Persist best stars, best score, and completed dishes separately by `(balanceVersion, levelId, difficulty, mode, partySize)`. `mode` is solo, localCoop, or lanCoop. Campaign unlocks are shared across these modes. Difficulty changes never erase a record. Existing score-based stars become labelled legacy records and retain earned access; do not fabricate dish counts during migration.

Chef rank is cosmetic. Proposed XP needed to advance from rank L to L+1 is `100 + 25*(L-1)`; cumulative XP to reach L is `100*(L-1) + 25*(L-1)*(L-2)/2`. Retain existing XP totals when migrating. Give every participating co-op player the same team reward so chopping, washing, and serving are equally valuable.

At the final buzzer award `10*stars + min(20, floor(20*completed/threeStars))` XP, plus a once-per-level 40 XP first-clear bonus. Coins are `5*stars`; no first-clear coin bonus. Abandoned, aborted, and practice runs earn none. Zero-star completed runs can earn bounded dish XP. Avoid multiplying rewards by raw team score or party size. Use a persisted run ID for idempotent reward application. Cosmetic unlocks can use existing chef titles; no gameplay upgrades are required.

## 7. Framework contract

Add JSON tuning files registered by content_index.json, rather than embedding multipliers in screens:

- `balance/difficulty_profiles.json`: difficulty multipliers, penalties, queue offsets, rush rates.
- `balance/party_profiles.json`: player counts, workload factors, ticket caps.
- `progression/campaign.json`: explicit prerequisite graph and open destinations.
- Existing level records: `balanceVersion`, `baseDishTarget`, difficulty recipe pools, preparation budgets, supported party variants, optional explicit target and plate-stock overrides. Difficulty/party profiles supply default plate counts using section 4.1.

Keep layout/item/recipe registries immutable. Add pure Dart `DifficultyProfile`, `PartyProfile`, `LevelBalanceDef`, and `ResolvedMatchConfig`. A `MatchBalanceResolver` validates the selected combination and produces one immutable config containing duration, thresholds, weighted pool, patience budgets, processing/grace modifiers, pacing, layout, seed, and version. Overrides replace named final values and are validated after resolution; they do not multiply an already resolved value again.

Runtime consumers:

| Existing code | Required integration |
|---|---|
| `ContentDatabase` / `ContentValidator` | Load profiles, include them in content hash, validate references and numeric bounds |
| `LevelDef` / `LevelLoader` | Resolve balance and select supported layout variant |
| `OrderSystem` / `Order` | Seeded selection, configurable caps and patience, stable order IDs, exact completion counter |
| `Scoring` | Resolved penalties; partial serves award zero score to prevent repeatedly farming an open order |
| `ChaosKitchenGame` | Use resolved timers, station modifiers, and dish-based results |
| New `PlateInventory` / existing station interactions | Finite shared stock, stable plate IDs, automatic dirty returns, washer reservations, manual washing, and conservation checks |
| `Progress` / `ProfileSettingsService` | Persistent versioned records, explicit unlock graph, idempotent rewards |
| `protocol.dart` / host / client / bridge | Synchronize config, counters, timers, finish result, and run ID |
| Level select / lobby / HUD / results | Preview resolved targets and show team progress and next-star target |

Network host owns RNG, timer, order creation, serving, counters, scoring, and results. Start messages include resolved config, seed, roster, run ID, content hash, and balance version. Clients verify compatibility before ready/start and never independently calculate authoritative targets or stars. Extend snapshots with order IDs, initial patience, completed dishes, and resolved thresholds; finish messages include the authoritative record. Bump protocol version from ck2 when changing the wire contract, including stub implementations. LAN authority prevents accidental disagreement; it is not a secure competitive leaderboard system.

Do not mutate shared Recipe.timeLimit or LevelDef when changing difficulty. UI previews and the actual game must call the same resolver. Persist settings, results, and reward receipts atomically with a schema version; reject invalid saved values and retain a last-known-good save.

## 8. Player-facing flow

Level card: duration, recipe icons, difficulty selector, supported chefs, and all three dish thresholds. Example: “Normal · 2 chefs · 3:20 · Serve 10 dishes” with star markers at 10 / 14 / 19.

Lobby: host selects difficulty; everyone sees the resolved settings. Changing level, difficulty, or roster clears guest readiness. Disable start until every participant has accepted the same configuration.

HUD: show “Served 7 / 10”, next star, time remaining, and customer tickets. When a star is secured, show a brief celebratory marker; preserve kitchen visibility. Results show stars, completed/required dishes, missed orders, score, XP, and the relevant mode/difficulty record. Retry preserves settings; switching difficulty happens before the next run.

## 9. Validation and release gates

Current implementation gaps found during inspection:

- Score-based stars and static order limits do not account for party size.
- `Progress.record` can unlock the next shift even with zero stars; progression lives only in memory.
- Partial serves can repeatedly award points without closing an order.
- Plate dispensers currently create unlimited plates; serving leaves a dirty plate in the chef's hands, and trash incorrectly cleans it. Replace these paths together with section 4.1's finite inventory and automatic return lifecycle.
- `burger_recipe_3` requires four ingredients, but `_tryCombine` currently caps plate contents at three. Resolve plate capacity from supported recipes (with a validated upper bound) before enabling that recipe in the proposed pool.
- Existing boss rate doubling and per-level arrival intervals must be replaced together, not stacked with the new profiles.

Implementation checks:

1. Resolver: all 13 levels × 3 difficulties × 6 party counts, rejecting unsupported layouts; exact rounding examples; no shared-data mutation; invalid profiles and prerequisite cycles rejected.
2. Order lifecycle: exact versus partial serve, repeated input, queue saturation, opening/closing windows, expiration, final-buzzer ordering, fixed seed reproducibility, scaled patience fractions.
3. Gameplay: each recipe craftable with reachable stations and sufficient plate capacity; safe spawn positions; cooking stage order preserved; solo can traverse every route.
4. Network: config mismatch rejection, readiness reset, authoritative results on all peers, disconnect/practice handling, and no duplicated rewards after repeated finish messages.
5. Persistence: failed run cannot unlock; first clear and reward receipt survive restart; legacy records migrate without loss of access.
6. Human playtests: desktop and touch, novice and practiced solo, 2-player couch, and 2–6-player LAN. Record completions, misses, idle/full queue time, per-recipe service times, burns, and congestion by balance version.
7. Plates: conserve total stock through pickup, throw, drop, serve of every grade, trash, wash, and recovery; empty racks cannot dispense; busy washers cannot lose returns; shared racks cannot duplicate supply; simultaneous chefs cannot reserve the same plate; paused washing resumes correctly; multiplayer snapshots agree on inventory; retries reset exactly once.

Initial tuning goals, not measured claims: 85–95% novice first-clear rate on Easy, 60–80% after one practice attempt on Normal, and 35–55% first-clear rate for practiced teams on Hard. Three stars should require clean execution without depending on lucky recipe draws. Compare repeated seeds and actual bottlenecks before changing a global multiplier.

Implementation sequence: resolver/content validation → dish objectives and safe order pacing → host/client contract → persistence and unlock migration → UI → measured per-map balance. The runtime, UI, LAN contract, and persistence now implement this framework.


## Implementation notes

- Profiles, targets, and pools are loaded from registered JSON and included in the content hash. Preparation budgets are explicit estimates, not measured values.
- Existing layouts remain available for 1–6 chefs. Dedicated larger layouts and additional workstation/washer capacity remain a release-balance task; six-player settings are provisional and need congestion playtests.
- Guest disconnects immediately make the remainder a practice run and recover a carried plate. The initial implementation has no 30-second reconnect pause; returning to the lobby allows a fresh run with remaining chefs.
- Dirty plates are represented by stable inventory IDs in the shared washer queue. Wash progress is reserved per station, survives release, and returns clean stock automatically.
- Automated pacing checks cover all 234 combinations for sufficient potential tickets; they do not claim a human can meet every three-star target.
