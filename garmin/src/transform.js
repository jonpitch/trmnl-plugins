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
  const startDate = new Date(new Date().getTime() - 28 * 86400000).toISOString().slice(0, 10);
  const endDate = new Date(new Date().getTime() - 1 * 86400000).toISOString().slice(0, 10);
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
  const sleepResult = sleepData.map(s => ({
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
  const hrvResult = hrvData.hrvSummaries.map(h => ({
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
  const summaryResult = summaryData.data.map(s => ({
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