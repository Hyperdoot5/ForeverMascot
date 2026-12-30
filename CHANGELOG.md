# Changelog

## [0.4.0-beta23] - 2026-12-29
- The owned right-click short menu is compact again: one 220 × 273 UI-unit list with 20-unit rows and all currently available top-level actions visible at once. The title doubles as a drag handle; Back remains available in nested lists, and unusually long submenus scroll one row at a time instead of flipping pages. Detailed settings pickers retain their existing larger layout.
- Retains beta22 draggable, remembered normalized menu position and clamp-to-screen behavior, and beta21 controller-safe independent owned menu path in gamepad/unknown modes. Known mouse-mode native menus and stock controller Settings navigation are unchanged.
- Public beta for WoW: Forever 1.60.1 (interface 16001). All 199 offline Lua 5.1 tests passed, including root action reachability, long-list scrolling, position persistence and controller isolation. Beta22 was live-tested with no errors, including controller navigation and remembered drag position; beta23-specific live results and broader UI/addon combinations are not yet confirmed.

## [0.4.0-beta22] - 2026-12-29
- Owned menu opens beside the mascot initially, can be dragged by its title, remembers validated normalized screen position and clamps to fit. Confirmed in live testing with controller navigation and no reported errors.

## [0.4.0-beta21] - 2026-12-29
- Controller/unknown UI mode uses independently owned mouse menus for mascot, appearance and catalogue location pickers, avoiding the native menu lifecycle that was producing protected-action errors. Standard native AddOns settings remain controller-navigable; detailed mouse panels do not force native navigation.

## [0.4.0-beta20] - 2026-12-29
- Wardrobe previews display locked colors and accessories without equipping, unlocking, changing saved selections or sending party messages. Native mascots use a labelled illustrated sample where cosmetics cannot be applied to their models. Previews close on combat or leaving the page and stay silent.

## [0.4.0-beta19] - 2026-12-28
- Optional original short nonmusical mascot sounds for petting, confirmed wake, actual discovery, and earned mascot level-up. Master starts off; individual toggles and explicit test buttons in native Mascot sounds settings. Uses the existing game Effects (SFX) channel, with fixed modest level, shared and per-event cooldowns. No sound setting changes, external recordings, music, or game audio copied.
- Silent on initial loading and historical credits, in combat, on catalogue/reaction previews, when hidden, and for progression awards that never occur in Free mode. Pet/wake may still play in Free mode if enabled. No animation-loop audio; only real events and explicit tests.
- The gamepad/unknown mode native short-menu Settings entry is now informational and disabled (no callback). Use Game menu > Options > AddOns > Forever Mascot. Mouse-only settings shortcut remains available outside combat, and all standard native settings pages remain. This removes the exact reported actionable Settings response but does not guarantee native menu interactions are universally free of taint.
- Private local test candidate. Live client playback, controller menu handling and beta18 features require verification.
## [0.4.0-beta18] - 2026-12-28
- Default Progression mode uses earned mascot discoveries. Optional Free mode immediately enables curated mascots while pausing XP, journal awards, and discovery credit. Your previous earned selection remains separate; account and character Free selections persist independently. Returning to Progression restores the prior eligible look without granting a discovery.
- Native Settings and the existing short menu include mode controls. Catalogue rows distinguish earned choices from Free-mode availability and retain real discovery requirements; earned colors and hats remain earned.
- A local-only catalogue Preview lets you view curated mascots (including locked), try animations, sprite colors and accessories, and see actual unlock requirements. Native models keep their own appearance. It never equips, shares, records or unlocks; close the preview, navigate away or enter combat to cancel it. No protected input or native Settings transition added.
- Local beta candidate; public beta17 remains unchanged. Live testing required.
## [0.4.0-beta17] - 2026-12-28
- Restore the complete native Settings category tree and native menus in all interface modes, so standard controller navigation is available again. All beta15 stroll, route, layering and display settings remain.
- Only avoid addon-triggered Settings.OpenToCategory when gamepad UI is enabled or its status is unavailable. /mascot, shortcut Settings and page buttons print the native navigation path in those modes; mouse navigation remains unchanged.
- The owner reported no errors in the live beta17 gamepad/settings regression. This is a narrowly tested mitigation, not a guarantee against all native menu taint or addon combinations. All 161 offline Lua 5.1 checks passed.
- First public Beta candidate for World of Warcraft: Forever 1.60.1 (interface 16001). GPL-3.0-only with matching corresponding source.

