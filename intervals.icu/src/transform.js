// Serverless: runs after the polling urls have been fetched. It adds `weather`, a short list with one entry per
// day: { date, icon, min, max }. The weather forecast response is far too large to poll (it carries two weeks of
// daily and hourly detail), so it is fetched here and cut down to the few values the calendar shows.
//
// A transform's output replaces the data, so everything that was polled (IDX_0, IDX_1, IDX_2) is passed through.

const BASE_URL = 'https://intervals.icu/api/v1/athlete';

// the calendar shows yesterday, today and tomorrow; a forecast starts today
const DAY_MS = 86400000;
const localDay = (offsetSeconds, shiftDays) =>
  new Date(Date.now() + offsetSeconds * 1000 + shiftDays * DAY_MS).toISOString().slice(0, 10);

async function fetchWeather(trmnl) {
  const settings = trmnl.plugin_settings.custom_fields_values;
  const athleteId = settings.intervals_athlete_id;
  const apiKey = settings.intervals_api_key;
  const offset = Number(trmnl.user && trmnl.user.utc_offset) || 0;
  const wanted = [-1, 0, 1].map(shift => localDay(offset, shift));

  const response = await fetch(`${BASE_URL}/${athleteId}/weather-forecast`, {
    method: 'GET',
    headers: {
      Authorization: `Basic ${Buffer.from(`API_KEY:${apiKey}`).toString('base64')}`,
      Accept: 'application/json'
    },
    signal: AbortSignal.timeout(4000)
  });
  if (!response.ok) return [];

  const body = await response.json();
  const forecast = (body.forecasts || []).find(f => f && !f.error && Array.isArray(f.daily));
  if (!forecast) return [];

  return forecast.daily
    .filter(day => wanted.includes(day.id) && day.temp && day.weather && day.weather[0])
    .map(day => ({
      date: day.id,
      icon: day.weather[0].icon,
      min: Math.round(day.temp.min),
      max: Math.round(day.temp.max)
    }));
}

async function run(input) {
  const { trmnl, ...polled } = input;
  let weather = [];
  try {
    weather = await fetchWeather(trmnl);
  } catch (e) {
    // no weather is fine: the calendar simply leaves it out
  }
  return { ...polled, weather };
}
