# WorldCalendar and birthdays

Dubyuchi v37 · Phase 6.2

## Try October 31

[Open the live WorldCalendar preview](https://emabis.github.io/Dubyuchi/docs/Dubyuchi-WorldCalendar-UI-Review.html). No download or Godot installation required. The calendar opens on October 31, 2026 at 23:58. [Offline HTML version](Dubyuchi-WorldCalendar-UI-Review.html).

1. Select Mira to see her tenth birthday. Return to the list and open Festival of Spirits. Halloween has its own entry on the same date.
2. Hide birthdays in **Filters**. This changes the list and icons. Mira still turns ten.
3. Advance two minutes and select **Today**. November 1 falls on a Sunday, so the Monday-first calendar needs six rows for November.
4. Browse another month. The small paper calendar keeps showing the current date while you look ahead.

The birthdays and personal appointments belong to a sample household. Neither preview writes them into a player save.

## Run the Godot preview

Import the root project in Godot 4.7. Open [world_calendar.tscn](../scenes/test_rooms/world_calendar.tscn) and press **F6**. The scene opens with the calendar closed. Click the paper under the year. The year and clock stay in place as the paper turns.

| Control | Action |
| --- | --- |
| Paper / X or Escape | Open / close the calendar |
| Left or right arrow | Browse months |
| Shift + left or right arrow | Browse years |
| Home | Return to today |
| Mouse wheel or detail arrows | Scroll through a long entry |
| M / D | Advance one minute / one day, even while paused |
| Space / T | Start or stop the test clock / switch between 1 and 10 simulated minutes per second |
| P / B | Toggle pausing while open / toggle the short midnight page turn |

The preview starts with pause-on-open enabled. The time controls are for testing. The calendar interface is still separate from the main play screen. The production clock speed and day/night behavior remain open.

## What changes in a save

The [character registry](../scripts/character_registry.gd) owns one clock. The existing age service and the [world calendar](../scripts/calendar/world_calendar.gd) share that clock. When game time advances, each registered character ages from their date of birth, including characters outside the current scene. A birthday can stay private while its owner still ages. Browsing the calendar never advances the simulation.

| Life stage | Age in completed years |
| --- | --- |
| Newborn | 0 |
| Baby | 1 |
| Toddler | 2–4 |
| Child | 5–12 |
| Teen | 13–19 |
| Adult | 20–39 |
| Middle-aged | 40–64 |
| Elder | 65 and up |

The clock stores its date, leap-day policy, minute of day, calendar settings and personal events. The [save loader](../scripts/aging/save_dates.gd) can reconstruct a date for older rosters and supply calendar defaults for saves that only have an age clock. Saving the roster preserves the last manual gameplay checkpoint. Create a new manual save to refresh that checkpoint.

## Events and open decisions

- [38 annual definitions](../data/calendar/annual.json) cover fixed dates, weekday rules and dates that vary by year. Easter stays off the grid until its year has a date in the settings table. The August 3 observance awaits a name. August 17 is provisional for Flight of the Dragon. Union Day uses November 30.
- [142 school entries](../data/calendar/academic.json) are grouped by pre-K, elementary, middle and high school. The calendar exposes school dates and holiday effects to other systems. School attendance, shop closures and festival activities still need gameplay support.
- Personal events can span days, recur, change or be cancelled. Visibility can depend on the owner, invitations, household and location.
- [Settings](../data/calendar/settings.json) supply season boundaries, event overrides and date tables. February 29 birthdays currently use February 28 in ordinary years. The clock also supports March 1.

Use `TimeManager.advance_minutes()` to advance the roster. Query `events_on()`, `school_on()` and `effects_on()` to look up a date. Use `register_event()`, `update_event()` and `cancel_event()` to manage a schedule. [Review fixtures](../data/calendar/review_sample.json) show the data fields.

## Public artwork

The HTML contains 46 event icons, 15 HUD images including 11 page-turn frames, 19 calendar and lettering images, and three sample portraits. The Godot review reads just the embedded PNG data from the HTML. Keep both files in their repository locations. The three portraits are snapshots. A renderer can supply updated crops through `set_portrait()`.

The public preview uses a solid background. It requires no Bedroom art or furniture pack. The public Bedroom and its save loader remain disabled. See the [asset inventory](../asset-pack/README.md) and [third-party notices](../THIRD_PARTY_NOTICES.md).

## Verification

After importing the project, run these from the root with a disposable Godot user profile. The tests exercise save and load operations.

```sh
godot --headless --fixed-fps 60 --script res://tests/calendar/check.gd
godot --headless --fixed-fps 60 --script res://tests/calendar/stage.gd
godot --headless --fixed-fps 60 --script res://tests/public_baby_room.gd
```

Godot 4.7.2 passed 239 calendar checks and 171 review-scene checks in headless mode. The public Baby room test reported zero failures. A graphical playthrough and final visual approval are still pending.
