# CombatPulse: design

Date: 2026-12-07 · Status: approved 2026-12-07

## Intent

The user raids on WoW Classic Era (realm Firemaw; warrior Fakecrits, rogue Fullbis) and today runs Details
(damage meter) and ThreatClassic2 (threat meter) side by side. They want **one new addon of their own** that
shows **damage/DPS and threat** during a fight in a **modern, slick, movable** window, with the numbers computed
the way Details and ThreatClassic2 compute them. (They did not say what bothers them about the current pair;
the goal as stated is one clean combat display replacing both during fights.)

## Goals

1. **Damage table**: one row per group member, pets merged into their owner. Columns: name, total damage,
   DPS. Current fight only.
2. **Threat table**: one row per group member and pet, on the mob you are looking at, ranked like
   ThreatClassic2. Column: threat %.
3. **Three layouts**, switchable at any time from a three-way switch in the window header:
   - **Side by side**: one wide window, damage left, threat right.
   - **Stacked**: one narrow window, threat on top, damage below.
   - **Two windows**: damage and threat each in its own window, moved independently.
4. **Class-colored bars**; **your own row is a red bar** (instead of your class color) in both tables.
5. **Movable**: drag by the header; lockable; scalable. Position(s) and layout remembered per character.
6. **Keep the last fight**: when combat ends, both tables freeze with the final numbers and stay until the
   next fight starts. The header shows "Last fight · m:ss" and the window dims slightly.

## Non-goals