Earlier development entries below describe private candidates, not public releases.

## [0.4.0-beta16] - 2026-12-28
- Addon settings use a separate movable window; /mascot and the right-click Settings action no longer open Blizzard Settings. Known mouse-mode startup registers at most a static informational AddOns entry.
- Gamepad or unreadable interface mode uses addon-owned pointer menus, including catalogue location choices, with submenu navigation and pagination. No input-binding modifications, protected function calls, native frame hooks or gamepad API overrides.
- This mitigates the reported native panel-close taint path ending in SetPreferredGamepadInteractTarget. Offline regression only; live gamepad validation required before publication.
## [0.4.0-beta15] - 2026-12-28
- Adjustable stroll speed from 15 to 120 UI units per second (45 default). Applies to custom routes, rectangle travel and legacy movement without changing the rest pauses or moving the player.
- Placement & display includes UI layer: Background, Low, Medium (default) and High. Only the mascot's own frame and its children change; other UI and protected elements remain untouched. Same-strata order can vary among addons, and dialogs/tooltips retain their own strata.
- Click a numbered waypoint to select/highlight it, then Delete point removes only that draft point. Click empty space to add; repeated clicks cycle overlapping points. Undo-last, Clear draft, Save and Cancel retain their existing meanings.
- 156 Lua 5.1 checks pass, including six new beta15 tests. Live verification pending; private candidate only.

## [0.4.0-beta14] - 2026-12-28
- Custom rectangle can start outside its selected area. Walk from a fixed/free home to the nearest rectangle entry, explore the region, and return via that entry. Whole mascot stays on-screen throughout; existing bottom and Around home modes are unchanged.
- New Custom route mode: use Edit route to click up to 24 ordered waypoints; undo, clear draft, save or cancel. Saved normalized foot positions clamp to current screen and mascot size. Route preview is click-through; only the explicit editor captures clicks and releases them on cancel, combat, hide, drag, page close and settings changes. Walk home through ordered points and back.
- 150 Lua 5.1 checks pass, including nine new tests for beta14. Live verification pending. Private candidate; no public release.

## [0.4.0-beta13] - 2026-12-28
- Custom rectangle visits a random distant point in the selected screen region and walks straight to it and back, rather than reusing the Around home path and fixed travel cap. The whole mascot stays inside the previewed rectangle and returns to its exact home and idle pose.
- Rectangle sliders now initialize their native thumb when first visible (including Left and Bottom at 0%) and preserve the saved value and range limits. No saved-variable migration.
- 141 Lua 5.1 checks pass, including six new custom-stroll/slider checks. Live-client verification pending. Private candidate only; no publication.

## [0.4.0-beta12] - 2026-12-28
- Beta11 live rat and town humanoid default-model adoption passed. Adopted creature labels now retain a readable name from the same verified selected NPC; preserve user nicknames, local-only provenance, existing ID fallback if name unavailable, manual-ID behavior and alias/discovery protection. Re-adopting an existing target fills its name without adding a duplicate.
- 135 Lua 5.1 checks pass; actual name retest pending. No public release.

## [0.4.0-beta11] - 2026-12-28
- Live beta10 tests confirmed the settings, nicknames, movement, hidden UI anchor fallback, catalogue and rest cues. Both a town humanoid and a rat loaded a verified default appearance but four unrelated catalogue rows remained unresolved.
- When the exact model is unavailable, allow the same verified selected creature's pinned default display as a provisional local-only custom choice. Known curated NPC/display aliases are still blocked, unresolved aliases are rechecked later, no discovery or XP is granted, no manual-ID exception, and secret or mismatched target identity fails closed. The previous mascot stays unchanged on failure.
- 132 Lua 5.1 offline tests pass; actual game retest pending. No public release.

## [0.4.0-beta10] - 2026-12-27
- Main settings use categorized mascot and cosmetic dropdowns instead of next/previous arrows; unlocked options only, with locked requirements retained in the catalogue and wardrobe. Subpages have Back navigation. Nicknames are local to each mascot/appearance profile, with legacy names retained on the selected mascot and labels showing nickname (original).
- Walking & movement shows only controls for the selected zone: Bottom route, Around home (distance in horizontal/vertical UI units), or Custom rectangle (screen percentages). A temporary click-through outline shows the allowed zone and home marker; unavailable or invalid choices are explained. A visible Ellesmere primary action bar is supported, with safe fallback when hidden.
- Target adoption tries the readable actual appearance first and, if unavailable, one verified default NPC appearance fallback. Default can differ from the exact target; the fallback requires complete catalogue checking. Secret/unreadable identity, target changes, unresolved aliases and known curated matches remain protected. No discovery or XP is granted. Failure messages identify the NPC/display ID when readable.
- Live beta9 feedback identified missing settings clarity and an unreadable humanoid display. Beta10 offline checks do not prove actual live display IDs or UI rendering; private beta only, live testing pending.

