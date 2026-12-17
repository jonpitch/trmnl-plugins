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
- `trmnlp`'s own "publishable recipe" checks run on every view and device: text cut off by its box, dark mode, API failures, and every select option.
- each screen is captured as a png in `tests/snapshots/linux/` and compared pixel for pixel. these are the images shown below.

pixel comparison is exact, and text and edges render slightly differently on arm and x86. CI runs on x86, so snapshots must be generated on x86 too. on an apple silicon mac (or any arm machine), run the tests with `DOCKER_DEFAULT_PLATFORM=linux/amd64`. it runs under emulation, so expect a few minutes per plugin. if the snapshots were made on arm, only some screens (the larger X portrait ones) may fail in CI.

after an intended visual change, rewrite the snapshots and commit them:

```bash
export DOCKER_DEFAULT_PLATFORM=linux/amd64   # arm machines only, see above
trmnlp test -d garmin --update
trmnlp test -d intervals.icu --update
```

a missing snapshot is created automatically when you run locally, but not in CI (`CI=true`), where it fails.

to see a report of all screens created and tests ran:

```bash
trmnlp test -d garmin --report report
trmnlp test -d intervals.icu --report report
```

then open `reports/index.html`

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
| <img src="intervals.icu/tests/snapshots/linux/intervals-calendar-half_vertical-og.png" width="400"> | <img src="intervals.icu/tests/snapshots/linux/intervals-calendar-quadrant-og.png" width="400"> |

## plugin options

### garmin

- `garmin_personal_api_key` - your Garmin Peronsal API key ([instructions](https://developer.garmin.com/gc-developer-program/personal/personal-api/))
- `metric` - the metric to display. options are `Sleep`, `HRV`, `Stress`, `Body Battery`
- `timeframe` - the timeframe shown in the graph. `7 days` or `4 weeks`
- `data_freshness` - `fallback` (default) shows sleep and HRV once synced and the last complete day for everything else. `live` also shows today so far for stress and body battery. Anything not synced yet falls back to the previous day
- `quadrant` - in quadrant view, which part of the UI to display

### intervals.icu

- `intervals_athlete_id` - your Intervals.icu athlete ID
- `intervals_api_key` - your Intervals.icu API key
- `display` - the information to display. `Calendar` or `Fitness`

## contributing

- fork this repository and build your change. open a PR
- `trmnlp lint` and `trmnlp test ...` must pass
    - if you have an intentional UI change, run `trmnlp test --update` to generate new snapshots (on arm machines, with `DOCKER_DEFAULT_PLATFORM=linux/amd64`, see [tests](#tests))

changes must adhere to [trmnl best practices](https://trmnl.com/blog/plugin-recipe-publishing-tips) and look good on these screens:
- OG 1-bit and 2-bit
- X 1-bit, landscape and portrait

## known issues

the Garmin Connect Personal API can throw 500 errors when requesting tokens from edge locations.