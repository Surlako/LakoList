# LakoList

A compact bag and personal bank list for **World of Warcraft Forever**. Find an item by name, see what you need for a raid, and check which character has it without rearranging your bags.

[Download the latest release](https://github.com/Surlako/LakoList/releases/latest) · [Report an issue](https://github.com/Surlako/LakoList/issues) · [Full guide](LakoList/README.txt)

## Install

1. Install and enable **Syndicator** for WoW Forever.
2. In [Releases](https://github.com/Surlako/LakoList/releases), download the attached archive ending in `-forever.zip`.
3. Extract the `LakoList` folder into `Interface/AddOns`. Check that `Interface/AddOns/LakoList/LakoList.toc` exists and restart the game.
4. Press **B** out of combat or type `/lakolist window` to see the standalone design. The **List** button inside Baganator uses its existing window and size.

For WowUp, select the Forever client and use **Get Addons → Install from URL** with `https://github.com/Surlako/LakoList`.

## Window style

With third-party skinning enabled for LakoList, **EllesmereUI** styles the standalone backpack and bank frames, search fields, close buttons and panels. Fonts and accent colors follow your EllesmereUI settings. If skinning is unavailable or disabled, LakoList uses a dark, neutral theme and bundled fonts. The docked list keeps Baganator's window.

## Using the list

- **B** works with or without Baganator. LakoList leaves other actions assigned to B alone and never changes your saved WoW bindings. If you previously opted out of bag shortcuts, use `/lakolist keys b` to enable the new default.
- **All**, **Reagents**, **Keys** and **Junk** are the four tabs. Each shows one continuous list with no section headings or separators. **All** includes junk and excludes reagents and keys.
- **Change category** with the arrow at the right of an item. A highlighted arrow marks a manual choice. Choose a tab or select **Automatic** to restore the detected category. Each choice is saved for the logged-in character and applies to all copies of that item in bags, bank, alt previews and Restock. Previous assignments to Gear, Consumables or Misc now appear in **All**.
- **Reagents** sits directly under **All**. Items assigned to Reagents appear only there, including searches, fresh loot and Restock. In that tab, **Empty** and the used/total counter refer to the equipped reagent bag. The bank keeps its own slot count.
- **Keys** is the only category that shows keys, including newly looted and grey keys. Select it before searching for keys in bags, banks or other characters' inventories. A key carried in a regular bag still uses its physical slot.
- Fresh loot appears first with a **New** label. The backpack then lists regular items, saved layout items and junk, each in alphabetical order. Closing the bag clears New labels you saw.
- **Empty** stays pinned. Matching stacks share a total. Click the **quantity** to show or hide individual stacks, then use an indented row to act on that stack. The main row still acts on the first stack. The list never sorts physical bag slots.
- **Restock** shows shortages against the active [LakoBagRestore](https://github.com/Surlako/LakoBagRestore) layout, including zero-stock items. An orange `8/15` means seven more are needed. Restock is a filter and never transfers items.
- **Yellow shields** identify items from any saved LakoBagRestore layout. LakoList blocks merchant sales through these rows. Gear-set membership alone leaves an item sellable. The shield does not control Baganator's grid, other windows, macros or automated selling.
- **Item levels and cooldowns** appear beside the relevant items. Hover the gold amount to see a total across visible Syndicator character records. Click it to pin the breakdown.

You can move a regular item into **Keys** and change it back from that tab. Detected keys and keyring items stay in **Keys**. Assigning **Junk** changes the list only. It never sells the item, flags it for a vendor or changes layout protection.

### Search

| Query | Result |
| --- | --- |
| `missing potion` | Potions below the selected layout's target |
| `rare boe ilvl>=50` | Unbound rare bind-on-equip gear of item level 50 or higher |
| `food` | Food and drink |
| `set` | Saved gear-set matches for browsing |
| `protected` | Yellow-shield items in the live backpack |
| `new` | Newly looted items |
| `layout` | Saved layout items |
| `gear`, `consumables` or `misc` | Items of that type in the current tab, even after manual reassignment |

Category and quality words can be combined with names. The separate bank and alt views use Syndicator's last scan, remain read-only and keep their alphabetical order with Junk last. Visit a banker on each character to refresh its bank data.

### Commands

| Command | Action |
| --- | --- |
| `/lakolist` | Open the backpack or toggle the integrated list |
| `/lakolist window` | Toggle the separate backpack |
| `/lakolist bank` | Toggle the separate personal bank |
| `/lakolist grid` or `/lakolist list` | Choose a Baganator view |
| `/lakolist seen` | Clear all New labels |
| `/lakolist reset` | Reset both window positions |
| `/lakolist status` | Check add-on version and connection |
| `/lakolist keys b` | Route just B to LakoList (default) |
| `/lakolist keys on` | Also route the backpack and open-all-bags shortcuts |
| `/lakolist keys off` | Restore normal shortcuts |

## Development

The complete add-on is in `LakoList/`. Run `python -m pip install lupa==2.9`, then `python tests/run_tests.py` and `python scripts/package.py`. The Lua 5.1 tests simulate the client. Verify rendering, cooldowns, merchant interactions and combat behavior in WoW before relying on them.

The release workflow checks and packages the add-on when its source changes on main. Bump the TOC version to publish a new release. Existing releases stay intact.

The package includes [Liberation Sans](LakoList/Fonts-LICENSE.txt) and a [Lucide icon atlas](LakoList/Icons-LICENSE.txt). The optional [atlas builder](scripts/icons.cjs) documents the versions needed to regenerate it. No build tools are required to play.
