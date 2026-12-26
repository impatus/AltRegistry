# Alt Registry

Alt Registry is a World of Warcraft: Forever addon that tracks your own characters in one place. It records each alt's inventory, bank, professions, gear, talents, and activity as you play. All records are stored locally in WoW's SavedVariables.

## Features

- **Roster** shows your alts, gold, free bag slots, rested XP, and profession skills.
- **Character** shows notes, inventory and bank slots, recipes, gear, and talents. Search items and recipes across recorded alts.
- **Activity** shows mail in transit, letters expiring soon, instance lockouts, and crafting cooldowns.
- **Notes** gives all your characters one shared writing space with automatic saving, item links, and adjustable text.
- **Tooltips** can show which alts hold an item or still need to learn a recipe.

## Screenshots

![Alt Registry Roster with character levels, profession skills, gold, and free bag slots](docs/screenshots/roster.png)

<details>
<summary>Gear and Talents</summary>

![Alt Registry Gear with the current character's 3D model, equipment slots, and stats](docs/screenshots/gear.png)

![Alt Registry Talents showing the Arcane, Fire, and Frost trees and invested points](docs/screenshots/talents.png)

</details>

## Install

1. Download [AltRegistry.zip](https://github.com/impatus/AltRegistry/releases/latest/download/AltRegistry.zip) and extract it.
2. Copy the extracted `AltRegistry` folder into `World of Warcraft/_forever_/Interface/AddOns`. The addon's `.toc` file should be at `Interface/AddOns/AltRegistry/AltRegistry.toc`.
3. Start WoW Forever, enable **Alt Registry** in the addon list, and enter `/altregistry`. You can also click the red wax seal on the minimap. Right-drag the button to move it.

Log in on each alt to build the roster. Open each alt's bank, mailbox, and profession windows to record those snapshots.

Built for **WoW Forever 1.60.1, build 71309** and addon interface **16001**. Run `/altregistry status` to check the current build and supported addon APIs.

### Upgrading from Alt Ledger

These steps apply to Alt Ledger v1.2.4 and earlier from this repository.

1. Exit WoW completely to save your latest data.
2. In `_forever_/WTF/Account/<account>/SavedVariables`, copy `AltLedger.lua` to `AltRegistry.lua`. Keep the original as a backup. If `AltRegistry.lua` already exists, keep both files until you decide which records to use.
3. In the new `AltRegistry.lua` file, change the first assignment from `AltLedgerDB = {` to `AltRegistryDB = {`.
4. Move this project's old `AltLedger` folder out of `Interface/AddOns`. Install `AltRegistry`, start WoW, and enter `/altregistry` to check your records.

## Data

The account-wide **AltRegistryDB** SavedVariables file stores each character's record under the realm when the client provides it. On Forever, a hidden realm is stored as unknown. The addon uses the player's character ID when available and the full character name otherwise. WoW writes those records on **/reload**, logout and clean exit. Character notes are saved as you type.

Inventory and character-bank snapshots preserve the container layout and empty slots. Bank tabs are recorded while the character bank is accessible. Account-bank items are shared by the game and sit outside the per-character ledger. Recipe tooltips use each character's recorded profession book and ignore skill requirements. A profession book that has never been scanned cannot confirm whether its owner has learned a recipe.

Gear uses the current character's live player model. For an offline character it shows a client race-and-sex portrait and the last recorded gear and stats. Talents use client node positions, class-tree metadata and prerequisites, with a spec chooser when there are several readable configs.

## Notes

Type in **Notes** to update the same text for every character on your account, across realms. Deleting text removes it for everyone. The personal note under **Character → Overview** stays separate.

- Right-click a recipe in **Character → Professions** or its search results and choose **Add to Notes**. The crafted item goes on a new line. If the output is unavailable, the recipe spell is linked instead. Open the crafter's profession window once to update older recipe records.
- Shift-click an item in **Character → Items** to append it. To insert a link at the cursor, click inside **Notes** and Shift-click an item in your WoW bags.
- Hover over a link for its tooltip. Use **Font** and **Size** to adjust the editor for all your characters.

## Activity

Select a character's row to see their activity details. Activity uses local snapshots of the inbox, saved instances and learned crafting cooldowns. WoW's new-mail indicator can appear before the first mailbox check.

- **Mail** highlights letters expiring within 48 hours and summarizes the last recorded inbox. Open each character's mailbox for a current reading. For a partially loaded inbox, the totals cover the recorded letters.
- **In transit** shows unconfirmed alt deliveries and auction sale alerts for up to 24 hours. A recipient's mailbox check can confirm that a letter arrived. Auction alerts show **Awaiting auction mail**. The mailbox invoice adds the expected payout and arrival when available. Collectable gold and returned attachments are shown as inbox totals.
- **Lockouts** update from the game's saved-instance response. Active dungeon and raid saves appear in reset order. The first reset also determines the order of the character rows.
- **Crafting Cooldowns** update when you open a learned profession or the game reports a craft in the profession window. The recipe and profession names come from the client. Timers use the last readable client result and become **Ready** when their stored expiry passes.

## Verification

Run the local regression check from the project root using Lua 5.1. It uses simulated WoW APIs and tests SavedVariables across a reload and a realm and character switch.

```sh
lua tests/smoke.lua
```

To verify in the game, open **/altregistry** on two characters and save a different note on each. On one character, record a bank and a profession before using **/reload**. Check the notes, search results, bank timestamps and the other character's **Not scanned yet** state. While hovering an item shared by both characters, press and release each configured modifier. Check **Include Bank**, the independent recipe tooltip switch, both Gear portraits, and talent ranks and prerequisites against the game's talent window.

To verify Activity, send an item between two registered alts and check **In transit** before and after opening the recipient's mailbox. When you see a sale notification, check **Awaiting auction mail** and compare its payout with the sale letter when it arrives. Compare **Expiring soon** with the mailbox. On a character with a saved instance or a learned transmute or Mooncloth recipe, compare the timer with the game's instance or profession window. Use **/reload** and switch characters to check that the timers still count from the original expiry. On a long recipe list, drag the scrollbar in both directions and check that the wheel still works.
