# Skill: Branching Narrative, Choice Economics & Ending Matrices

Unified reference merged and deduplicated from:
- `Ru5Kasper/game-narrative-design-skill` (`SKILL.md`, `references/design.md`)
- `wion4/narrative-forge` (`SKILL.md`, `story-architect.md`)
- `vl4dt/godot-skills` (`godot-dialog-systems`, `godot-state-management`)

## 1. Data-Driven Story Graph (JSON Schema)

Keep narrative data completely decoupled from GDScript logic in `res://data/story_events.json` and `res://data/endings.json`.

Required event schema:
- `id`: unique snake_case identifier (`ch1_e1`).
- `chapter`: integer `1..5`.
- `age`: protagonist age displayed in HUD and driving sprite aging (`18/30/45/60`).
- `bg`: background key (`bg_youth_dawn`, `bg_career_day`, `bg_home_evening`, `bg_crisis_night`, `bg_finale_sunset`).
- `title`: short, concrete Russian scene title (2–4 words).
- `text`: 2–3 dry, specific sentences (≤ 220 characters for mobile readability).
- `require_flag`: `null` or exact flag string that gates conditional callback events.
- `choices[]`: 2–3 options per event:
  - `id`, `label` (action verb + concrete object),
  - `preview_up` / `preview_down` (honest qualitative stat keys, zero numeric spoilers),
  - `is_heavy` (bool; displays `[Цена]` when setting a lasting responsibility flag or harsh cost),
  - `delta` (exact integer deltas for all 5 stats),
  - `set_flags` (array of responsibility flag strings),
  - `consequence_note` (one crisp past-tense sentence logged for the ending recap).

## 2. State, Flags & Deferred Consequences

- **Bounded axes (`0..100`, `clampi`):** `health`, `wealth`, `bonds`, `integrity`, `freedom`. Every choice produces real friction — rarely free upgrades.
- **Persistent flags (`flags: Dictionary`):** store irreversible decisions (leaving home, betraying/backing a friend, shady loan, burnout, fixing or burying past wrongs).
- **Callback gating:** conditional events (`require_flag != null`) pay off earlier choices across chapters (`ch1` -> `ch3`/`ch4`, `ch2` -> `ch4`, `ch1` -> `ch5`) so the player recognizes *their* history.
- **Fail-fast collapse:** check `health <= 0` immediately after every choice to trigger `too_soon` mid-story instead of letting a depleted protagonist finish normally.

## 3. Honest Preview UX (No Numeric Spoilers)

- Never hide catastrophic downsides behind deceptive wording or expose raw math (`+12`, `-14`).
- Derive `preview_up` and `preview_down` strictly from the signs of `delta`: every stat with `delta > 0` belongs in `preview_up` and every stat with `delta < 0` belongs in `preview_down`.
- Mark heavy, irreversible responsibility choices with `[Цена]`.

## 4. Ending Evaluation Matrix

Order ending checks deterministically from most specific / acute to fallback:
1. `too_soon` — `health <= 0` at any point (immediate trigger).
2. `golden_cage` — high `wealth` (≥ 65), low `freedom` (≤ 42) or low `bonds` (≤ 42) with compromised integrity or unfixed debt.
3. `quiet_atonement` — `fixed_old_wrong == true`, `integrity >= 62`, solid `bonds >= 45`.
4. `lived_for_others` — `lived_for_others == true` and low `freedom <= 45` (or high `bonds >= 65` with `freedom <= 48`).
5. `lone_horizon` — high `freedom >= 68` and low `bonds <= 42`.
6. `warm_evening` — `bonds >= 65`, `integrity >= 55`, `health >= 35`.
7. `ordinary_balance` — grounded fallback when no extreme dominates.

Verify via automated simulation that **every** ending and **every** flag is reachable.

## 5. Grounded Prose Rules (Zero AI-Slop)

- **Write concrete, dry, lived-in facts:** rent sums, missed calls, wet shoes, ledger discrepancies, doctor visits, silence at the kitchen table.
- **Ban melodrama & lectures:** no "you became a better version of yourself", no "destiny smiled", no moralizing narrator judgments.
- **Keep choice labels balanced:** avoid obvious "good vs evil" framing; show why a tired or pressured person would pick either option.
- **Endings state outcomes plainly:** show the facts of the life built plus the player's own `consequence_note` ledger.
