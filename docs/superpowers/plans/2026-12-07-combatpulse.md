# CombatPulse Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A WoW Classic Era addon showing a damage/DPS table and a threat table for the current fight in one
modern, movable window (three switchable layouts), with Details' damage rules and ThreatClassic2's threat rules.

**Architecture:** Plain-Lua logic modules (format, roster/pets, damage, fight lifecycle + combat-log handler,
threat, row building) share the addon namespace `ns` and only read WoW globals, so `lua tests/run.lua` drives
them against a fake client. A thin UI layer (tables, windows, layouts, menu) renders row lists; `Core.lua`
wires events, the update driver, saved variables and the slash command.

**Tech Stack:** Lua 5.1 (WoW) / any Lua 5.4+ for tests; WoW Classic Era 1.15.9 API; no libraries.

**Spec:** `docs/superpowers/specs/2026-12-07-combatpulse-design.md` (read it; this plan argues from it).

## Global Constraints

- Addon folder and repo name `CombatPulse`; public GitHub repo `clualess-wow-addons/CombatPulse`; addon lives
  at `/Applications/World of Warcraft/_classic_era_/Interface/AddOns/CombatPulse` (repo root).
- `.toc`: `## Interface: 11500, 11501, 11502, 11503, 11504, 11505, 11506, 11507, 11508, 11509`,
  `## Title: CombatPulse`, `## Author: pankotsias`, `## Version: @project-version@`,
  `## SavedVariablesPerCharacter: CombatPulseDB`, `## X-Curse-Project-ID:` left for later.
- No third-party libraries. Era API only; when unsure check the `classic_era` branch of Gethe/wow-ui-source.
- Every file starts with `local addonName, ns = ...`; nothing global except `CombatPulseDB`, `SLASH_COMBATPULSE1/2`,
  named frames.
- Combat-log handling must not allocate tables per event (GUID-keyed tables reused).
- Slash commands `/cp` and `/combatpulse`. Saved per character: layout, positions per window, lock, scale.
- Tests: `lua tests/run.lua` from the repo root runs every `tests/test_*.lua`, prints one line per check and
  `OK: N checks` or `FAILED: N of M`, exit code 0/1. Use the repo's Lua (`/opt/homebrew/bin/lua`).
- Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. A group member joins or leaves mid-fight: a joiner is counted from their first hit; a leaver's row stays for
   this fight (name/class remembered by GUID). Test in Task 3.
2. `/reload` or login in the middle of combat (empty state, already in combat): no errors; the first counted hit
   starts a fight. Test in Task 4.
3. A hunter/warlock pet dismissed and resummoned mid-fight (new GUID): the new pet is credited to its owner after
   `UNIT_PET`. Test in Task 2.
4. Entering or leaving an instance mid-fight: the overkill rule follows the zone at the moment of each hit. Test in
   Task 3.
5. 40-player raid load: 50,000 counted hits through the handler grow Lua memory by less than 256 KB and take under
   0.5 s offline. Test in Task 4.

---

### Task 1: Repo, test harness, number formatting

**Files:**
- Create: `CombatPulse.toc`, `.gitignore` (copy `../TransmuteTimer/.gitignore`),
  `.github/workflows/release.yml` (copy `../TransmuteTimer/.github/workflows/release.yml`), `README.md`,
  `Format.lua`, `tests/run.lua`, `tests/fake.lua`, `tests/test_format.lua`
- Already present: `docs/superpowers/specs/2026-12-07-combatpulse-design.md`, this plan

