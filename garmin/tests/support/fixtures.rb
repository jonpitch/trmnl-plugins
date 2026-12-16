# frozen_string_literal: true

require 'time'

# Canned Garmin Connect responses for the plugin's transform (src/transform.js).
# Everything is derived from the day index, so the same call always gives the same data.
module GarminFixtures
  BASE = 'https://personal.connectapi.garmin.com'
  # The transform asks for the 28 days up to "yesterday" relative to this clock.
  NOW = '2026-12-16T12:00:00Z'
  DAYS = 28

  module_function

  def dates
    last = Time.iso8601(NOW).utc.to_date - 1
    (0...DAYS).map { |i| (last - (DAYS - 1 - i)).iso8601 }
  end

  # a steady wobble between low and high, never random
  def wave(index, low, high, period = 7)
    (low + (high - low) * (0.5 + 0.5 * Math.sin(index * 2 * Math::PI / period))).round
  end

  def sleep_days
    dates.each_with_index.map do |date, i|
      total = wave(i, 6 * 3600 + 1800, 8 * 3600 + 1200)
      start = Time.iso8601("#{date}T22:40:00Z").to_i * 1000 - 86_400_000
      {
        'calendarDate' => date,
        'sleepTimeSeconds' => total,
        'sleepStartTimestampLocal' => start,
        'sleepEndTimestampLocal' => start + (total + 1200) * 1000,
        'deepSleepSeconds' => (total * 0.23).round,
        'lightSleepSeconds' => (total * 0.41).round,
        'remSleepSeconds' => (total * 0.36).round,
        'awakeSleepSeconds' => 1200,
        'avgSleepStress' => wave(i, 14, 24),
        'avgHeartRate' => wave(i, 48, 56),
        'averageSpO2Value' => wave(i, 94, 97),
        'averageRespirationValue' => wave(i, 13, 16),
        'sleepScores' => { 'overall' => { 'value' => wave(i, 68, 92) } },
        'sleepNeed' => { 'actual' => 470 }
      }
    end
  end

  def hrv_days
    dates.each_with_index.map do |date, i|
      {
        'calendarDate' => date,
        'weeklyAvg' => wave(i, 62, 70, 14),
        'lastNightAvg' => wave(i, 52, 78),
        'lastNight5MinHigh' => wave(i, 90, 130),
        'baseline' => { 'balancedLow' => 58, 'balancedUpper' => 76 }
      }
    end
  end

  def summary_days
    dates.each_with_index.map do |date, i|
      {
        'calendarDate' => date,
        'heartRate' => { 'restingValue' => wave(i, 52, 58) },
        'stress' => {
          'avgLevel' => wave(i, 22, 48), 'maxLevel' => wave(i, 80, 98),
          'restDurationInMillis' => 9 * 3_600_000, 'lowStressDurationInMillis' => 5 * 3_600_000,
          'mediumStressDurationInMillis' => 3 * 3_600_000 + 20 * 60_000,
          'highStressDurationInMillis' => 40 * 60_000
        },
        'bodyBattery' => {
          'minValue' => wave(i, 12, 30), 'maxValue' => wave(i, 78, 100),
          'chargedValue' => wave(i, 55, 80), 'drainedValue' => wave(i, 60, 85)
        },
        'respiration' => { 'avgValue' => wave(i, 13, 16) }
      }
    end
  end

  # The answers for one run. Pass a different value under any key to change that one request, e.g.
  #   GarminFixtures.mocks(sleep: { status: 500 })
  def mocks(overrides = {})
    {
      "POST #{BASE}/personalapitoken-service/*" => { body: 'test-token' },
      "GET #{BASE}/sleep-service/*" => { json: sleep_days },
      "GET #{BASE}/hrv-service/*" => { json: { 'hrvSummaries' => hrv_days } },
      "GET #{BASE}/usersummary-service/*" => { json: { 'data' => summary_days } }
    }.tap do |table|
      { token: "POST #{BASE}/personalapitoken-service/*", sleep: "GET #{BASE}/sleep-service/*",
        hrv: "GET #{BASE}/hrv-service/*", summaries: "GET #{BASE}/usersummary-service/*" }.each do |key, url|
        table[url] = overrides[key] if overrides.key?(key)
      end
    end
  end
end