## [0.4.0-beta9] - 2026-12-26
- The mascot catalogue is a continuous scrollable list with collection tabs, name search, exact zone/dungeon filters and Your location. Discovery clues and known location labels remain visible; the currently readable numeric context filters the list without granting discoveries or making assumptions when location cannot be read.
- Sleep and yawn previews have visible Zz cues on original art and native models, with the rest effects drawn above child model frames. Native sleep only uses a supported skeleton animation, otherwise idle is held; the native yawn cue is not a guaranteed skeletal emote. /mascot test sleep and the older AFK command both work.
- New Walking & movement page: interval midpoint 30-900 seconds with randomized wait (270 seconds default gives 180-360). Choose original bottom-screen route, radius around home/opt-in live UI anchor, or custom rectangle with percentage sliders. Bounds constrain the mascot frame, skip insufficient areas or home outside, stop during combat/rest/drag/lock/reduced motion, and return to the original preset. No movement of the character or protected UI elements.
- Includes all beta8 changes. Beta7 live observations: startup, historical discovery, persistence, loot/death/ghost, click love and observed stroll looked good. Beta9 changes remain pending real-client acceptance; artwork import, complete activity reactions and two-client interactions are not yet verified.

## [0.4.0-beta8] - 2026-12-26
- Illustrated hats and face/body accessories follow the same whole-sprite lift and turn as their mascot, including Wisp. Native models now show a floating seasonal badge, not fitted head-bone equipment; their saved sprite cosmetics are retained.
- Main settings now include preview, skin/color/hat selection, nickname, personality descriptions and a 60-360 size slider. Larger Small/Medium/Large presets (128/192/264); existing saved sizes are preserved. Browse all collections and all cosmetic requirements from the main page; the short menu omits locked choices while retaining available actions.
- Placement & display provides safe fallback when the built-in UI frame is hidden. Player portrait follows EllesmereUIUnitFrames when visible, including its portrait backdrop. Save up to 12 named screen-relative custom locations; replace/rename/delete presets and restore built-ins without deleting separate custom spots. Replacement action-bar positions are fixed screen positions, not extra-bar anchors.
- Custom Mascots quick menu exposes Adopt Target for eligible targets. Use the readable selected NPC display; keep target selected during verification. Manual IDs and verified curated NPC/display matches remain gated. When unrelated catalogue variants are unresolved, actual targets can be marked provisional, local-only. A later verified catalogue match blocks the provisional choice without granting discovery/XP or removing the saved record.
- Offline regression checks cover these paths. Beta7 live startup, prior discovery and persistence looked good; beta8 appearance/layout/sizing, native seasonal overlay, actual Rat adoption, portrait and saved locations still require live-client testing. Custom artwork, activity reactions and two-client interactions remain pending.

## [0.4.0-beta7] - 2026-12-24
- Conservative account-wide historical discovery credit: exact prior addon real-zone names with unique localized map matches, verified numeric visit history, complete Forever zone exploration achievements, and exact completed Spelunker dungeon criteria/full achievements.
- One bounded deferred login check and readiness retry; /mascot history can trigger an explicit recheck. New positive grants are preserved across characters, with a single summary and optional journal entry marked as past credit, not a fabricated visit date.
- Ambiguous names, old dungeon text, partial exploration, map art and unavailable/secret evidence do not grant unlocks. No auto-equip, no lost unlocks, no historical XP.

## [0.4.0-beta6] - 2026-12-24
- Expanded the Azeroth catalogue to 49 verified Forever species/NPC records (the original six plus 43 separately chosen companions). Ten legacy built-ins stay available; each added companion has an account-wide location discovery.
- Searchable paged catalogue and compact alphabetical game menu; no eager native model creation. Related discoveries announce together. Exact verified duplicate primary displays are hidden, preserving the original six.
- All curated species reserve their IDs and readable display variants from custom adoption. Existing adopted matching models migrate to the corresponding curated choice and silently retain unlocks, account/character selection and nickname. No unrelated discoveries or invented journals.
- Discovery is thematic visitation, not actual pet acquisition: no premium purchase, season wait, drop farming, reputation or profession gate. Native live appearance and event checks remain pending.

