# Changelog

## 1.5.1 Beta
- Discover group skinners from readable cast starts and cast/channel bars, even when no remote success event is delivered.
- Accept target, mouseover and nameplate cast events only after matching the caster to the current group roster.
- Compare readable cast IDs or the client's localized Skinning name; unavailable and restricted data remain ignored.
- Keep observed skinners visible when their addon reports an unknown profession. Starts and polling do not invent completed skins, material value or automatic rotation participation.
- Options → General → Print diagnostics now includes Skinner discovery counters.
- Regression simulations cover missing success events, aliases, localized names, channels, nonmembers and restricted API results. Real-client verification remains required.

## 1.5.0 Beta
- Options button and four settings tabs: General, Pricing, Rotation and Window.
- Save/cancel drafts, complete-form validation and per-character persistence using existing saved settings.
- Controls for sound, corpse reminders/nameplate icons/combat hiding, minimap visibility, participation, pricing/TSM expression, manual partner, profession override and window size/position.
- Group refresh and diagnostics buttons; Sessions gains a confirmed New evening action.
- Compact header keeps Sessions and Options accessible when the main window is resized.
- Existing slash commands remain supported. No change to active AV/PvP chat-lockdown restrictions.
- Simulated regression coverage; real-client testing is still needed.

## 1.4.0 Beta
- Personal evening ledger and separate dungeon/raid visits, with skins, reference material value and unpriced units.
- Sessions window; history survives group/rotation resets and reloads.
- Observed non-addon skinners and local manual profession marks; observed counts remain incomplete and their value unknown.
- Locally confirmed corpse alerts require cleared ordinary loot and a readable Skinnable tooltip.
- Optional nameplate skin icon and combat hiding.
- Local readable Skinning events can be recorded solo and while rotation participation is paused.
- Active AV/PvP communication restrictions remain respected.
- Simulated regression coverage; real-client testing is still needed.

## 1.3.3 Beta
- First public beta: rotation, confirmed skinners, TSM/Auctionator material values, readable corpse reminders, resize/minimap controls and manual fallback.
- Narrow Forever client handling of the reported realm restriction flag, while honoring active lockdown and API refusals.