**Interfaces:**
- Produces: `ns.FormatAmount(n) -> string`, `ns.FormatDuration(seconds) -> string`, `ns.FormatPercent(p) -> string`.
- Produces (tests): `tests/fake.lua` returns `F` with `F.reset()` (fresh world), `F.world` (mutable state the fakes
  read: units by token with guid/name/class/exists/combat/friend/reaction/dead/threat, `inRaid`, `numGroup`,
  `instanceType`, `now`, `auras`), installs fake globals (`GetTime`, `UnitGUID`, `UnitName`, `UnitClass`,
  `UnitExists`, `UnitIsDeadOrGhost`, `UnitAffectingCombat`, `InCombatLockdown`, `UnitIsFriend`, `UnitReaction`,
  `UnitCanAssist`, `UnitIsUnit`, `IsInRaid`, `IsInGroup`, `GetNumGroupMembers`, `GetNumSubgroupMembers`,
  `IsInInstance`, `UnitDetailedThreatSituation`, `C_UnitAuras.GetPlayerAuraBySpellID`, `CreateFrame` (fake
  frames that record calls), `GetCVar`, `RAID_CLASS_COLORS`, `COMBATLOG_OBJECT_*` constants, `UNITNAME_TITLE_*`,
  `PET_TYPE_PET`, `PET_TYPE_DEMON`), and `F.load(...)` which loads the given addon files in order with one
  shared `ns` (`loadfile(path)("CombatPulse", ns)`) and returns `ns`. `tests/run.lua` exposes `check(label, got, want)`.

- [ ] **Step 1: Write the failing test** `tests/test_format.lua`

```lua
local ns = F.load("Format.lua")
check("amount < 1000", ns.FormatAmount(950), "950")
check("amount k", ns.FormatAmount(38240), "38.2k")
check("amount 100k+", ns.FormatAmount(382400), "382.4k")
check("amount m", ns.FormatAmount(1240000), "1.24m")
check("duration", ns.FormatDuration(83.7), "1:23")
check("duration zero", ns.FormatDuration(0), "0:00")
check("percent floors", ns.FormatPercent(91.8), "91%")
```

- [ ] **Step 2: Run** `lua tests/run.lua` — expected: FAIL (Format.lua missing).
- [ ] **Step 3: Implement** `Format.lua`: `< 1e3` → `%d` (floor), `< 1e6` → `%.1fk`, else `%.2fm`;
  duration `m:ss` (floor); percent `%d%%` (floor). Write the `.toc` (Global Constraints; file order:
  `Format.lua Roster.lua Damage.lua Fight.lua Threat.lua Rows.lua UI\Table.lua UI\Window.lua UI\Layout.lua
  UI\Menu.lua Core.lua`), README (what it shows, layouts, `/cp`, game limits from the spec), `.gitignore`,
  `release.yml`.
- [ ] **Step 4: Run** `lua tests/run.lua` — expected: `OK: 7 checks`.
- [ ] **Step 5: Commit and create the repo**

```bash
git init -b main && git add . && git commit -m "Scaffold CombatPulse: toc, test harness, number formatting, design + plan"
gh repo create clualess-wow-addons/CombatPulse --public --source=. --remote=origin --push
```

---

### Task 2: Roster and pet owners

**Files:** Create `Roster.lua`, `tests/test_roster.lua`

**Interfaces:**
- Produces `ns.Roster` with:
  - `:Rebuild()` — reads `player`, `pet` and `party1..N`/`partypet1..N` or `raid1..N`/`raidpet1..N`;
    records each member GUID → `{unit, name, class}` and each pet GUID → owner GUID.
  - `:IsMember(guid) -> boolean`, `:Info(guid) -> name, classFile` (also for members who left: info is kept
    until `:ForgetLeft()`), `:ForgetLeft()` (called at fight start).
  - `:UnitOf(guid) -> unitToken|nil` (members only, current roster).
  - `:SetPetOwner(petGUID, ownerGUID)` (from `SPELL_SUMMON`).
  - `:OwnerOf(guid, name, flags) -> ownerGUID|nil` — cached map first; if `flags` has
    `COMBATLOG_OBJECT_TYPE_PET` or `_GUARDIAN` and the GUID is unknown, tooltip scan once and cache the result
    (including "no owner" as `false`).
  - `:ThreatUnits() -> array of unit tokens` in ThreatClassic2 order (raid1..N with raidpet1..N interleaved;
    otherwise partyN/partypetN, then `player`, `pet`); reused array.
