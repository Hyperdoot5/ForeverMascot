# Forever Mascot

A little mascot for your World of Warcraft: Forever screen that reacts to what you do. Pick from the built-in collections (plus personal Custom Mascots): Classic (Nib, Morel, Wick, Pebble and Coglet), Original creatures
(Cinderclaw, Ashfang, Scrapwing, Wisp and Bristle), or Azeroth companions (Azurky, Azure Whelpling,
Prairie Wolf Pup, Eagle Owl, Spectral Bear Cub, Baby Crocolisk and 43 additional verified Forever companions).
Original creatures use illustrated sprites with distinct movement. Azeroth companions use the native client model;
if unavailable, Nib appears instead, without changing your saved selection. Native companions keep their game appearance.
The seasonal hat is a floating badge on native models, not attached to an animated head bone; saved sprite hats/colors
return when switching back to an illustrated mascot.
Native emotes are used only when that model reports support; otherwise native idle and UI reaction effects are used.
Right-click Mascot for grouped collections; use Browse Azeroth companions or /mascot catalogue for searchable scrollable choices.
Older versions may ignore new skin keys in party visits; no new message types or private information are sent.

- **Reacts** to level-ups, good loot, quests, new places, achievements, bosses, dying and going AFK.
- **Answers** your emotes, like `/wave` and `/dance`, and likes being petted: click it.
- **Reminds** you of new mail, full bags and ready checks.
- **Lives** a little: dozes at inns, yawns at night, wears holiday hats, lights its miner's lamp in the dark, and strolls along the bottom of the screen.
- **Stays out of the way:** fades or hides in fights. There is a setting for less motion, too.
- **Levels** only unlock things to wear and colors: a quest marker, a fishing hat, an adventurer's backpack, a tattered hood... It never gets hungry, sick or sad, and nothing is ever lost.
- **Visits:** in a party, the mascots of others with this addon stand next to yours. For that it tells your party which
  mascot, color and hat you chose, plus a random session number. It can be turned off.
- **Walking & movement:** toggle automatic walking; select interval midpoint 30-900 seconds (randomized wait; default 180-360 seconds). Set stroll speed to 15-120 UI units per second (45 by default); travel timing changes without modifying character movement or rest pauses. Choose Bottom route, Around home (maximum horizontal and vertical distance from its home), Custom rectangle (screen percentages) or Custom route (ordered screen waypoints). Custom rectangle can start at a fixed/free home outside the region: the mascot walks to the nearest entry, explores inside, then returns through the entry to its home. It skips areas too small to contain the mascot. Custom route follows up to 24 waypoints and returns home; select Edit route and click the desired foot positions in order. Click an existing numbered point to highlight/select it, then Delete point removes that waypoint from the draft. Repeated clicks cycle overlapping points. Click empty space to add a new waypoint; Undo removes the last point, Clear clears the draft, Save commits it, and Cancel keeps the old route. Waypoints are saved relative to the screen and clamped so the entire mascot remains on-screen at the current size. Show current stroll zone previews the area or route and home marker without taking mouse input. The explicit editor alone takes clicks; combat, hiding, dragging, changing settings or leaving the page cancels the unsaved draft. Around-home walks can leave a live anchor only when enabled; other modes require a fixed/free home. No character movement, changes to other UI, or automatic overlap detection.
- **Personality:** each mascot has its own little movement or effect. Classic, Lively and Calm change only idle fidget
  frequency (30-70, 20-45 and 70-120 seconds respectively), not XP, reactions, unlocks, or stroll timing. Fidgets are
  suppressed by reduced motion, combat and active reactions. Choose a local nickname per mascot in main settings or by command; labels show Nickname (original name). Existing selected mascot names are preserved. The optional activity reactions include fishing catches, known crafting,
  mounting, explicit dungeon completion and recovery after dangerous low health, where the client exposes readable information.
- **Adventures:** an optional local journal keeps the last 100 dated moments, without player names, chat or item names.
  Permanent totals unlock two commemorative hats: Explorer's star (10 new places) and Champion's pin (5 boss victories or level 13).
- **Social (off by default):** enable party waves, dances and victory celebrations in the Mascot adventures settings.
  Sends only fixed action IDs to the current party, never custom names or journal contents; limits repeat messages and stays quiet during combat.

