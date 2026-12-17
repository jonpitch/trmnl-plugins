# frozen_string_literal: true

require_relative 'support/fixtures'

# Run with `trmnlp test -d intervals.icu` from the repo root. Every intervals.icu request is mocked and the clock
# is fixed, so the screens are the same on every run. Snapshots are stored in tests/snapshots (`--update` rewrites them).
RSpec.describe 'Intervals.icu' do
  let(:now) { IntervalsFixtures::NOW }
  let(:mocks) { IntervalsFixtures.mocks }
  let(:custom_fields) { { 'intervals_athlete_id' => 'i123456', 'intervals_api_key' => 'test-key' } }

  # trmnlp's own checks: every view on every device, API failures, every select option, dark mode.
  it_behaves_like 'a publishable recipe'

  VIEWS = %w[full half_horizontal half_vertical quadrant].freeze

  def draw(view, device: 'og_plus', **fields)
    trmnl.render(view:, device:, now:, mocks:, custom_fields: custom_fields.merge(fields.transform_keys(&:to_s)))
  end

  describe 'calendar' do
    VIEWS.each do |view|
      it "draws the three days in #{view}" do
        expect(draw(view, display: 'calendar')).to match_snapshot("intervals-calendar-#{view}-og")
      end

      it "draws the three days in #{view} on the X" do
        expect(draw(view, device: 'v2', display: 'calendar')).to match_snapshot("intervals-calendar-#{view}-x")
      end
    end

    it 'shows a completed workout once, not also as its planned event' do
      screen = draw('full', display: 'calendar')
      expect(screen).to have_text('Tempo Run', count: 1)
    end

    it 'shows yesterday, today and tomorrow, and nothing else from the week' do
      screen = draw('full', display: 'calendar')
      %w[Yesterday Today Tomorrow].each { |day| expect(screen).to have_text(day) }
      expect(screen).to have_no_text('Endurance')
      expect(screen).to have_no_text('Long Ride')
    end

    it 'still shows planned workouts that are not done yet' do
      screen = draw('full', display: 'calendar')
      expect(screen).to have_text('Technique')
      expect(screen).to have_text('Sweet Spot')
    end

    it 'shows a completed workout that was never planned' do
      expect(draw('full', display: 'calendar')).to have_text('Strength')
    end

    context 'with nothing planned or done' do
      let(:mocks) { IntervalsFixtures.mocks(events: { json: [] }, activities: { json: [] }) }

      it 'draws three empty days' do
        screen = draw('quadrant', display: 'calendar')
        expect(screen).to have_text('No activities', count: 3)
        expect(screen).to match_snapshot('intervals-calendar-empty-quadrant-og')
      end
    end
  end

  # Weather comes from the forecast endpoint, fetched by transform.js (not polled). The mock has 14 days of
  # detail; only the days on the calendar may reach the screen. Yesterday has no forecast (they start today).
  describe 'weather' do
    it 'shows low and high for today and tomorrow in full' do
      screen = draw('full', display: 'calendar')
      expect(screen).to have_text("-2\u00b0 / 3\u00b0")
      expect(screen).to have_text("-4\u00b0 / 4\u00b0")
      expect(screen).to have_no_text("2\u00b0 / 8\u00b0")
    end

    it 'shows it in half_vertical but not in half_horizontal' do
      expect(draw('half_vertical', display: 'calendar')).to have_text("-2\u00b0 / 3\u00b0")
      expect(draw('half_horizontal', display: 'calendar')).to have_no_text("-2\u00b0 / 3\u00b0")
    end

    it 'shows it in the quadrant on the X only' do
      expect(draw('quadrant', device: 'v2', display: 'calendar')).to have_text("-2\u00b0 / 3\u00b0")
      expect(draw('quadrant', display: 'calendar')).to have_no_text("-2\u00b0 / 3\u00b0")
    end

    context 'when the forecast request fails' do
      let(:mocks) { IntervalsFixtures.mocks(weather: { status: 500, json: {} }) }

      it 'still draws the calendar, without weather' do
        screen = draw('full', display: 'calendar')
        expect(screen).to have_text('Tempo Run').and(have_no_text("\u00b0 /"))
      end
    end
  end

  describe 'fitness' do
    VIEWS.each do |view|
      it "draws fitness, fatigue and form in #{view}" do
        expect(draw(view, display: 'fitness')).to match_snapshot("intervals-fitness-#{view}-og")
      end

      it "draws fitness, fatigue and form in #{view} on the X" do
        expect(draw(view, device: 'v2', display: 'fitness')).to match_snapshot("intervals-fitness-#{view}-x")
      end
    end

    it 'labels the three numbers' do
      screen = draw('full', display: 'fitness')
      %w[Fitness Fatigue Form].each { |label| expect(screen).to have_text(label) }
    end
  end

  describe 'when intervals.icu fails' do
    {
      'the events request' => :events,
      'the activities request' => :activities,
      'the wellness request' => :wellness
    }.each do |name, key|
      context "and #{name} returns an error" do
        let(:mocks) { IntervalsFixtures.mocks(key => { status: 500, json: { error: 'down' } }) }

        it 'still draws the calendar without page errors' do
          screen = draw('full', display: 'calendar')
          expect(screen).to have_no_problems
          expect(screen).to match_snapshot("intervals-error-#{key}-calendar-og")
        end
      end
    end
  end
end