- Fight history, segments, overall/session totals, per-spell breakdowns (user chose "current fight only").
- Healing, damage taken, interrupts, deaths or any other meter.
- Syncing data with other players' addons.
- Threat warnings, sounds, "pull aggro" bars or threat per second (the user's WeakAuras cover alerts).
- CurseForge release for now (repo is prepared for it; publishing later on request).

## Anti-goals (would make it a failure even if it "works")

- Damage or threat numbers that disagree with Details / ThreatClassic2 for the same fight (beyond the game
  limits below).
- Noticeable cost in 40-player raids (frame drops from combat-log handling or UI refresh).
- Clutter: anything beyond the header switch and a right-click menu.

## Constraints

- **Client**: Classic Era 1.15.9, `## Interface: 11509` (list 11500–11509 like TransmuteTimer). Era API only;
  verify any API against the `classic_era` branch of Gethe/wow-ui-source when unsure.
- **Game limits** (same for Details / ThreatClassic2): the combat log only reports events within its range,
  so far-away players' damage is missed; the threat API only reports threat on one specified unit, never on
  every mob at once.
- **No third-party libraries** (approach chosen below).
- **Repo conventions** (see `AddOns/CLAUDE.md`): folder and public GitHub repo
  `clualess-wow-addons/CombatPulse`, `.toc` with `@project-version@` and an empty `X-Curse-Project-ID` slot,
  `.gitignore` as in TransmuteTimer, `.github/workflows/release.yml` copied from TransmuteTimer (unused until
  a CurseForge project exists).
- **Testable offline**: the damage and threat calculations live in plain Lua modules that a fake-client test
  (`lua tests/run.lua`) can drive without the game, like the user's WeakAura tests.

## Approaches

1. **Standalone, no libraries** — **chosen.** Our own combat-log reader with Details' damage rules, threat
   from `UnitDetailedThreatSituation` with ThreatClassic2's rules, UI from plain frames in a flat modern style.
   Small, fast, nothing third-party to update.
2. Ace3 + LibSharedMedia — same numbers plus a full options page, profiles and any installed font/bar
   texture. Rejected: heavier, embedded libraries need updating, and the user wants a simple panel.
3. A new face on Details + ThreatClassic2 — display only, reading their computed data. Rejected: both addons
   must stay installed and running (defeats replacing them) and their updates could break it.

## Decided behavior

### Damage (rules from Details)

Source: Details `core/parser.lua` (build 20261124), checked 2026-12-07. Line numbers refer to that file.

- **Events counted** (5206-5220): `SWING_DAMAGE` (as spell "Melee"), `RANGE_DAMAGE`, `SPELL_DAMAGE`,
  `SPELL_PERIODIC_DAMAGE`, `SPELL_BUILDING_DAMAGE`, `DAMAGE_SHIELD` (Thorns-type), `DAMAGE_SPLIT`, and
  `SWING_MISSED` / `RANGE_MISSED` / `SPELL_MISSED` / `SPELL_PERIODIC_MISSED` with `missType == "ABSORB"`
  (fully absorbed hit; its `amountMissed` counts, 2169-2181). Not counted: `ENVIRONMENTAL_DAMAGE` (never
  credited to a player), `SPELL_EXTRA_ATTACKS` (the extra swings arrive as `SWING_DAMAGE`), `SPELL_DRAIN`,
  `SPELL_LEECH`.
- **Amount** (1101-1113): `amount + absorbed`; inside an instance (zone type `party` or `raid`) subtract
  `overkill + 1` when `overkill > 0`. In the open world overkill is kept. Resisted/blocked are not added.
- **Who gets credit**: only group actors are shown (Details default "group" mode): you and your party/raid
  members, recognized by source flags with any of `COMBATLOG_OBJECT_AFFILIATION_MINE/PARTY/RAID` (0x7) or a
  GUID in the current roster. Damage by a pet, guardian or totem is credited to its owner (owner total
  includes it; pets get no row of their own). Damage by anyone else is ignored.
- **Pet owners** (Details sources, in order of use): `SPELL_SUMMON` events (source = owner, dest = summoned
  unit); unit tokens `pet`, `partypetN`, `raidpetN` read at combat start, on `UNIT_PET` and on roster changes;
  as a last resort, for an unknown source whose flags have `COMBATLOG_OBJECT_TYPE_PET/GUARDIAN`, the owner
  name from the unit's tooltip line "<Owner>'s Pet / Guardian / Minion" (cache the answer, also "no owner").
  Unresolved pets are ignored, like Details.
- **Excluded as friendly fire** (1282-1362): inside an instance, when source and target are both group
  members (or a group member's pet); outside, when both flags are `COMBATLOG_OBJECT_REACTION_FRIENDLY` or
  both are group players. This also excludes damage to yourself. Hostile and neutral targets count.
- **Ignore lists**: Details' spell and NPC ignore lists contain only retail IDs; none needed for Era.

### Fight start and end

Source: Details `core/parser.lua` 936-980, 5760-5766, 6427-6431; `functions/util.lua` 1842-1953;
`core/control.lua` 784.

- **Start**: the first counted damage event while no fight is running, if it is not a periodic tick and
  either the source is a group member (flags 0x7) who is `UnitAffectingCombat`, or the target is a group
  member who is in combat, or you are solo and the source is you. Exception: a periodic tick of yours may start
  a fight if the last one ended more than 10 s ago. `PLAYER_REGEN_DISABLED` alone does not start a fight.
  Starting a fight resets the damage table and drops the frozen view.
- **End**: whichever comes first:
  - a 1 s check finds no group member `UnitAffectingCombat` and you are not in combat lockdown;
  - solo, `PLAYER_REGEN_ENABLED`;
  - `ENCOUNTER_END`.
  While you have the Vanish buff the fight is not ended (a rogue vanishing mid-fight). Check both ranks'
  buffs, 11327 (rank 1) and 11329 (rank 2); Details only checks 11327, which misses level-60 rogues
  (builder-check finding, our call).
- **Too short**: inside an instance, a fight under 5 s is discarded and the previous fight's frozen results
  come back (Details `minimum_combat_time`, not applied in the open world).
- At the end, both tables freeze (see Window).

### DPS

DPS = player's damage this fight ÷ fight duration ("effective" time; Details default and the user's setting
`time_type = 2`; `class_combat.lua` 947-955): duration = now − fight start while running, end − start after
it ends, never below 0.1 s. Same divisor for every row.

### Threat (rules from ThreatClassic2 2.80, `core/core.lua`)

- **Mob**: your target if hostile, else your target's target if hostile, else your target
  (`UpdatePlayerTarget`: hostile = not friendly, or reaction ≤ 4 and not assistable). The mob's name is shown
  in the threat header.
- **Units**: in a raid `raid1..N` and `raidpet1..N`; otherwise `party1..N`, `partypet1..N`, `player`, `pet`.
- **Per unit**: `isTanking, _, threatPercent, rawPercent, threatValue = UnitDetailedThreatSituation(unit, mob)`;
  a tanking unit counts as 100 %. Units with no threat value (not on the table) are not listed.
- **Order**: threat % descending, ties broken by raw threat value descending (`Compare`). Scaled percent
  (ThreatClassic2 default "raw percent" off).
- **Refresh**: on `UNIT_THREAT_LIST_UPDATE` for the mob unit, target changes, roster changes, combat start/end;
  at most every 0.2 s (ThreatClassic2 `updateFreq`). While the mob is your target's target, poll every 0.2 s
  in combat (the game sends no threat events for that unit).
- **Keeping the last list** (the user wants the last fight's numbers kept until the next fight): the game
  clears a mob's threat list the moment it dies, resets or you die, usually before the fight-end check runs.
  So the threat module always keeps a copy of the **last non-empty list** together with that mob's name.
  The frozen view after a fight shows that copy (header: the mob's name). *(Builder-check finding; resolved
  from the user's "keep the stats of the last combat", our call.)*
- **Target dies during a live fight**: keep showing that mob's last list, dimmed, with "(dead)" after its
  name, until you target another hostile mob; then switch to the new mob's list. Avoids a blank flicker between
  kills. *(Our call; ThreatClassic2 blanks instead.)*

### Window

- **Look** (mockup the user picked from): dark translucent panel (~92 % opaque), 1 px subtle border, rounded
  corners, soft shadow; small uppercase header with the table name on the left and the timer / mob name on
  the right; rows ~20 px with class-colored gradient bars, name left, numbers right (damage table: total in
  grey then DPS in white, e.g. `33.6k   800`); bars scaled to the top row.
- **Your row**: red bar (instead of class color) in both tables.
- **Rows**: up to 10 per table; if you are not in the top 10 your row replaces the 10th, keeping your rank.
- **Numbers**: totals abbreviated (`38.2k`, `1.24m`), DPS whole numbers, threat `91%`.
- **Header switch**: three small icons (side by side · stacked · two windows). In "two windows" each window
  has its own header and the switch appears in both.
- **Right-click a header**: menu with Lock position, Scale (slider or presets), Reset position, Layout.
  Slash command `/cp` (and `/combatpulse`) opens the same menu or toggles the window.
- **States**: during a fight, fully opaque and live; after a fight, frozen numbers, header "Last fight · m:ss",
  window at ~80 % alpha; before any fight, empty tables with a short hint ("No fight yet").
- **Refresh rate**: damage table redrawn at most every 0.3 s; threat at most every 0.2 s; nothing redrawn
  while frozen.
- **Saved per character** (`SavedVariablesPerCharacter`): layout, positions of each window, lock, scale.

## Left to the builder

File/module layout, frame construction, textures and exact colors (class colors from `RAID_CLASS_COLORS`),
icon glyphs for the switch, pixel sizes, number-format thresholds, how the combat-log handler stays cheap
(e.g. GUID → owner cache, no table churn per event), test harness shape.
