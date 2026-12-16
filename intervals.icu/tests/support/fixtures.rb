# frozen_string_literal: true

require 'base64'
require 'time'

# Canned intervals.icu responses for the plugin's three polling urls (src/settings.yml).
# The clock is fixed to Wednesday 2026-12-16, so the calendar week is Mon Dec 14 to Sun Dec 20.
module IntervalsFixtures
  API = 'https://intervals.icu/api/v1/athlete'
  NOW = '2026-12-16T12:00:00Z'
  URLS = {
    events: "GET #{API}/*/eventsjson*",
    activities: "GET #{API}/*/activities*",
    wellness: "GET #{API}/*/wellness*"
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
      { 'id' => 105, 'start_date_local' => '2026-12-17T18:00:00', 'type' => 'Run', 'name' => 'Easy Run',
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

  # The answers for one run. Pass a different value under :events, :activities or :wellness to change one request.
  def mocks(overrides = {})
    { URLS[:events] => { json: events }, URLS[:activities] => { json: activities },
      URLS[:wellness] => { json: wellness } }.tap do |table|
      URLS.each { |key, url| table[url] = overrides[key] if overrides.key?(key) }
    end
  end
end
