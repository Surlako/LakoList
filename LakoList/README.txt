LakoList 0.8.1  |  WoW Forever 1.60.1

Install or update
Extract the LakoList folder into Interface/AddOns, replacing the older
LakoList folder if installed. Check for Interface/AddOns/LakoList/LakoList.toc.
Enable Syndicator and LakoList. Restart the game after installing the new
fonts and icons. Baganator and EllesmereUI are optional.

What changed in 0.8.1
The list redraws section titles alongside their counts. Open Reagents,
directly below All, to find your reagents and see free reagent bag slots.
Reagents stay out of All, including searches, New and Restock.

Manual categories
Click the arrow on the right of an item to choose its category. A mint
arrow marks a manual choice. Select Automatic to restore the category
shown next to it. Click the quantity to expand stacks as usual.

Opening your bags
Press B out of combat to open the compact LakoList backpack. Press B again
to close it. The default shortcut works with or without Baganator. It leaves
Shift+B and custom actions on B alone. See Commands for other settings.

Select Keys to see keys. They stay hidden everywhere else in LakoList,
including All, Junk, search results and Restock. In Keys, you can search
for a key, check shortages or view the keyring in the bag slots menu.

List features
LakoList uses its own font and accent to keep the standalone design
consistent across profiles. The optional Baganator view uses the same
list inside Baganator's window and adapts to the available space.

A yellow shield marks items in a saved LakoBagRestore layout. LakoList
blocks merchant clicks and drags on these rows. Membership in an equipment
set alone does not grant protection. Protection applies only to LakoList
rows. Switching to Grid, using other windows, macros or automatic sale
tools can still sell items. This feature never changes another add-on.

The selected layout supplies restock targets. A value of 8/15 means you
have eight of the fifteen saved. Orange indicates a shortage. Click Restock
to list only shortages, including items at zero. Click Restock again to
return. A dash means you need a saved layout in LakoBagRestore.
Missing rows with no stack are read-only. This only tracks supplies.
To transfer items, use your normal bank or LakoBagRestore at a banker.
Targets use the backpack and four regular bags and exclude the reagent bag.
Quantities from bound and unbound copies of the same saved variant count
toward one target. The combined target appears on the first matching row.

Equipment shows its item level. A countdown appears on items with a
cooldown above 1.5 seconds where space allows. Hover the gold amount to
see the total across characters with visible gold records in Syndicator.
Click the amount to keep the list open. Click again to close it.

Smart search
Use a space to combine filters. For example, rare boe ilvl>=50 finds
unbound blue bind-on-equip gear of item level 50 or higher.
  missing potion    Potions below the selected layout's target
  protected         Items protected by LakoBagRestore layout membership
  set               Gear linked to a saved set, for browsing only
  new               Recently looted items
  food              Food and drinks
  layout            Saved layout items
  gear ilvl<60      Gear below item level 60
You can also use item names, category names, quality words, boe and potion.
Advanced Baganator and Syndicator expressions remain available.

Backpack sections
The live backpack keeps Empty pinned at the top. In the list, each item
appears once, in the first applicable section below.

  New               Fresh loot, most recent first, with a small New label
  Not in a layout   Other regular items, A-Z
  In a layout       Items from any of your saved layouts, A-Z
  Junk              Items in the Junk category, A-Z

New takes precedence even for grey items and saved gear. A newly looted
stack updates the existing total. Hovering leaves the row in place.
Close the backpack to clear labels on rows you have seen. Unseen rows
stay marked until viewed or until the session ends. /lakolist seen clears
all New labels at once. New loot respects your current category and search.

Saving, overwriting, deleting or undoing a LakoBagRestore layout updates
the list automatically. The layout section combines this character's saved
layouts, including items marked Keep. A shared item appears only once.
Gear is matched by variant and individual item identity when available.
The total for matching stacks stays on the main row when expanded.
Empty sections are hidden. Without saved layouts, the normal items stay
together between New and Junk.

Only the live backpack uses these sections. The bank and cached characters
retain their A-Z order with the Junk category last.
Click any section heading to fold or expand it. Search temporarily reveals
matches and preserves the sections you folded.

Backpack and bank shortcuts
In /lakolist window the four buttons at the top left are, in order,

  Bank             Open or close the displayed character's personal bank.
  Characters       Choose whose bags to browse from Syndicator.
  Bag slots        Show or hide the equipped bags with used / total slots.
  LakoBagRestore   Open or close your saved layout panel.

The bank window has the last three buttons. Its character picker switches
banks independently. Drag either window to move it. Each remembers its own
position. Hover any icon for a description. Hover a bag for free space.

Syndicator supplies the bank and other characters' inventories. These
separate views are read-only and show the last recorded contents. Log in
on the character and visit the bank to refresh it. A question mark for
Empty means the contents are unknown. Use your normal bank at a banker
to move items. Selecting your active character's bags restores live clicks.