- Tooltip scan (Details' Classic path): hidden `GameTooltip` named `CombatPulseScanTooltip`,
  `:SetOwner(WorldFrame, "ANCHOR_NONE")`, `:SetHyperlink("unit:" .. guid)`, read
  `CombatPulseScanTooltipTextLeft(2 + colorblindMode)` (fallback line 1), match patterns built from
  `UNITNAME_TITLE_PET/COMPANION/GUARDIAN/MINION/CHARM/CREATION` (`%s` → `(.*)`) plus the Pet→Demon variant;
  owner name → member GUID by name.

- [ ] **Step 1: Write failing tests** `tests/test_roster.lua`: party of 2 with a hunter pet; checks
  `IsMember(partyGUID) == true`, `IsMember(mobGUID) == false`, `Info(playerGUID)` = name, class;
  `OwnerOf(hunterPetGUID)` = hunter GUID after `Rebuild`; `SetPetOwner(totemGUID, shamanGUID)` then `OwnerOf` =
  shaman; unknown guardian with tooltip line "Fullbis's Guardian" → Fullbis GUID, scanned once (second call does
  not scan again); unknown guardian with no owner line → nil twice, scanned once; raid of 3: `ThreatUnits()` =
  `{"raid1","raidpet1","raid2","raidpet2","raid3","raidpet3"}`; party: `{"party1","partypet1","player","pet"}`.
  **Review Focus 3:** pet dismissed and resummoned with a new GUID, `Rebuild()` (as on `UNIT_PET`) →
  `OwnerOf(newPetGUID)` = owner.
- [ ] **Step 2: Run** `lua tests/run.lua` — FAIL.
- [ ] **Step 3: Implement** `Roster.lua` as above; extend `tests/fake.lua` with a fake tooltip whose line 2 text
  comes from `F.world.tooltips[guid]` and a counter of `SetHyperlink` calls.
- [ ] **Step 4: Run** — all pass.
- [ ] **Step 5: Commit** `git commit -m "Roster: group members, pet owners (summon, unit tokens, tooltip)"`

---

### Task 3: Damage accounting

**Files:** Create `Damage.lua`, `tests/test_damage.lua`

**Interfaces:**
- Consumes: `ns.Roster:IsMember`, `:OwnerOf`, `:Info`.
- Produces `ns.Damage` with:
  - `.Amount(subevent, ...) -> amount|nil, isPeriodic` — `...` is the CLEU payload after the 11 base fields.
    Rules from spec "Damage": counted subevents and the `*_MISSED` + `"ABSORB"` case; `amount + absorbed`;
    when `ns.Damage.InInstance()` is true subtract `overkill + 1` if `overkill > 0`. `SWING_*` payload starts at
    amount (no spell fields).
  - `.InInstance() -> boolean` — `select(2, IsInInstance())` is `"party"` or `"raid"`, read per call.
  - `.Credit(srcGUID, srcName, srcFlags, dstGUID, dstFlags) -> ownerGUID|nil` — member source → itself; pet/
    guardian/totem → `Roster:OwnerOf`; otherwise nil; nil for friendly fire per spec (instance: both sides
    members or members' pets; outside: both `REACTION_FRIENDLY` or both member players); nil when owner is nil.
  - `:Add(guid, amount)`, `:Reset()`, `:Totals() -> table guid→total` (live table, read-only for callers),
    `:Snapshot() -> table` (copy of totals + names/classes), `:Restore(snapshot)`.

- [ ] **Step 1: Write failing tests** `tests/test_damage.lua` (exact values):
  - `Amount("SPELL_DAMAGE", spellId, name, school, 1000, 0, school, 0, 0, 200, ...)` → 1200 (absorbed 200 added).
  - `SWING_DAMAGE` amount 500, overkill 120, in instance → 379; same open world → 500.
  - `SPELL_MISSED ... "ABSORB", false, 300` → 300; `SPELL_MISSED ... "DODGE"` → nil.
  - `SPELL_PERIODIC_DAMAGE` → amount, `isPeriodic == true`; `ENVIRONMENTAL_DAMAGE`, `SPELL_DRAIN`,
    `SPELL_EXTRA_ATTACKS` → nil.
  - `Credit`: member → member; hunter pet → hunter; mob source → nil; member hitting member in instance → nil;
    member hitting self → nil; member hitting a friendly NPC open world → nil; hostile NPC → member.
  - **Review Focus 1:** member B joins mid-fight (`Rebuild`), B's hit credited; member C leaves (`Rebuild`),
    `Totals()[C]` keeps C's damage and `Info(C)` still returns C's name/class.
  - **Review Focus 4:** a hit with overkill 50 while `instanceType="raid"`, then the zone switches to `"none"`,
    a second identical hit: totals = (amount − 51) + amount.
  - `Snapshot`/`Restore` round-trip equals; `Reset` empties.
- [ ] **Step 2: Run** — FAIL.
- [ ] **Step 3: Implement** `Damage.lua`. Payload offsets: spell-type subevents `spellId, spellName, school,
  amount, overkill, school, resisted, blocked, absorbed, ...`; `SWING_DAMAGE` `amount, overkill, school,
  resisted, blocked, absorbed, ...`; `*_MISSED` `[spell fields], missType, isOffHand, amountMissed`.
- [ ] **Step 4: Run** — all pass.
- [ ] **Step 5: Commit** `git commit -m "Damage: Details' counting rules, pet credit, friendly fire"`

---

### Task 4: Fight lifecycle and combat-log handler

**Files:** Create `Fight.lua`, `tests/test_fight.lua`

**Interfaces:**
- Consumes: `ns.Damage.*`, `ns.Roster:*`, `ns.Threat:OnFightStart()` / `:Freeze()` / `:RestoreFrozen(t)` /
  `:SaveFrozen() -> t` (Task 5; stub-safe: call only if `ns.Threat` exists).
- Produces `ns.Fight` with:
  - `:HandleCombatLog(timestamp, subevent, hideCaster, srcGUID, srcName, srcFlags, srcRaidFlags, dstGUID,
    dstName, dstFlags, dstRaidFlags, ...)` — `SPELL_SUMMON` → `Roster:SetPetOwner(dstGUID, srcGUID)`; else
    `Damage.Amount`, `Damage.Credit`; if counted and no fight running, `:TryStart(...)`; if a fight is running,
    `Damage:Add`.
  - `:TryStart(isPeriodic, srcGUID, srcFlags, dstGUID, dstFlags) -> boolean` — spec "Start" rules (group flag
    0x7 + `UnitAffectingCombat` of the member's unit; solo source = you; periodic only if last end > 10 s ago).
    On start: snapshot the previous frozen fight (damage + threat) for the too-short rule, `Damage:Reset()`,
    `Roster:ForgetLeft()`, `Threat:OnFightStart()`, state `running`, `startTime = GetTime()`.
  - `:Tick()` (call every 1 s) — end when no member `UnitAffectingCombat` and not `InCombatLockdown()`, unless
    you have aura 11327 or 11329 (`C_UnitAuras.GetPlayerAuraBySpellID`).
  - `:OnRegenEnabled()` (ends only when solo, same Vanish exception), `:OnEncounterEnd()`.
  - End: `endTime = GetTime()`; if `Damage.InInstance()` and duration < 5 → restore the previous fight (or
    empty state if none); else `Threat:Freeze()` and state `frozen`.
  - `:State() -> "empty"|"running"|"frozen"`, `:Duration() -> seconds` (`max(end or now − start, 0.1)`).
  - `.onChange` callback slot (UI sets it) called on start/end/restore.

- [ ] **Step 1: Write failing tests** `tests/test_fight.lua` (drive with `F.world` and `HandleCombatLog`):
  - Party in combat, member swings a mob → `State() == "running"`, `Totals()` has the swing.
  - A periodic tick as first event → no start; after a fight that ended 11 s earlier, your periodic tick starts one.
  - Mob hitting a member who is in combat → starts (target-side rule).
  - Damage between members (friendly fire) → no start.
  - `Tick` with a member still in combat → running; all out of combat → `frozen`, `Duration()` = end − start.
  - Solo: `OnRegenEnabled` → frozen; with aura 11329 present → still running.
  - In instance, a 3 s fight after a frozen 60 s fight → state `frozen` with the 60 s fight's totals and
    duration; open world 3 s fight → kept.
  - `Duration()` during a fight = now − start; never below 0.1.
  - `SPELL_SUMMON` from a member then the summon's hit → credited to the member.
  - **Review Focus 2:** fresh `ns` (simulated /reload) with the player already `UnitAffectingCombat`: first
    counted hit starts a fight, no errors.
  - **Review Focus 5:** 50,000 `SPELL_DAMAGE` hits from 40 raid members (reused argument values) through
    `HandleCombatLog`: `collectgarbage("count")` grows < 256 KB (after a `collectgarbage()` before and after)
    and `os.clock()` delta < 0.5.
- [ ] **Step 2: Run** — FAIL.
- [ ] **Step 3: Implement** `Fight.lua` per Interfaces.
- [ ] **Step 4: Run** — all pass.
- [ ] **Step 5: Commit** `git commit -m "Fight: Details' start/end rules, too-short discard, combat-log handler"`

---

### Task 5: Threat

**Files:** Create `Threat.lua`, `tests/test_threat.lua`

**Interfaces:**
- Consumes: `ns.Roster:ThreatUnits()`, `:Info`.
- Produces `ns.Threat` with:
  - `:PickMob() -> "target"|"targettarget"` (spec "Mob" rule, ThreatClassic2 `UpdatePlayerTarget`).
  - `:MarkDirty()`; `:OnUpdate(now) -> changed:boolean` — recompute at most every 0.2 s when dirty, or every
    0.2 s while the mob is `"targettarget"` and you are in combat.
  - `:Display() -> list, mobName, dimmed:boolean` — list entries `{guid, name, class, pct, value, isPlayer}`
    sorted by pct desc then value desc; units without a threat value omitted; tanking = 100.
    Rules: live list if the current mob is alive and hostile; if it is dead/gone, the last non-empty list with
    `mobName .. " (dead)"` and `dimmed = true`; a new alive hostile mob with a different GUID shows its own
    (possibly empty) live list.
  - `:OnFightStart()` (clear frozen + last copy), `:Freeze()` (frozen view = last non-empty list + mob name,
    not dimmed by Threat; the window dims as a whole), `:IsFrozen()`, `:SaveFrozen() -> t`, `:RestoreFrozen(t)`.
- [ ] **Step 1: Write failing tests** `tests/test_threat.lua` (reuse the Threat Rank aura's cases): tank 100
  (tanking) / you 91 / rogue 84 → order tank, you, rogue; tie on pct broken by value; unit with nil value
  omitted; friendly target with hostile targettarget → mob `"targettarget"`; neither hostile → `"target"`;
  `OnUpdate` twice within 0.2 s recomputes once; targettarget mode in combat recomputes without `MarkDirty`;
  mob dies → `Display()` returns last list, `"Ragnaros (dead)"`, dimmed; new hostile mob → its list;
  `Freeze()` after the list emptied → frozen list = last non-empty, mob name without "(dead)";
  `OnFightStart()` clears it.
- [ ] **Step 2: Run** — FAIL.
- [ ] **Step 3: Implement** `Threat.lua` (reuse entry tables; sort with ThreatClassic2's `Compare`).
- [ ] **Step 4: Run** — all pass.
- [ ] **Step 5: Commit** `git commit -m "Threat: ThreatClassic2 ranking, last list kept for dead mobs and after fights"`

---

### Task 6: Table rows

**Files:** Create `Rows.lua`, `tests/test_rows.lua`

**Interfaces:**
- Consumes: `ns.Damage:Totals()`, `ns.Roster:Info`, `ns.Fight:Duration()`, `ns.Threat:Display()`, `ns.Format*`.
- Produces:
  - `ns.DamageRows(totals, duration, playerGUID, maxRows) -> rows` — sorted by total desc; each row
    `{name, class, isPlayer, rank, fraction, left = FormatAmount(total), right = tostring(floor(total/duration))}`.
  - `ns.ThreatRows(list, playerGUID, maxRows) -> rows` — `{name, class, isPlayer, rank, fraction, right = FormatPercent(pct)}`.
  - Both: `fraction` = value ÷ top value; at most `maxRows` (10); if you rank below `maxRows`, your row replaces
    the last one with your real `rank`. Reused row tables.
- [ ] **Step 1: Write failing tests**: 12 players, you 12th → 10 rows, row 10 is you with `rank == 12`; you 3rd →
  normal order; fractions (top 1.0, 33.6k vs 38.2k → 0.879…); damage `left == "33.6k"`, `right == "800"` for
  33,600 over 42 s; threat `right == "91%"`; empty input → 0 rows.
- [ ] **Step 2: Run** — FAIL. **Step 3: Implement.** **Step 4: Run** — pass.
- [ ] **Step 5: Commit** `git commit -m "Rows: top 10 with your row pinned, bar fractions, text"`

---

### Task 7: Windows, tables and layouts

**Files:** Create `UI/Table.lua`, `UI/Window.lua`, `UI/Layout.lua`, `tests/test_ui.lua`

**Interfaces:**
- Consumes: rows from Task 6, `RAID_CLASS_COLORS`.
- Produces:
  - `ns.CreateTableView(parent) -> view` with `:SetRows(rows)`, `:SetHeader(leftText, rightText)`,
    `:GetHeight()`. Rows ~20 px, gradient bar in class color (`RAID_CLASS_COLORS[class]`), **red bar
    (`1, 0.25, 0.25` → `0.7, 0.16, 0.16`) when `row.isPlayer`**, name left, `left` (grey) and `right` (white)
    numbers right, width = `fraction`. Threat view has no `left` column.
  - `ns.CreateWindow(id) -> window` (`id` = `"main"`, `"damage"`, `"threat"`): dark panel (backdrop
    `0.07, 0.08, 0.10, 0.92`), 1 px border `1,1,1,0.08`, header strip with title, right text, the three-icon
    layout switch, drag by header (`RegisterForDrag("LeftButton")`, ignored when locked), right-click on the
    header calls `ns.ShowMenu(window)` (defined in Task 8; guard with `if ns.ShowMenu`); `:SetDimmed(bool)` → alpha 0.8 / 1.0.
  - `ns.Layout:Apply(mode)` with `mode` ∈ `"side"`, `"stacked"`, `"split"`: side = main window, damage view left
    (width ratio 1.2) and threat right; stacked = main window, threat on top then damage; split = window `damage`
    and window `threat`, each with its own header and switch. Hides unused windows. Saves `CombatPulseDB.layout`.
  - `ns.Layout:SavePosition(window)` / `:RestorePositions()` per window id in `CombatPulseDB.positions[id]`
    (`point, x, y` relative to `UIParent`); `:ResetPositions()` (main/threat/damage default spots near screen
    center-right).
  - `ns.Layout:Refresh(part)` (`part` = `"damage"`, `"threat"` or nil for both) — reads Fight/Threat/Rows and
    fills views: damage header right = `FormatDuration`
    while running, `"Last fight · " .. FormatDuration` when frozen, `"No fight yet"` when empty; threat header
    right = mob name (or `"(dead)"` variant); window dimmed when frozen.
- [ ] **Step 1: Write failing tests** `tests/test_ui.lua` with fake frames: `Apply("side")` shows only `main`
  with both views; `Apply("stacked")` stacks threat above damage in `main`; `Apply("split")` shows `damage` and
  `threat`, hides `main`; switching back and forth leaves no extra frames created (count `CreateFrame` calls);
  your row's bar color is red, others use class colors; frozen fight → header `"Last fight · 1:23"` and alpha
  0.8; empty → `"No fight yet"`; `SavePosition` then `RestorePositions` round-trips.
- [ ] **Step 2: Run** — FAIL. **Step 3: Implement.** **Step 4: Run** — pass.
- [ ] **Step 5: Commit** `git commit -m "UI: modern table views, windows, three layouts with header switch"`

---

### Task 8: Menu, wiring, in-game check, publish

**Files:** Create `UI/Menu.lua`, `Core.lua`, `tests/test_core.lua`; update `README.md`

**Interfaces:**
- Produces `ns.ShowMenu(owner)` — `MenuUtil.CreateContextMenu(owner, generator)` with: checkbox "Lock
  position"; radios Scale 80 / 90 / 100 / 110 / 125 % (`CombatPulseDB.scale`, applied with `SetScale`); radios
  Layout "Side by side" / "Stacked" / "Two windows"; button "Reset position".
- `Core.lua`: `ADDON_LOADED` → defaults `CombatPulseDB = {layout="side", positions={}, locked=false, scale=1}`
  (merge, never overwrite), build windows, `Layout:Apply(db.layout)`; events `PLAYER_ENTERING_WORLD`,
  `GROUP_ROSTER_UPDATE`, `UNIT_PET` → `Roster:Rebuild()` (+ `Threat:MarkDirty()`);
  `COMBAT_LOG_EVENT_UNFILTERED` → `Fight:HandleCombatLog(CombatLogGetCurrentEventInfo())`;
  `PLAYER_REGEN_ENABLED` → `Fight:OnRegenEnabled()`; `ENCOUNTER_END` → `Fight:OnEncounterEnd()`;
  `PLAYER_TARGET_CHANGED`, `UNIT_TARGET` (unit `target`), `UNIT_THREAT_LIST_UPDATE`, `PLAYER_REGEN_DISABLED` →
  `Threat:MarkDirty()`; one driver `OnUpdate`: `Fight:Tick()` every 1 s, `Threat:OnUpdate(now)`, `Layout:Refresh("damage")`
  at most every 0.3 s while running, `Layout:Refresh("threat")` when `OnUpdate` reports a change, and
  `Layout:Refresh()` from `Fight.onChange`; nothing else while frozen.
  Slash `/cp` and `/combatpulse`: no argument → toggle window visibility; `menu` → `ShowMenu`; `reset` → reset
  positions.
- [ ] **Step 1: Write failing tests** `tests/test_core.lua`: loading all files then firing `ADDON_LOADED`
  creates defaults without wiping an existing `CombatPulseDB.positions`; a fake CLEU event reaches
  `Fight:HandleCombatLog` (use a fake `CombatLogGetCurrentEventInfo`); `/cp` toggles visibility; the driver
  calls `Fight:Tick` once per second of fake time.
- [ ] **Step 2: Run** — FAIL. **Step 3: Implement.** **Step 4: Run** `lua tests/run.lua` — all pass.
- [ ] **Step 5: In-game check** (user runs it; quit WoW first if the addon folder is new this session, else
  `/reload`): enable CombatPulse on Fakecrits; fight a target dummy or mob → damage and DPS rise, threat shows you
  at 100 %, your rows red; walk out of combat → "Last fight · m:ss", window dimmed, numbers kept; switch all three
  layouts from the header; drag, lock, scale, reset from the right-click menu; `/reload` keeps layout and
  positions. Record what the user reports; fix any Lua error found in `Logs/General.log` or BugSack with a test
  first.
- [ ] **Step 6: Commit and push**

```bash
git add -A && git commit -m "Menu, event wiring, slash command; README"
git push
```
