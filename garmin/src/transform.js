const garminBaseUrl = 'https://personal.connectapi.garmin.com';
const tokenUrl = `${garminBaseUrl}/personalapitoken-service/personal-api/personal-api-key/token`;

async function fetchAll(input) {
  // get token
  const apiKey = input.trmnl.plugin_settings.custom_fields_values.garmin_personal_api_key;
  const tokenRequest = await fetch(tokenUrl, {
    method: 'POST',
    headers: {
      Authorization: `ApiKey ${apiKey}`
    }
  });

  if (!tokenRequest.ok) {
    return { api_error: 'token request failed' };
  }

  const token = await tokenRequest.text();

  // Dates are the user's local calendar days. Garmin dates sleep and HRV by the day you wake up, so both are
  // requested through today. Whatever is not complete yet is dropped below, which makes the screen fall back
  // to the previous day until Garmin has synced.
  //   fallback: sleep and HRV through today (once synced), everything else through yesterday
  //   live:     everything through today, including today's partial stress and body battery
  const live = input.trmnl.plugin_settings.custom_fields_values.data_freshness === 'live';
  const offsetSeconds = Number(input.trmnl.user && input.trmnl.user.utc_offset) || 0;
  const localDay = shiftDays =>
    new Date(Date.now() + offsetSeconds * 1000 + shiftDays * 86400000).toISOString().slice(0, 10);
  const today = localDay(0);
  const startDate = localDay(-28);
  const endDate = today;
  const isPresent = v => v !== undefined && v !== null;
  // today's entry only counts once it has its key value; earlier days are kept as they are
  const settled = (rows, hasValue) => rows.filter(r => r.calendarDate !== today || hasValue(r));
  const garminHeaders = {
    Authorization: `Bearer ${token}`,
    Accept: 'application/json'
  };

  // helper to only keep what we need from responses
  const pick = (obj, keys) =>
    Object.fromEntries(
      keys.filter(k => obj && obj[k] !== undefined).map(k => [k, obj[k]])
    );
  
  // fetch sleep data
  const sleepUrl = `${garminBaseUrl}/sleep-service/sleep/dailySleepSummariesByDate?startDate=${startDate}&endDate=${endDate}`;
  const sleepSummariesRequest = await fetch(sleepUrl, {
    method: 'GET',
    headers: garminHeaders,
  });

  if (!sleepSummariesRequest.ok) {
    return { api_error: 'sleep request failed' };
  }

  const sleepData = await sleepSummariesRequest.json();
  const sleepResult = settled(sleepData, s => isPresent(s.sleepScores && s.sleepScores.overall && s.sleepScores.overall.value)).map(s => ({
    ...pick(s, [
      'calendarDate',
      'sleepTimeSeconds',
      'sleepStartTimestampLocal',
      'sleepEndTimestampLocal',
      'deepSleepSeconds',
      'lightSleepSeconds',
      'remSleepSeconds',
      'awakeSleepSeconds',
      'avgSleepStress',
      'avgHeartRate',
      'averageSpO2Value',
      'averageRespirationValue',
    ]),
    sleepScores: { overall: pick(s.sleepScores && s.sleepScores.overall, ['value']) },
    sleepNeed: pick(s.sleepNeed, ['actual']),
  }));

  // fetch hrv data
  const hrvUrl = `${garminBaseUrl}/hrv-service/hrv/daily/${startDate}/${endDate}`;
  const hrvRequest = await fetch(hrvUrl, {
    method: 'GET',
    headers: garminHeaders,
  });

  if (!hrvRequest.ok) {
    return { api_error: 'hrv request failed' };
  }

  const hrvData = await hrvRequest.json();
  const hrvResult = settled(hrvData.hrvSummaries, h => isPresent(h.lastNightAvg)).map(h => ({
    ...pick(h, ['calendarDate', 'weeklyAvg', 'lastNightAvg', 'lastNight5MinHigh']),
    baseline: pick(h.baseline, ['balancedLow', 'balancedUpper']),
  }));

  // fetch daily summary data
  const summaryUrl = `${garminBaseUrl}/usersummary-service/v2/dailysummaries?startDate=${startDate}&endDate=${endDate}`;
  const summaryRequest = await fetch(summaryUrl, {
    method: 'GET',
    headers: garminHeaders,
  });

  if (!summaryRequest.ok) {
    return { api_error: 'daily summary request failed' };
  }

  const summaryData = await summaryRequest.json();
  const summaryRows = live
    ? settled(summaryData.data, s => isPresent(s.stress && s.stress.avgLevel))
    : summaryData.data.filter(s => s.calendarDate < today);
  const summaryResult = summaryRows.map(s => ({
    calendarDate: s.calendarDate,
    restingHeartRate: pick(s.heartRate, ['restingValue']),
    stress: pick(s.stress, [
      'avgLevel',
      'maxLevel',
      'restDurationInMillis',
      'lowStressDurationInMillis',
      'mediumStressDurationInMillis',
      'highStressDurationInMillis',
    ]),
    bodyBattery: pick(s.bodyBattery, [
      'minValue',
      'maxValue',
      'chargedValue',
      'drainedValue',
    ]),
    respiration: pick(s.respiration, ['avgValue', 'averageValue']),
  }));

  return {
    sleep: sleepResult,
    hrv: hrvResult,
    summaries: summaryResult,
  };
}

async function run(input) {
  try {
    return await fetchAll(input);
  } catch (e) {
    return { api_error: String(e) };
  }
}