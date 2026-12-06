![Sideline – grind step? Quest instead.](https://raw.githubusercontent.com/Drakner-chio/Sideline/main/docs/images/sideline-1.jpg)

## Fills the gaps in your RestedXP guide

**Sideline** works alongside your **RestedXP** guide and takes care of everything the guide doesn't: the **grind steps**, the quests that are **still too high**, the **quest chains you skipped** – and the **quest items** you're afraid to delete. Alone or, with **Syncline**, for the whole group.

### Grind step? Quest instead

- **Finds the gap:** a grind step in your guide (*"grind to level 38"*) or a quest in the next steps that is orange or red for you – Sideline works out how much XP you're missing
- **Side quests nearby:** quests you can take right now, that aren't in your guide, sorted by **XP per minute** (the quest's XP against the walk to the quest giver) – just enough of them to close the gap
- **One click, one mini guide:** Sideline builds a small RestedXP guide from them – arrow, auto accept and turn in come from RestedXP – and afterwards you're **back in your guide** where you left it

![Skipped a zone? Catch it up.](https://raw.githubusercontent.com/Drakner-chio/Sideline/main/docs/images/sideline-2.jpg)

### Guide check and catch-up guides

- **When a guide loads**, Sideline checks it: which of its quests you **can't pick up yet** because an earlier quest of the chain is missing – a zone you skipped, a dungeon instead of a route – and which quests you **walked past without accepting** although the guide still needs them
- **Catch-up guide:** one click builds a RestedXP guide that does the missing earlier quests **in the right order**, quest by quest – then sends you back to your guide
- **Travel included:** far away or on the other continent? The guide adds the trip as its own steps – to the flight master and fly (only flight paths you know, only when it's faster), or take the zeppelin or boat
- **Worth the detour?** Levels and the XP the catch-up brings you, right next to the button. Quests not for your race or class are listed apart

![See the chain. Not one quest.](https://raw.githubusercontent.com/Drakner-chio/Sideline/main/docs/images/sideline-3.jpg)

### Quest chains and quest search

- **Every chain of your zone** as a diagram: done, in your log, can be taken, locked – long chains wrap into rows
- **Click a quest** to pin its quest giver on the map – and get an arrow if you use **TomTom**
- **Quest search:** part of a name or a quest ID – done? in your log? where in its chain?
- Same-named parts of a chain are told apart: *Mok'thardin's Enchantment (part 1)*, *(part 2)* …

![Delete it? Ask first.](https://raw.githubusercontent.com/Drakner-chio/Sideline/main/docs/images/sideline-4.jpg)

### Bag check

- For **every quest item** in your bags: **keep** – with the quest in your log, the **coming RestedXP guide** or the **group member** that still needs it – **starts a quest**, **optional** (its quest is open but not in your coming guides) or **can go** (every quest done)
- It **reads ahead** through the next three guides, so it also works when you skipped whole zones

![One group. One plan.](https://raw.githubusercontent.com/Drakner-chio/Sideline/main/docs/images/sideline-5.jpg)

### With Syncline: the whole group

- Sideline shows up as a **card in Syncline's group window** and as a **line under your RestedXP guide**: who has a gap, who has quests to catch up
- **The leader plans for everyone:** *Fill the gap for everyone* – only quests every member with Sideline has nearby, enough for the largest gap in the group – or *Catch up for everyone* – one guide with everyone's missing quests (RestedXP skips what someone has already done)
- **Nobody has to click:** whatever mini guide the leader starts – for the group or just for himself – everyone gets the same guide, and **Syncline loads it** like any guide of the leader (with each player's own Syncline setting: switch right away or ask first). Everyone can still plan just for themselves
- The bag check knows when **someone in the group still needs an item** – trade it instead of deleting it

![Your skin. Your colours.](https://raw.githubusercontent.com/Drakner-chio/Sideline/main/docs/images/sideline-6.jpg)

### In your look

- Takes the look of **EllesmereUI** (with EUI-RestedXP), **ElvUI** or your **RestedXP theme** – like Syncline – or its own
- Minimap button, an entry in the minimap's addon menu and a settings page (*Options → AddOns → Sideline*)
- Nothing happens in combat – it waits
- English and German

## Requirements

- **RestedXP Guides** and **QuestieDB** (required) – Sideline reads its quest data through QuestieDB's public API. Questie itself is not needed.
- **Syncline** (optional) for the group features – everyone in the group needs Sideline and Syncline 0.22 or newer.
- **TomTom** (optional) for arrows to quest givers.

Made for **World of Warcraft: Forever**.

## Commands

| Command | |
|---|---|
| `/sdl` or `/sideline` | open or close the window |
| `/sdl check` | guide check |
| `/sdl bags` | bag check |
| `/sdl chains` | quest chains in your zone |
| `/sdl <text>` | quest search (`/sdl search <text>`) |
| `/sdl auto` | open on a new gap (on/off) |
| `/sdl minimap` | show or hide the minimap button |
| `/sdl look` | own look or your skin's |
| `/sdl options` | settings |
| `/sdl turnin` | turn-in run: every finished quest in one route with travel, the bank first if needed |
| `/sdl version` | versions of Sideline, QuestieDB, RestedXP, Syncline, TomTom (handy for bug reports) |

German clients can use the German words too (`/sdl prüfen`, `/sdl taschen`, `/sdl ketten`, `/sdl suche`, `/sdl optionen`).

Minimap button: left click opens the window, right click the guide check, shift + left click the bag check, drag to move it.

## Source

[github.com/Drakner-chio/Sideline](https://github.com/Drakner-chio/Sideline) – MIT licence. Bugs and ideas welcome as issues.
