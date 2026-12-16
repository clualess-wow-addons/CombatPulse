# Clualess Combat Pulse

Damage, DPS and threat for the current fight in one sleek, movable window, for WoW Classic Era.

- **Damage table**: every group member's total damage and DPS this fight. Pets, guardians and totems count for
  their owner. Counted the way Details does it (absorbed hits count, overkill on the killing blow doesn't count in
  dungeons and raids, friendly fire doesn't count), with DPS over the whole fight's length.
- **Threat table**: everyone's threat % on your target (or your target's target when you target a friendly
  player), ranked the way ThreatClassic2 does it.
- **Your row** is a red bar in both tables; everyone else has their class color.
- **Up to 10 rows**: each table grows to 10 rows, then scrolls with the **mouse wheel** (a thin marker on the
  right shows where you are). Your own row always stays on screen, and a new fight starts at the top.
- **Keeps the last fight**: when combat ends, both tables freeze until the next fight starts
  ("Last fight · 1:23", slightly dimmed).

## Reporting

The chat-bubble button in the Damage header sends the whole damage table (every player, ranked, with total and
DPS) to **your own chat window**, **Say**, **Party**, **Raid** or **Guild**. Several players share each chat
line, so a full raid takes about five messages.

## Layouts

Switch from the three icons in the window header:

- **Side by side**: one wide window, threat left, damage right.
- **Stacked**: one narrow window, threat on top, damage below.
- **Two windows**: damage and threat in separate windows you place independently.

Threat is the main table. The **DMG** button in its header hides or shows the damage table (in every
layout); the window shrinks to the threat table alone.

Drag a window by its header. Right-click a header for Lock position, Damage table, Scale, Layout and Reset position.
Settings are saved per character.

## Commands

- `/cp` (or `/combatpulse`): show or hide the window
- `/cp menu`: open the settings menu
- `/cp reset`: put the windows back in their default spots
- `/cp report`: print the damage table in your chat window; `/cp report say|party|raid|guild` sends it there

## Limits (same as Details and ThreatClassic2)

- The combat log only reports what happens near you, so damage by far-away players is missed.
- The game only reports threat on one mob at a time: the one you're looking at.

## Development

`lua tests/run.lua` runs the offline tests against a fake client (`tests/fake.lua`).
