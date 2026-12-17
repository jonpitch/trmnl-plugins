# frozen_string_literal: true

require_relative 'support/fixtures'

# Run with `trmnlp test -d garmin` from the repo root. Every Garmin request is mocked and the clock is fixed,
# so the screens are the same on every run. Snapshots are stored in tests/snapshots (`--update` rewrites them).
RSpec.describe 'Garmin Metric Trends' do
  let(:now) { GarminFixtures::NOW }
  let(:mocks) { GarminFixtures.mocks }
  let(:custom_fields) { { 'garmin_personal_api_key' => 'test-key' } }

  # trmnlp's own checks: every view on every device, API failures, every select option, dark mode.
  it_behaves_like 'a publishable recipe'

  def draw(view, device: 'og_plus', orientation: :landscape, **fields)
    trmnl.render(view:, device:, orientation:, now:, mocks:, custom_fields: custom_fields.merge(fields.transform_keys(&:to_s)))
  end

  def slug(*parts) = parts.join('-').downcase.gsub(/[^a-z0-9]+/, '-')

  METRICS = ['Sleep', 'Stress', 'HRV', 'Body Battery'].freeze
  QUADRANTS = %w[Hero Stats Stages Graph].freeze

  describe 'screens' do
    METRICS.each do |metric|
      %w[full half_horizontal half_vertical].each do |view|
        it "draws #{metric} in #{view}" do
          expect(draw(view, metric:)).to match_snapshot(slug('garmin', metric, view, 'og'))
        end
      end

      it "draws #{metric} in full on the X" do
        expect(draw('full', device: 'v2', metric:)).to match_snapshot(slug('garmin', metric, 'full', 'x'))
      end

      QUADRANTS.each do |quadrant|
        it "draws #{metric} in the quadrant, #{quadrant}" do
          screen = draw('quadrant', metric:, quadrant:)
          expect(screen).to match_snapshot(slug('garmin', metric, 'quadrant', quadrant, 'og'))
        end
      end
    end

    it 'draws the 4 week timeframe' do
      screen = draw('full', metric: 'Sleep', timeframe: '4 weeks')
      expect(screen).to have_text('Last 4 Weeks')
      expect(screen).to match_snapshot('garmin-sleep-full-4-weeks-og')
    end
  end

  describe 'data' do
    it "shows yesterday's sleep score" do
      screen = draw('full', metric: 'Sleep')
      expect(screen).to have_text('Sleep Score')
      expect(screen).to have_text('Dec 15')
    end

    it 'shows stress durations as hours and minutes' do
      expect(draw('full', metric: 'Stress')).to have_text('Stress Duration')
    end
  end

  # The transform asks for data through today. Sleep and HRV are dated by wake-up day, so they show today once
  # synced. Stress and body battery show today only in "live" mode. Anything incomplete falls back a day.
  describe 'data freshness' do
    TODAY = '2026-12-16'

    def entry(rows, **changes) = rows.last.merge('calendarDate' => TODAY).merge(changes.transform_keys(&:to_s))

    def mocks_with_today(sleep: {}, hrv: {}, summary: {})
      GarminFixtures.mocks(
        sleep: { json: GarminFixtures.sleep_days + [entry(GarminFixtures.sleep_days, **sleep)] },
        hrv: { json: { 'hrvSummaries' => GarminFixtures.hrv_days + [entry(GarminFixtures.hrv_days, **hrv)] } },
        summaries: { json: { 'data' => GarminFixtures.summary_days + [entry(GarminFixtures.summary_days, **summary)] } }
      )
    end

    context 'with everything for today synced' do
      let(:mocks) { mocks_with_today }

      it 'shows today for sleep and HRV' do
        expect(draw('full', metric: 'Sleep')).to have_text('Dec 16')
        expect(draw('full', metric: 'HRV')).to have_text('Dec 16')
      end

      it 'keeps stress on the last complete day by default' do
        screen = draw('full', metric: 'Stress')
        expect(screen).to have_text('Dec 15').and(have_no_text('Dec 16'))
      end

      it 'shows today for stress and body battery when live' do
        expect(draw('full', metric: 'Stress', data_freshness: 'live')).to have_text('Dec 16')
        expect(draw('full', metric: 'Body Battery', data_freshness: 'live')).to have_text('Dec 16')
      end
    end

    context 'when today has not synced yet' do
      let(:mocks) do
        mocks_with_today(sleep: { sleepScores: { 'overall' => {} } }, hrv: { lastNightAvg: nil },
                         summary: { stress: {} })
      end

      it 'falls back to yesterday for every metric, live or not' do
        %w[fallback live].each do |mode|
          METRICS.each do |metric|
            screen = draw('full', metric:, data_freshness: mode)
            expect(screen).to have_text('Dec 15').and(have_no_text('Dec 16'))
          end
        end
      end
    end
  end

  # The X in portrait is the tightest screen for numbers: values must stay on one line and whole.
  describe 'on the X in portrait, with a long stress duration' do
    let(:mocks) do
      days = GarminFixtures.summary_days.map do |day|
        day.merge('stress' => day['stress'].merge('restDurationInMillis' => (10 * 3600 + 10 * 60) * 1000))
      end
      GarminFixtures.mocks(summaries: { json: { 'data' => days } })
    end

    def draw_portrait(view, **fields) = draw(view, device: 'v2', orientation: :portrait, metric: 'Stress', **fields)

    %w[full half_horizontal half_vertical].each do |view|
      it "draws the #{view} view" do
        screen = draw_portrait(view)
        expect(screen).to have_text('10h 10m').and(have_no_cut_text).and(have_no_overlapping_text)
        expect(screen).to match_snapshot(slug('garmin', 'stress', view, 'x', 'portrait'))
      end
    end

    %w[full half_horizontal].each do |view|
      it "draws the #{view} view with a wide first fact (Sleep)" do
        screen = draw(view, device: 'v2', orientation: :portrait, metric: 'Sleep')
        expect(screen).to have_no_cut_text.and(have_no_overlapping_text)
        expect(screen).to match_snapshot(slug('garmin', 'sleep', view, 'x', 'portrait'))
      end
    end

    QUADRANTS.each do |quadrant|
      it "draws the #{quadrant} quadrant" do
        screen = draw_portrait('quadrant', quadrant:)
        expect(screen).to have_no_cut_text.and(have_no_overlapping_text)
        expect(screen).to match_snapshot(slug('garmin', 'stress', 'quadrant', quadrant, 'x', 'portrait'))
      end
    end
  end

  describe 'when Garmin fails' do
    {
      'the token request is refused' => { token: { status: 401 } },
      'the sleep request fails' => { sleep: { status: 500 } },
      'the daily summaries request fails' => { summaries: { status: 503 } }
    }.each do |reason, overrides|
      context "and #{reason}" do
        let(:mocks) { GarminFixtures.mocks(overrides) }

        it 'shows the error instead of a broken chart' do
          screen = draw('full')
          expect(screen).to have_text('an API request failed')
          expect(screen).to have_no_problems
          expect(screen).to match_snapshot(slug('garmin-error', overrides.keys.first, 'og'))
        end
      end
    end
  end
end
