# frozen_string_literal: true

require 'base64'
require 'time'

# Canned intervals.icu responses for the plugin's three polling urls (src/settings.yml).
# The clock is fixed to Wednesday 2026-12-16, so the calendar shows Tue Dec 15 (yesterday), Wed Dec 16 and Thu Dec 17. The rest of the week is there to prove it is left out.
module IntervalsFixtures
  API = 'https://intervals.icu/api/v1/athlete'
  NOW = '2026-12-16T12:00:00Z'
  URLS = {
    # events and activities are asked for yesterday through tomorrow, so a wrong date range has no mock and fails
    events: "GET #{API}/*/eventsjson?oldest=2026-12-15&newest=2026-12-17&*",
    activities: "GET #{API}/*/activities?oldest=2026-12-15&newest=2026-12-17&*",
    wellness: "GET #{API}/*/wellness*",
    # asked for by transform.js, not polled
    weather: "GET #{API}/*/weather-forecast"
  }.freeze

  module_function

  def varint(number)
    bytes = []
    loop do
      byte = number & 0x7f
      number >>= 7
      bytes << (number.zero? ? byte : byte | 0x80)
      break if number.zero?
    end
    bytes
  end

  # What a completed activity's skyline_chart_bytes holds: a base64 protobuf with packed lists of
  # bar widths (field 2), intensities in % (field 3) and zones (field 4).
  def skyline(widths, intensities, zones)
    pack = ->(field, list) { [(field << 3) | 2, *varint(list.sum { |n| varint(n).size }), *list.flat_map { varint(it) }] }
    Base64.urlsafe_encode64(pack.(2, widths).pack('C*') + pack.(3, intensities).pack('C*') + pack.(4, zones).pack('C*'))
  end

  def steady(minutes, percent) = { 'duration' => minutes * 60, 'power' => { 'value' => percent, 'units' => '%ftp' } }

  def events
    [
      { 'id' => 101, 'start_date_local' => '2026-12-14T07:00:00', 'type' => 'Ride', 'name' => 'Endurance',
        'moving_time' => 5400, 'workout_doc' => { 'steps' => [steady(10, 50), steady(70, 65), steady(10, 50)] } },
      { 'id' => 102, 'start_date_local' => '2026-12-15T06:30:00', 'type' => 'Run', 'name' => 'Tempo Run',
        'moving_time' => 3300,
        'workout_doc' => { 'steps' => [steady(10, 60), { 'reps' => 5, 'steps' => [steady(3, 110), steady(2, 55)] },
                                       steady(10, 60)] } },
      { 'id' => 103, 'start_date_local' => '2026-12-16T17:30:00', 'type' => 'Swim', 'name' => 'Technique',
        'moving_time' => 2700, 'workout_doc' => { 'steps' => [steady(10, 55), steady(25, 75), steady(10, 55)] } },
      { 'id' => 104, 'start_date_local' => '2026-12-17T06:00:00', 'type' => 'Ride', 'name' => 'Sweet Spot',
        'moving_time' => 4500,
        'workout_doc' => { 'steps' => [steady(10, 55), { 'reps' => 3, 'steps' => [steady(12, 90), steady(4, 50)] },
                                       steady(10, 50)] } },
      { 'id' => 105, 'start_date_local' => '2026-12-17T18:00:00', 'type' => 'Run', 'name' => 'Easy Run with strides and hill sprints',
        'moving_time' => 2700, 'workout_doc' => { 'steps' => [steady(45, 62)] } },
      { 'id' => 106, 'start_date_local' => '2026-12-19T08:00:00', 'type' => 'Ride', 'name' => 'Long Ride',
        'moving_time' => 10_800, 'workout_doc' => { 'steps' => [steady(180, 65)] } }
    ]
  end

  # Monday's ride and Tuesday's run are done, so they are paired with their planned events (paired_event_id).
  # Wednesday's strength session was never planned.
  def activities
    [
      { 'start_date_local' => '2026-12-14T07:02:00', 'type' => 'Ride', 'name' => 'Endurance', 'elapsed_time' => 5520,
        'paired_event_id' => 101, 'skyline_chart_bytes' => skyline([10, 70, 10], [50, 66, 48], [1, 2, 1]) },
      { 'start_date_local' => '2026-12-15T06:31:00', 'type' => 'Run', 'name' => 'Tempo Run',
        'elapsed_time' => 3390, 'paired_event_id' => 102,
        'skyline_chart_bytes' => skyline([10, 3, 2, 3, 2, 3, 2, 10], [60, 112, 55, 108, 52, 110, 54, 58],
                                         [2, 5, 1, 5, 1, 5, 1, 2]) },
      { 'start_date_local' => '2026-12-16T06:15:00', 'type' => 'WeightTraining', 'name' => 'Strength',
        'elapsed_time' => 3000, 'skyline_chart_bytes' => skyline([5, 40, 5], [40, 70, 35], [1, 3, 1]) }
    ]
  end

  # 60 days of fitness (ctl) and fatigue (atl); form is the difference. Climbs, then a recovery dip.
  def wellness
    end_date = Time.iso8601(NOW).utc.to_date
    (0...60).map do |i|
      day = end_date - (59 - i)
      { 'id' => day.iso8601, 'ctl' => (48 + i * 0.3 + Math.sin(i / 3.0)).round(2),
        'atl' => (50 + i * 0.25 + 9 * Math.sin(i / 2.2)).round(2) }
    end
  end

  # What the forecast endpoint answers: two weeks of daily detail and a long hourly list, as the real one does.
  # Only the first days matter to the plugin: Wed Dec 16 (cloud), Thu Dec 17 (snow), then Fri Dec 18 (rain)
  # which is outside the three days the calendar shows.
  def weather_forecast
    start = Date.iso8601('2026-12-16')
    looks = [['04d', 'overcast clouds', -2.28, 3.38], ['13d', 'light snow', -4.49, 4.21], ['10d', 'light rain', 1.5, 7.9]]
    daily = (0...14).map do |i|
      icon, description, low, high = looks[i] || ['01d', 'sky is clear', -1.0 + i * 0.1, 5.0 + i * 0.1]
      { 'id' => (start + i).iso8601, 'pressure' => 1017, 'humidity' => 68, 'dew_point' => -1.95, 'clouds' => 9,
        'wind_speed' => 4.18, 'wind_deg' => 271, 'wind_gust' => 8.61, 'rain' => 0, 'snow' => 0.15,
        'weather' => [{ 'id' => 600, 'main' => nil, 'description' => description, 'icon' => icon }],
        'sunrise' => '07:18', 'sunset' => '16:38', 'moon_phase' => 0,
        'temp' => { 'day' => 1.67, 'night' => -0.42, 'eve' => 2.55, 'morn' => -4.04, 'min' => low, 'max' => high },
        'feels_like' => { 'day' => -0.33, 'night' => -4.34, 'eve' => -0.4, 'morn' => -6.52 } }
    end
    hourly = (0...40).map do |i|
      { 'id' => "2026-12-16 #{format('%02d', (i * 3) % 24)}:00", 'pressure' => 1027, 'humidity' => 67, 'clouds' => 0,
        'weather' => [{ 'id' => 800, 'main' => nil, 'description' => 'clear sky', 'icon' => '01d' }],
        'temp' => 1.69, 'feels_like' => 1.69, 'mins' => 180 }
    end
    { 'forecasts' => [{ 'id' => 1, 'provider' => 'OPEN_WEATHER', 'location' => 'Malvern,Pennsylvania,US',
                        'label' => 'Malvern', 'lat' => 40.03622, 'lon' => -75.51381, 'error' => nil,
                        'daily' => daily, 'hourly' => hourly }] }
  end

  # The answers for one run. Pass a different value under :events, :activities, :wellness or :weather
  # to change one request.
  def mocks(overrides = {})
    { URLS[:events] => { json: events }, URLS[:activities] => { json: activities },
      URLS[:wellness] => { json: wellness }, URLS[:weather] => { json: weather_forecast } }.tap do |table|
      URLS.each { |key, url| table[url] = overrides[key] if overrides.key?(key) }
    end
  end
end
