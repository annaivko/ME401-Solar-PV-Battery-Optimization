% ME 401 | Engineering Systems and Applications
% Anna Ivko | Fall 2026

% Estimate hourly PV generation using solar geometry,
% incident radiation and temperature-dependent performance.

% AI documentation: ChatGPT assisted with equation selection,
% solar geometry, verification logic, and code organization.

% AI-assisted implementations were independently verified
% by the author through analytical calculations, numerical
% testing, and engineering consistency checks.

function pv = calculatePVPower(weather, ratedPower_kW, tilt_deg)

%% Input parameters

if nargin < 1
    weather = loadWeatherData();
end

if nargin < 2
    ratedPower_kW = 35;
end

if nargin < 3
    tilt_deg = 35;
end

validateattributes(ratedPower_kW, {'numeric'}, ...
    {'scalar','positive','finite'});

validateattributes(tilt_deg, {'numeric'}, ...
    {'scalar','>=',0,'<=',90,'finite'});

dt = weather.dt_h;

%% Model assumptions

pv.ratedPower_kW = ratedPower_kW;
pv.tilt_deg = tilt_deg;
pv.azimuth_deg = 180;
pv.albedo = 0.20;

pv.U0 = 25.0;
pv.U1 = 6.84;

pv.gamma = -0.004;
pv.referenceTemp_C = 25;
pv.referenceG_Wm2 = 1000;
pv.systemDerate = 0.90;

%% Solar geometry

% Approximate declination and equation of time.
t = weather.timeLocal;

dayNumber = day(t, 'dayofyear');
localHour = hour(t) + minute(t)/60;

B = 2*pi/365 .* ...
    (dayNumber - 1 + (localHour - 12)/24);

eqTime_min = 229.18 .* ...
    (0.000075 + 0.001868*cos(B) ...
    - 0.032077*sin(B) ...
    - 0.014615*cos(2*B) ...
    - 0.040849*sin(2*B));

declination = 0.006918 ...
    - 0.399912*cos(B) ...
    + 0.070257*sin(B) ...
    - 0.006758*cos(2*B) ...
    + 0.000907*sin(2*B) ...
    - 0.002697*cos(3*B) ...
    + 0.001480*sin(3*B);

timeOffset_min = eqTime_min ...
    + 4*weather.longitude ...
    - 60*weather.utcOffset_h;

solarTime_h = localHour + timeOffset_min/60;

hourAngle = deg2rad(15*(solarTime_h - 12));

latitude = deg2rad(weather.latitude);
beta = deg2rad(tilt_deg);

% Solar incidence angle for a south-facing array.
cosIncidence = ...
    sin(declination).*sin(latitude-beta) ...
    + cos(declination).*cos(latitude-beta) ...
    .*cos(hourAngle);

cosIncidence = max(0, min(1, cosIncidence));

% Use NSRDB zenith angle to exclude nighttime beam radiation.
daylight = weather.zenith_deg < 90;
cosIncidence(~daylight) = 0;

pv.incidence_deg = acosd(cosIncidence);

%% Plane-of-array irradiance

pv.beam_Wm2 = weather.DNI_Wm2 .* cosIncidence;

pv.diffuse_Wm2 = weather.DHI_Wm2 ...
    .* (1 + cos(beta))/2;

pv.reflected_Wm2 = pv.albedo .* weather.GHI_Wm2 ...
    .* (1 - cos(beta))/2;

pv.POA_Wm2 = pv.beam_Wm2 ...
    + pv.diffuse_Wm2 + pv.reflected_Wm2;

%% Module temperature

% Faiman empirical thermal model.
heatLossCoeff = pv.U0 ...
    + pv.U1 .* weather.windSpeed_ms;

pv.moduleTemp_C = weather.temperature_C ...
    + pv.POA_Wm2 ./ heatLossCoeff;

pv.temperatureFactor = 1 + pv.gamma .* ...
    (pv.moduleTemp_C - pv.referenceTemp_C);

pv.temperatureFactor = max(0, pv.temperatureFactor);

%% Electrical power

% Reference case without temperature correction.
pv.powerNoThermal_kW = ratedPower_kW ...
    .* (pv.POA_Wm2 / pv.referenceG_Wm2) ...
    .* pv.systemDerate;

pv.power_kW = pv.powerNoThermal_kW ...
    .* pv.temperatureFactor;

% Normalized output for subsequent array sizing.
pv.powerPerkW = pv.power_kW / ratedPower_kW;

%% Annual performance

pv.annualPOA_kWhm2 = sum(pv.POA_Wm2)*dt/1000;

pv.annualEnergy_kWh = sum(pv.power_kW)*dt;

pv.energyNoThermal_kWh = ...
    sum(pv.powerNoThermal_kW)*dt;

pv.thermalLoss_kWh = pv.energyNoThermal_kWh ...
    - pv.annualEnergy_kWh;

if pv.energyNoThermal_kWh > 0
    pv.thermalLoss_pct = 100 * pv.thermalLoss_kWh ...
        / pv.energyNoThermal_kWh;
else
    pv.thermalLoss_pct = 0;
end

pv.specificYield = ...
    pv.annualEnergy_kWh / ratedPower_kW;

pv.capacityFactor = pv.annualEnergy_kWh ...
    / (ratedPower_kW*weather.nHours*dt);

pv.peakPower_kW = max(pv.power_kW);

pv.maxModuleTemp_C = max(pv.moduleTemp_C);

%% Validation

assert(numel(pv.power_kW) == weather.nHours, ...
    'Incorrect PV profile length.');

assert(all(isfinite(pv.power_kW)), ...
    'Nonfinite PV power.');

assert(all(pv.power_kW >= 0), ...
    'Negative PV power.');

assert(all(pv.POA_Wm2 >= 0), ...
    'Negative incident irradiance.');

assert(all(pv.moduleTemp_C >= ...
    weather.temperature_C - 1e-9), ...
    'Invalid module temperature.');

assert(all(pv.power_kW(pv.POA_Wm2 == 0) == 0), ...
    'Generation without incident radiation.');

%% Summary

fprintf('\nPV System Performance\n\n');
fprintf('Rated capacity: %.2f kW\n', ratedPower_kW);
fprintf('Array tilt: %.1f deg\n', tilt_deg);
fprintf('Array orientation: South\n');
fprintf('Annual POA: %.2f kWh/m^2\n', pv.annualPOA_kWhm2);
fprintf('Annual generation: %.2f kWh\n', pv.annualEnergy_kWh);
fprintf('Generation without thermal correction: %.2f kWh\n', ...
    pv.energyNoThermal_kWh);
fprintf('Net thermal loss: %.2f kWh\n', pv.thermalLoss_kWh);
fprintf('Net thermal loss: %.2f%%\n', pv.thermalLoss_pct);
fprintf('Specific yield: %.2f kWh/kWp\n', pv.specificYield);
fprintf('Capacity factor: %.2f%%\n', pv.capacityFactor*100);
fprintf('Peak power: %.2f kW\n', pv.peakPower_kW);
fprintf('Maximum module temperature: %.2f C\n', ...
    pv.maxModuleTemp_C);
fprintf('PV validation: PASSED\n\n');

end