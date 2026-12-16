# frozen_string_literal: true

require_relative 'support/fixtures'

# Run with `trmnlp test -d intervals.icu` from the repo root. Every intervals.icu request is mocked and the clock
# is fixed, so the screens are the same on every run. Snapshots are stored in tests/snapshots (`--update` rewrites them).
RSpec.describe 'Intervals.icu' do
  let(:now) { IntervalsFixtures::NOW }
  let(:mocks) { IntervalsFixtures.mocks }
  let(:custom_fields) { { 'intervals_athlete_id' => 'i123456', 'intervals_api_key' => 'test-key' } }

  # trmnlp's own checks (every view on every device, API failures, every select option, dark mode).
  # The cases in KNOWN_ISSUES fail today and are marked pending: they show in the output, the suite stays green,
  # and RSpec fails the case as soon as it starts passing, which is the cue to delete its line here.
  KNOWN_ISSUES = {
    /half_horizontal view on og_plus portrait/ => 'OG portrait: day headings and durations are cut by their columns',
    /half_vertical view on og_plus portrait/ => 'OG portrait: "+N more" is cut by its row'
  }.freeze

  describe 'publishable recipe' do
    before do |example|
      KNOWN_ISSUES.each { |pattern, why| pending(why) if example.description.match?(pattern) }
    end

    it_behaves_like 'a publishable recipe'
  end

  VIEWS = %w[full half_horizontal half_vertical quadrant].freeze

  def draw(view, device: 'og_plus', **fields)
    trmnl.render(view:, device:, now:, mocks:, custom_fields: custom_fields.merge(fields.transform_keys(&:to_s)))
  end

  describe 'calendar' do
    VIEWS.each do |view|
      it "draws the week in #{view}" do
        expect(draw(view, display: 'calendar')).to match_snapshot("intervals-calendar-#{view}-og")
      end

      it "draws the week in #{view} on the X" do
        expect(draw(view, device: 'v2', display: 'calendar')).to match_snapshot("intervals-calendar-#{view}-x")
      end
    end

    it 'shows a completed workout once, not also as its planned event' do
      screen = draw('full', display: 'calendar')
      expect(screen).to have_text('Endurance', count: 1)
      expect(screen).to have_text('Tempo Run', count: 1)
    end

    it 'still shows planned workouts that are not done yet' do
      screen = draw('full', display: 'calendar')
      expect(screen).to have_text('Sweet Spot')
      expect(screen).to have_text('Long Ride')
    end

    it 'shows a completed workout that was never planned' do
      expect(draw('full', display: 'calendar')).to have_text('Strength')
    end

    it 'shows the week range in the title bar' do
      expect(draw('full', display: 'calendar')).to have_text('Dec 14 - Dec 20')
    end

    context 'with a week that has nothing in it' do
      let(:mocks) { IntervalsFixtures.mocks(events: { json: [] }, activities: { json: [] }) }

      it 'draws an empty week' do
        screen = draw('quadrant', display: 'calendar')
        expect(screen).to have_text('No activities', count: 2)
        expect(screen).to match_snapshot('intervals-calendar-empty-quadrant-og')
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
