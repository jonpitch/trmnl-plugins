# trmnl-plugins

a collection of [trmnl](https://trmnl.com/) plugins.

## local development

- setup [trmnlp](https://github.com/usetrmnl/trmnlp)
- `cp .env.example .env`
- modify `.env` accordingly

`trmnlp` loads `.env` from the current directory and passes it to the container,
so run it from the repo root: `trmnlp serve -d garmin`

## tests

```bash
trmnlp test -d garmin
trmnlp test -d intervals.icu
```

each plugin has a `tests/` folder:

- every API request is mocked (`tests/support/fixtures.rb`) and the clock is fixed, so the screens are the same on every run.
- `trmnlp`'s own "publishable recipe" checks run on every view and device. cases that fail today are listed under `KNOWN_ISSUES` in the spec and marked pending. once one is fixed, rspec fails it until its line is removed.
- each screen is captured as a png in `tests/snapshots/linux/` and compared pixel for pixel. these are the images shown below.

after an intended visual change, rewrite the snapshots and commit them:

```bash
trmnlp test -d garmin --update
trmnlp test -d intervals.icu --update
```

## screens

more are in each plugin's `tests/snapshots/linux/`.

### garmin (sleep)

| full | half horizontal |
|---|---|
| <img src="garmin/tests/snapshots/linux/garmin-sleep-full-og.png" width="400"> | <img src="garmin/tests/snapshots/linux/garmin-sleep-half-horizontal-og.png" width="400"> |

| half vertical | quadrant (graph) |
|---|---|
| <img src="garmin/tests/snapshots/linux/garmin-sleep-half-vertical-og.png" width="400"> | <img src="garmin/tests/snapshots/linux/garmin-sleep-quadrant-graph-og.png" width="400"> |

### intervals.icu

| calendar, full | fitness, full |
|---|---|
| <img src="intervals.icu/tests/snapshots/linux/intervals-calendar-full-og.png" width="400"> | <img src="intervals.icu/tests/snapshots/linux/intervals-fitness-full-og.png" width="400"> |

| calendar, half vertical | calendar, quadrant |
|---|---|
| <img src="intervals.icu/tests/snapshots/linux/intervals-calendar-half-vertical-og.png" width="400"> | <img src="intervals.icu/tests/snapshots/linux/intervals-calendar-quadrant-og.png" width="400"> |
