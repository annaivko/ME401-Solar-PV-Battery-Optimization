% ME 401 | Engineering Systems and Applications
% Anna Ivko | Fall 2026

% Generate an hourly residential demand profile for a
% hypothetical off-grid community near Kayenta, AZ.

% AI documentation: ChatGPT assisted with load profile formulation, 
% validation logic, and code organization.
% Demand parameters are illustrative engineering assumptions.

% AI-assisted implementations were independently verified
% by the author through analytical calculations, numerical
% testing, and engineering consistency checks.

function demand = generateDemand(weather, nHomes, dailyUse)

%% Input parameters

if nargin < 1
    weather = loadWeatherData();
end

if nargin < 2
    nHomes = 10;
end

if nargin < 3
    dailyUse = 18;
end

validateattributes(nHomes, {'numeric'}, ...
    {'scalar','integer','positive','finite'});

validateattributes(dailyUse, {'numeric'}, ...
    {'scalar','positive','finite'});

dt = weather.dt_h;
n = weather.nHours;

%% Annual energy target

demand.nHomes = nHomes;
demand.dailyUse_kWh = dailyUse;
demand.targetDaily_kWh = nHomes * dailyUse;

demand.targetAnnual_kWh = ...
    demand.targetDaily_kWh * n * dt / 24;

%% Daily residential load profile

t = weather.timeLocal;
hod = hour(t) + minute(t)/60;

baseLoad = 0.45 * ones(n,1);

morningLoad = 0.35 * ...
    exp(-0.5*((hod-7)/1.8).^2);

eveningLoad = 0.80 * ...
    exp(-0.5*((hod-19)/2.5).^2);

%% Temperature-dependent demand

% Assumed heating and cooling balance temperatures.
heatingBase_C = 18;
coolingBase_C = 24;

heatingDegree = max(0, ...
    heatingBase_C - weather.temperature_C);

coolingDegree = max(0, ...
    weather.temperature_C - coolingBase_C);

% Relative load coefficients (1/C).
heatingCoeff = 0.015;
coolingCoeff = 0.035;

heatingLoad = heatingCoeff * heatingDegree;
coolingLoad = coolingCoeff * coolingDegree;

%% Normalize load to annual energy target

loadShape = baseLoad + morningLoad + eveningLoad ...
    + heatingLoad + coolingLoad;

scale = demand.targetAnnual_kWh / ...
    (sum(loadShape) * dt);

demand.load_kW = scale * loadShape;
demand.timeLocal = t;

demand.baseLoad_kW = scale * baseLoad;
demand.morningLoad_kW = scale * morningLoad;
demand.eveningLoad_kW = scale * eveningLoad;
demand.heatingLoad_kW = scale * heatingLoad;
demand.coolingLoad_kW = scale * coolingLoad;

%% Demand statistics

demand.annualEnergy_kWh = sum(demand.load_kW) * dt;
demand.meanLoad_kW = mean(demand.load_kW);
demand.peakLoad_kW = max(demand.load_kW);
demand.minLoad_kW = min(demand.load_kW);

demand.loadFactor = ...
    demand.meanLoad_kW / demand.peakLoad_kW;

demand.heatingBase_C = heatingBase_C;
demand.coolingBase_C = coolingBase_C;
demand.heatingCoeff = heatingCoeff;
demand.coolingCoeff = coolingCoeff;

%% Validation

assert(numel(demand.load_kW) == n, ...
    'Incorrect demand profile length.');

assert(all(isfinite(demand.load_kW)), ...
    'Nonfinite demand values.');

assert(all(demand.load_kW >= 0), ...
    'Negative electricity demand.');

assert(abs(demand.annualEnergy_kWh ...
    - demand.targetAnnual_kWh) < 1e-6, ...
    'Annual demand does not match target.');

%% Summary

fprintf('\nCommunity Electricity Demand\n\n');
fprintf('Households: %d\n', nHomes);
fprintf('Daily consumption per home: %.2f kWh\n', dailyUse);
fprintf('Mean daily community demand: %.2f kWh\n', ...
    demand.targetDaily_kWh);
fprintf('Annual consumption: %.2f kWh\n', ...
    demand.annualEnergy_kWh);
fprintf('Mean load: %.2f kW\n', demand.meanLoad_kW);
fprintf('Peak load: %.2f kW\n', demand.peakLoad_kW);
fprintf('Minimum load: %.2f kW\n', demand.minLoad_kW);
fprintf('Load factor: %.2f%%\n', demand.loadFactor*100);
fprintf('Hourly observations: %d\n', n);
fprintf('Demand validation: PASSED\n\n');

end