Drag to move it, or let it sit on the chat window, primary action bar, minimap or your portrait (including Ellesmere's visible player frame and primary action bar).
Right-click shows available choices; full settings explain locked requirements. The scrollable Mascot catalogue filters by name, collection, exact discovery zone/dungeon or Your location. Unavailable current location is shown honestly. The main size slider goes 60-360 UI units,
with larger 128/192/264 presets. Previous saved sizes stay intact. The separate Placement & display page can manage
up to 12 named saved screen-relative locations: drag to a spot, save it, select/go to, replace, rename or delete.
Placement & display also offers a mascot-only UI layer: Background, Low, Medium (default), and High. This changes only the mascot frame and its children, not other UI. Same-layer ordering varies among addons; dialogs and tooltips keep their own strata.
Built-ins can be replaced with the current fixed spot or hidden; restoring built-in defaults keeps separately named custom
spots. A fixed action-bar replacement won't move with later action bar changes. If an automatic anchor is unavailable,
the mascot temporarily uses free position and reconnects when it becomes visible.
`/mascot settings` opens the detailed mouse settings; the native AddOns page provides controller-friendly stock options; `/mascot show`, `hide`, `lock`, `unlock` and `reset` work too.

Use /mascot name Luma to set a nickname and /mascot name to reset it. /mascot journal shows the latest 10 moments.
Game menu > Options > AddOns > Forever Mascot provides stock controller-friendly settings. Use the detailed mouse window with /mascot settings or the short-menu Settings action for the full catalogue, wardrobe, adventures, sound and appearance configuration. In gamepad or unknown mode the popup menus are addon-owned, with no native menu focus or input manipulation. The short-menu title can be dragged and its position is remembered; all available main choices are visible together.
The main settings page has **Use a separate mascot for this character** (off by default).
First enable copies account skin, color, hat, name and personality; turning it off returns to the account look without
erasing the character's choices. Copy account appearance replaces only those five choices. XP, unlocks, adventure
journal, size, position and behavioral controls stay account-wide. If identity is unavailable the account look is used.
49 discovery choices are now tied to exploration, covering the expanded 49-entry Azeroth catalogue and three original creatures. Ten built-ins remain immediately available. Exact duplicate primary displays are hidden when the client can verify them. Locked choices show clues in the full settings Mascot selector, catalogue and wardrobe; the right-click menu shows available options; visiting the matching zone or entering the matching dungeon unlocks the mascot
account-wide once, with a local message and optional dated journal entry. Already selected account or saved character
looks from previous releases remain available, including inactive profiles. Discoveries never replace the current mascot,
require XP, or require chores. Azurky's coastal clue is thematic: entering Westfall is enough; the client check is zone-wide.
Historical discoveries now backfill only from positive evidence: previous addon real-zone names that uniquely match
the actual localized world-map tree, exact numeric visit records, full verified zone exploration achievements, or
confirmed Forever Spelunker completion for the matching dungeon (including its exact completed boss criterion).
Old dungeon names, ambiguous locations, partial exploration achievements, unexplored/static map art and unavailable
or secret data are not proof. The addon checks in deferred bounded login batches, retries once for readiness, and
can be rechecked with /mascot history. A confirmed previous discovery receives a local "Past discovery credited"
journal entry dated when credit was recorded, not a made-up visit date. Other characters can contribute on login.
Past credit never equips a mascot or erases any completed unlock. Party visits never unlock a local mascot.

**Custom Mascots:** use the separate Windows Forever Mascot Importer to convert a personal PNG into an independent
addon pack. Choose a short, safe pack ID and label; the importer preserves transparency and does not overwrite the base addon.
Restart WoW, enable the pack in AddOns, and choose it in Mascot > Custom Mascots. Reinstall the same pack ID to restore a
missing selection. No imported artwork is bundled with the base addon.
Select a readable non-player creature NPC and choose Mascot > Custom Mascots > Adopt Target in the right-click menu,
or use Custom Mascots settings. Keep the target selected during verification. The same commands are /mascot adopt,
/mascot creature <id>, and /mascot display <id>. A positive verified model display must load before being saved or equipped.
Known curated NPC/display IDs and readable variants are reserved. Because Forever's Pet Journal can omit unrelated
catalogue display rows, an actual readable selected NPC (or its verified pinned default display) can be saved as a provisional local-only custom creature if its
positive loaded display does not match any known curated entry. It never grants a curated discovery or XP. Later verified
matches block the custom look, preserve its record and require the actual catalogue discovery. Manual IDs remain blocked if
the full catalogue cannot be verified; unobservable aliases or visual similarities cannot be guaranteed. Actual target adoption
uses the client's SetUnit when permitted, and rejects target changes. If the exact target's display ID is unavailable, the addon can retry its verified default NPC appearance once, with a complete catalogue check. The default may look different from the exact target; the status reports this. An unreadable or restricted result leaves the current mascot unchanged.
This is purely a desktop-style UI figure, not a pet tame or ownership change.
Custom choices are local, can have a per-character nickname, and advertise only ordinary Nib to party members.
There are limits of 24 sprite packs and 24 saved model IDs. If a pack is missing, Nib appears without deleting its saved choice.

Public beta23 combines optional sounds, Free mode, catalogue and wardrobe previews, controller-safe owned popup menus and a compact single-page short menu. All 199 offline Lua 5.1 checks passed. The owner reported no errors during beta22 controller/navigation and menu positioning tests. Beta23 live visual results and broader client combinations remain unconfirmed.
Beta7 startup, retroactive discoveries and persistence, loot/death/ghost, click love and one observed stroll were reported as looking good. Imported artwork, full activity coverage and two-client interactions remain pending. Sleep/yawn now display rest cues even when a native skeleton cannot animate those exact reactions; beta10 still needs live verification. New texture files may require restarting WoW rather than just /reload.

It only watches and draws. It never moves your character, casts, clicks or writes in chat.

Adopt Target uses the readable NPC name as the local default label when available. An existing nickname remains unchanged; re-adopt the same NPC to fill the label on older saved custom choices. Manual IDs and unreadable names retain ID labels.

## Progression and Free mode
Default Progression mode retains all normal earned discovery, XP, colors and hats. Choose Free mode from main Settings or the native short menu to select any curated mascot immediately. Earned rewards, discoveries, location evidence and journal awards pause while Free mode is active. Free mascot selections are saved separately for the account or enabled character profile; Progression uses your previous earned choice, falling back to Nib if unavailable. The earned counters remain real; colors and hats still need their actual requirements. Switching modes never grants a discovery or XP.
In Mascot catalogue, Preview opens a temporary display inside the detailed catalogue panel. It shows the real discovery clue and lets you cycle supported animations and sprite colors/accessories, even locked ones. Native models retain their game-provided appearance; unavailable native animations use safe display fallbacks. This does not select the live mascot, share with party members, or alter progress. Close Preview, leave the page, or enter combat to cancel. Preview is unavailable during combat.

## Optional mascot sounds
The detailed Mascot sounds page has a master enable (off by default), four per-event toggles, and explicit test buttons. It uses the game's Effects (SFX) mute/volume without changing any audio settings. Real pet clicks and actual wake transitions may sound in both modes; only newly earned Progression discoveries and mascot levels trigger award sounds. Initial loading, historical credits, hidden mascot, combat, and visual previews are silent. Shared and per-event cooldowns limit repetition, and no sound is queued.
All four OGG/Vorbis effects are brief original procedural audio, not music; no external audio, game recordings, or samples were used. The deterministic source generator is tools/build_sfx.py. Re-encode with Python 3 and an existing FFmpeg libvorbis encoder; the compressed exact reference assets are in sounds/. Original sounds and generator are provided as part of this GPL-3.0-only project, to the extent applicable rights subsist.
Gamepad/unknown mode uses an independent owned mouse menu instead of triggering native menu lifecycle responses. The standard controller-friendly AddOns Settings entry remains accessible. Known mouse mode retains standard native popup menus. Longer nested lists scroll, while the compact main short menu fits all available choices on one page.
## License, artwork and source
Copyright (C) 2026 Hyperdoot5, to the extent copyright subsists in these materials.
Forever Mascot is distributed under the GNU General Public License, version 3 only (GPL-3.0-only). See LICENSE for the complete license and warranty disclaimer. You may modify and redistribute the covered work under those terms.

The Classic Nib vector artwork is adapted from the project author's original AI-assisted desktop Nib mascot. The other Classic characters and five Original creatures are original artwork developed for this project with AI assistance. No native World of Warcraft models or game textures are redistributed. Native companion appearances are provided by the installed game client. World of Warcraft is a trademark of Blizzard Entertainment; this is an independent addon, not endorsed by Blizzard.

The matching complete source archive is the matching beta23 tag and corresponding source ZIP in the GitHub release; source includes the Lua, editable raster artwork, and the classic vector art generator and build/test scripts. See SOURCE.md in that archive for details. The release ZIP contains runtime files only. The optional Windows importer is separate source; no executable is bundled with this addon.