Enable LakoBagRestore separately to use the layout shortcut. The shortcut
opens the panel without starting a transfer. In the separate window, select
the logged-in character to manage layouts.

In Baganator, LakoList reuses visible buttons and supplies missing shortcuts
on the backpack and personal bank. It leaves the original settings intact.
If the title bar is crowded, extra buttons appear beside the window.

Compact view
Press B or type /lakolist window for the complete standalone layout.
Choose List to use the integrated version within Baganator. Sorting only
changes the display. Your actual bag and bank slots stay in place.

Category sidebar
Choose a category on the left. Assignments are automatic by default.
Your choices are saved per logged-in character and item ID. They apply to
all copies, including future loot, bank and alt previews and restock rows.
You can change a category in any of these views. The item stays in its
original slot. Your choice updates the counts and category search filters.
If you change an item while filtering by its old category, look for it in
the new tab. All is a combined view and cannot be assigned.

You can put an item into Keys. Open Keys to find it and change it back.
Detected keys and keyring items always stay in Keys and have no arrow.

Default categories

All           Matching items except reagents and keys, in section order
Reagents      Crafting materials, reagents and remaining trade goods
Gear          Weapons, armor, jewelry, trinkets and equippable profession gear
Consumables   Food, drinks, potions, explosives, enhancements, ammo and glyphs
Keys          Keyring contents and key-class items carried in other bags
Misc          Other regular items, including recipes and most quest items
Junk          Grey (poor-quality) items except keys

Junk includes assigned items even while they have a New label. Choosing
Junk never sells an item, changes vendor flags or removes its protection.
Search for poor to find grey items regardless of your category choices
within the current tab.

The numbers beside the categories count matching rows after merging stacks.
Switching categories keeps your search. Clear it to see the full category.
Newly acquired items appear as the bag data updates.
If some item data is still loading, its category can change once available.
On narrow backpacks the sidebar hides counts first, then switches to
initials. Hover an initial to see the full category name and row count.

The Empty row stays pinned. In Reagents, Empty and the used/total counter
refer to the equipped reagent bag, even if a reagent is in a regular bag.
With no reagent bag equipped, both counts are zero. Other bag categories
count the backpack and four regular bags. The bank always counts its own
slots. Alt views use the selected character's last Syndicator scan.
Searching or assigning a category does not change the free slot count.

Matching stacks share one total on the right. Single items have no number.
Bound and unbound items stay separate, as do individual pieces of gear.
Click the quantity to expand a group or collapse it. Indented stack rows
show their own quantities. No bag addresses appear in the list.

Use, move or split items as usual. The main item name acts on the first
physical stack in bag order. For example, click 15 beside a potion to
reveal three stacks of 5. Click Stack 2 to pick up the second stack.
At a vendor a right-click can sell that stack when it is unprotected.
Try the controls away from a merchant before selling any gear.

With Baganator
The List / Grid switch is in Baganator's bottom-left area. The choice is
saved per character. Search, bank, sort and layout controls stay in
Baganator. The grid's sort and transfer buttons still move items.
Baganator keeps its bank and alt views. Use /lakolist window or
/lakolist bank for the separate lists.
The list switches back to the grid during combat and item locking.

Use your mouse wheel to scroll, hold Shift to scroll by a page or drag
the scroll indicator. Hover an item for its normal tooltip. The footer
also shows up to two alts with the most of that item and the number of
other holders. Counts use Syndicator's last available records for bags,
banks, mail, equipment, auctions and void storage. Your current character,
guild banks and shared storage are excluded from the alt summary.
The normal tooltip follows your Syndicator display settings.

Commands
/lakolist           Open the inventory or switch view in an open backpack
/lakolist grid      Restore Baganator's usual grid
/lakolist list      Use the integrated list
/lakolist window    Toggle a separate compact backpack with search
/lakolist bank      Toggle the separate personal bank list
/lakolist seen      Clear all New labels in your backpack
/lakolist reset     Reset both window positions
/lakolist status    Show version, mode and Syndicator readiness
/lakolist keys b    Route just B to LakoList (default)
/lakolist keys on   Also route backpack and open-all-bags bindings
/lakolist keys off  Restore normal shortcuts for this character

Keyboard shortcuts
LakoList uses temporary shortcuts and never changes saved WoW bindings.
If B is assigned to an unrelated action, keep using /lakolist window or
bind B to Toggle Backpack. An explicit keys on or keys off setting from
0.6.0 is preserved. Use /lakolist keys b to return to the new default.
Both separate windows close during combat and cannot be opened until it ends.

Compatibility
Targets Baganator 878, Syndicator 296 and optional LakoBagRestore 1.1.6.
Tested in a Lua 5.1 simulation. Live WoW behavior still needs verification.
To remove, disable LakoList and reload the UI.

Included assets
Liberation Sans regular and bold are distributed under the SIL Open Font
License in Fonts-LICENSE.txt. The Lucide and Feather icon license notices
are in Icons-LICENSE.txt. Keep these files together with the add-on.