## [0.4.0-beta5] - 2026-12-24
- Local-only custom image packs, independent of base updates. Separate Windows importer converts personal PNGs into transparent game-compatible TGA and a validated dependent addon.
- Adopt Target for readable creature NPCs and manual creature/display IDs; verify model loads before persisting or selecting. No players, pet-owner identity, ownership or gameplay action.
- Custom choices can be selected per character; missing image pack retains the saved choice with Nib fallback. Names, IDs and image paths never enter party look packets (advertise Nib instead).

## [0.4.0-beta4] - 2026-12-24
- Six optional account-wide mascot discoveries reward visiting four zones and two dungeon instances. Ten mascots are available without discovery.
- Existing account and inactive/active character-profile selections are grandfathered silently; prior text-only exploration history does not create fake discoveries.
- Locked mascots show thematic clues; actual visit unlocks once with a local notification and optional adventure journal entry. No automatic equip, XP requirement, chores, or time gates.
- Native and original mascots can still visit from party members without unlocking the corresponding local choice. Detection uses verified Forever map/instance IDs and bounded event-driven retries.

## [0.4.0-beta3] - 2026-12-24
- Added five original illustrated mascots and six native Azeroth companion choices, retaining all five classic keys.
- Grouped collections; native model resolves through the client and falls back to Nib when unavailable. Native appearance is fixed while saved colors/hats remain intact.
- Distinct sprite reactions and reduced-motion controls; native model-supported emotes plus UI reaction movement. Native camera/framing and model-specific animation behavior require live testing.

## [0.4.0-beta2] - 2026-12-24
- Optional separate mascot per character: skin, color, worn extra, custom name and personality.
- First enable copies the account appearance; disable keeps saved character choices; Copy account appearance resets those five choices only.
- Shared XP/unlocks, adventure journal, position, size and behavior settings unchanged. Character identity stays local; party messages contain only the selected look and existing allowlisted actions.
- Unavailable or ambiguous character identity falls back to the account appearance.

## [0.4.0-beta] - 2026-12-24
- Added distinct skin flourishes while retaining the reduced-motion mode.
- Added conservative optional reactions for verified fishing loot, known learned recipe casts, mount transitions, explicit dungeon completion, and readable near-death recovery after combat.
- Added local custom names, Classic/Lively/Calm personality choices and two collectible Explorer/Champion hats.
- Added a local bounded adventure journal (100 entries) with permanent milestone totals and silent reward backfill from existing progress.
- Added opt-in, rate-limited party waves, dances and victory celebrations, compatible with the existing v1 look protocol.
- Beta: offline tests passed; live Forever client event availability, art reload and two-client party interactions still need verification.

## [0.3.1] - 2026-12-24
- Fixed full-bag reminders when ordinary bag information is incomplete or temporarily unavailable.
- Party visitors now accept only the current party channel and recognized roster members, with one mascot per member across reloads.

## [0.3.0] - 2026-12-24
- New things to wear: quest marker (a "!" that turns into a "?" when you hand in a quest), fishing hat, miner's helmet (its lamp
  glows from 8 in the evening until 6 in the morning), engineer's goggles, adventurer's backpack, chef's hat, pirate hat and
  tattered hood.
- Gone: red bow, cozy scarf, round glasses, flowers and little crown. A mascot that wore one now wears nothing.
- Mascot levels go up to 13. The colors and the wizard hat unlock at the same levels as before.
- Pirate hat on Pirates' Day, September 19. No more holiday hats in February and midsummer: those were the bow and the flowers.
- A party member's mascot still visits when it wears something your version doesn't have.

## [0.2.0] - 2026-12-24
- Forever Nib is now Forever Mascot, with five mascots to choose from.
- New: petting, quests, new places, achievements, bosses, reminders, emote answers, dozing, yawning, holiday hats, strolls,
  perching, quiet fights, less motion, levels that unlock hats and colors, and visits from party members' mascots.
- Settings from Forever Nib don't carry over.

## [0.1.0] - 2026-12-23
- First version, as Forever Nib: reactions to level-ups, loot, death and going AFK.
