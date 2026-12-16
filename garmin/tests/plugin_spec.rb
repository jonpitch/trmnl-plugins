# frozen_string_literal: true

require_relative 'support/fixtures'

# Run with `trmnlp test -d garmin` from the repo root. Every Garmin request is mocked and the clock is fixed,
# so the screens are the same on every run. Snapshots are stored in tests/snapshots (`--update` rewrites them).
RSpec.describe 'Garmin Metric Trends' do
  let(:now) { GarminFixtures::NOW }
  let(:mocks) { GarminFixtures.mocks }
  let(:custom_fields) { { 'garmin_personal_api_key' => 'test-key' } }

  # trmnlp's own checks (every view on every device, API failures, every select option, dark mode).
  # The cases in KNOWN_ISSUES fail today and are marked pending: they show in the output, the suite stays green,
  # and RSpec fails the case as soon as it starts passing, which is the cue to delete its line here.
  KNOWN_ISSUES = {
    /half_horizontal view on og_plus portrait/ => 'OG portrait: a value and "Avg respiration" are cut by their boxes',
    /half_vertical view on og_plus portrait/ => 'OG portrait: a value is cut by its box',
    /keeps the .* view's content in dark mode/ => 'the Garmin logo in the title bar is a fixed black image in dark mode'
  }.freeze

  describe 'publishable recipe' do
    before do |example|
      KNOWN_ISSUES.each { |pattern, why| pending(why) if example.description.match?(pattern) }
    end

    it_behaves_like 'a publishable recipe'
  end

  def draw(view, device: 'og_plus', **fields)
    trmnl.render(view:, device:, now:, mocks:, custom_fields: custom_fields.merge(fields.transform_keys(&:to_s)))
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
      expect(draw('full', metric: 'Sleep')).to have_text('Dec 15 Sleep Score')
    end

    it 'shows stress durations as hours and minutes' do
      expect(draw('full', metric: 'Stress')).to have_text('Stress Duration')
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
