% ME 401 | Engineering Systems and Applications
% Anna Ivko | Fall 2026

% Simulate hourly battery dispatch and electrical energy balances
% for an off-grid photovoltaic system.

% AI documentation: ChatGPT assisted with battery dispatch logic,
% verifying energy balance equations, and organization.

% AI-assisted implementations were independently verified
% by the author through analytical calculations, numerical
% testing, and engineering consistency checks.

function storage = simulatePVStorage(weather, demand, pv, battery_kWh, p, verbose)

%% Input parameters

if nargin < 1
    weather = loadWeatherData();
end

if nargin < 2
    demand = generateDemand(weather);
end

if nargin < 3
    pv = calculatePVPower(weather, 35, 35);
end

if nargin < 4
    battery_kWh = 120;
end

if nargin < 5 || isempty(p)
    p.etaCharge = 0.95;
    p.etaDischarge = 0.95;
    p.socMin = 0.10;
    p.socMax = 0.90;
    p.socInitial = 0.50;
    p.powerRatio = 0.50;
end

if nargin < 6
    verbose = true;
end

validateattributes(battery_kWh, {'numeric'}, ...
    {'scalar','positive','finite'});

assert(p.etaCharge > 0 && p.etaCharge <= 1);
assert(p.etaDischarge > 0 && p.etaDischarge <= 1);
assert(p.socMin >= 0 && p.socMax <= 1);
assert(p.socMin < p.socMax);
assert(p.socInitial >= p.socMin);
assert(p.socInitial <= p.socMax);
assert(p.powerRatio > 0);

n = weather.nHours;
dt = weather.dt_h;

%% Battery operating limits

storage.capacity_kWh = battery_kWh;
storage.parameters = p;

storage.roundTripEfficiency = ...
    p.etaCharge * p.etaDischarge;

minEnergy = p.socMin * battery_kWh;
maxEnergy = p.socMax * battery_kWh;

storage.usableCapacity_kWh = maxEnergy - minEnergy;

storage.maxPower_kW = p.powerRatio * battery_kWh;
powerLimit = storage.maxPower_kW * dt;

%% Hourly energy inputs

generation = pv.power_kW(:) * dt;
loadEnergy = demand.load_kW(:) * dt;

assert(numel(generation) == n);
assert(numel(loadEnergy) == n);
assert(all(isfinite(generation) & generation >= 0));
assert(all(isfinite(loadEnergy) & loadEnergy >= 0));
assert(sum(loadEnergy) > 0);

%% Initialize arrays

storedEnergy = zeros(n+1,1);
storedEnergy(1) = p.socInitial * battery_kWh;

directPV = zeros(n,1);
charged = zeros(n,1);
discharged = zeros(n,1);
curtailed = zeros(n,1);
unmet = zeros(n,1);

chargeLoss = zeros(n,1);
dischargeLoss = zeros(n,1);

%% Hourly battery dispatch

for k = 1:n

    directPV(k) = min(generation(k), loadEnergy(k));
    netEnergy = generation(k) - loadEnergy(k);

    if netEnergy >= 0

        % Charge using surplus PV generation.
        availableRoom = max(0, ...
            (maxEnergy - storedEnergy(k))/p.etaCharge);

        charged(k) = min([netEnergy, ...
            powerLimit, availableRoom]);

        storedEnergy(k+1) = storedEnergy(k) ...
            + p.etaCharge * charged(k);

        curtailed(k) = netEnergy - charged(k);

        chargeLoss(k) = ...
            charged(k) * (1 - p.etaCharge);

    else

        % Discharge to meet the remaining demand.
        deficit = -netEnergy;

        availableEnergy = max(0, ...
            (storedEnergy(k) - minEnergy) ...
            * p.etaDischarge);

        discharged(k) = min([deficit, ...
            powerLimit, availableEnergy]);

        storedEnergy(k+1) = storedEnergy(k) ...
            - discharged(k)/p.etaDischarge;

        unmet(k) = deficit - discharged(k);

        dischargeLoss(k) = discharged(k) ...
            * (1/p.etaDischarge - 1);

    end

end

%% Store hourly results

storage.timeLocal = weather.timeLocal;

storage.generation_kWh = generation;
storage.demand_kWh = loadEnergy;
storage.directPV_kWh = directPV;

storage.charged_kWh = charged;
storage.discharged_kWh = discharged;
storage.curtailed_kWh = curtailed;
storage.unmet_kWh = unmet;

storage.served_kWh = loadEnergy - unmet;

storage.storedEnergy_kWh = storedEnergy;
storage.SOC = storedEnergy / battery_kWh;

storage.chargeLoss_kWh = chargeLoss;
storage.dischargeLoss_kWh = dischargeLoss;
storage.batteryLoss_kWh = chargeLoss + dischargeLoss;

%% Annual energy balance

storage.annualGeneration_kWh = sum(generation);
storage.annualDemand_kWh = sum(loadEnergy);

storage.annualDirectPV_kWh = sum(directPV);
storage.annualCharged_kWh = sum(charged);
storage.annualDischarged_kWh = sum(discharged);

storage.annualServed_kWh = sum(storage.served_kWh);
storage.annualUnmet_kWh = sum(unmet);
storage.annualCurtailed_kWh = sum(curtailed);

storage.annualBatteryLoss_kWh = ...
    sum(storage.batteryLoss_kWh);

storage.energyServed_pct = 100 * ...
    storage.annualServed_kWh/storage.annualDemand_kWh;

if storage.annualGeneration_kWh > 0
    storage.curtailment_pct = 100 * ...
        storage.annualCurtailed_kWh ...
        / storage.annualGeneration_kWh;
else
    storage.curtailment_pct = 0;
end

storage.deltaStoredEnergy_kWh = ...
    storedEnergy(end) - storedEnergy(1);

storage.initialSOC = storage.SOC(1);
storage.finalSOC = storage.SOC(end);
storage.minSOC = min(storage.SOC);
storage.maxSOC = max(storage.SOC);

%% Reliability metrics

shortage = unmet > 1e-8;

storage.hoursUnmet = sum(shortage)*dt;

storage.hourlyReliability_pct = ...
    100 * (1 - sum(shortage)/n);

% Identify consecutive periods of unmet demand.
transitions = diff([false; shortage; false]);

startIndex = find(transitions == 1);
endIndex = find(transitions == -1);

storage.shortageEvents = numel(startIndex);

if isempty(startIndex)
    storage.longestShortage_h = 0;
else
    storage.longestShortage_h = ...
        max(endIndex - startIndex)*dt;
end

%% Battery utilization

storage.equivalentFullCycles = ...
    sum(discharged)/(p.etaDischarge*battery_kWh);

storage.peakCharge_kW = max(charged)/dt;
storage.peakDischarge_kW = max(discharged)/dt;

%% Energy balance verification

% Electrical bus balance.
busResidual = generation + discharged ...
    - storage.served_kWh - charged - curtailed;

% Battery stored-energy balance.
batteryResidual = diff(storedEnergy) ...
    - p.etaCharge*charged ...
    + discharged/p.etaDischarge;

% Annual system balance, including battery losses
% and change in stored energy.
annualResidual = storage.annualGeneration_kWh ...
    - storage.annualServed_kWh ...
    - storage.annualCurtailed_kWh ...
    - storage.annualBatteryLoss_kWh ...
    - storage.deltaStoredEnergy_kWh;

storage.maxBusResidual_kWh = max(abs(busResidual));

storage.maxBatteryResidual_kWh = ...
    max(abs(batteryResidual));

storage.annualResidual_kWh = annualResidual;

%% Validation

tol = 1e-7;

assert(all(storage.SOC >= p.socMin - tol), ...
    'Minimum SOC violated.');

assert(all(storage.SOC <= p.socMax + tol), ...
    'Maximum SOC violated.');

assert(all(charged <= powerLimit + tol), ...
    'Charging power limit exceeded.');

assert(all(discharged <= powerLimit + tol), ...
    'Discharging power limit exceeded.');

assert(all(charged .* discharged <= tol), ...
    'Simultaneous charging and discharging.');

assert(all(unmet >= -tol & unmet <= loadEnergy + tol), ...
    'Invalid unmet demand.');

assert(all(curtailed >= -tol), ...
    'Negative curtailed energy.');

assert(storage.maxBusResidual_kWh < tol, ...
    'Electrical bus energy imbalance.');

assert(storage.maxBatteryResidual_kWh < tol, ...
    'Battery energy imbalance.');

assert(abs(annualResidual) < 1e-6, ...
    'Annual system energy imbalance.');

assert(storage.energyServed_pct >= -tol ...
    && storage.energyServed_pct <= 100 + tol);

%% Summary

if verbose

    fprintf('\nPV and Battery System Performance\n\n');

    fprintf('PV capacity: %.2f kW\n', pv.ratedPower_kW);
    fprintf('Nominal battery capacity: %.2f kWh\n', battery_kWh);
    fprintf('Usable battery capacity: %.2f kWh\n', ...
        storage.usableCapacity_kWh);
    fprintf('Round-trip efficiency: %.2f%%\n', ...
        storage.roundTripEfficiency*100);

    fprintf('\nAnnual Energy Balance\n\n');

    fprintf('PV generation: %.2f kWh\n', ...
        storage.annualGeneration_kWh);
    fprintf('Community demand: %.2f kWh\n', ...
        storage.annualDemand_kWh);
    fprintf('Direct PV supply: %.2f kWh\n', ...
        storage.annualDirectPV_kWh);
    fprintf('Battery charging energy: %.2f kWh\n', ...
        storage.annualCharged_kWh);
    fprintf('Battery discharge energy: %.2f kWh\n', ...
        storage.annualDischarged_kWh);
    fprintf('Served demand: %.2f kWh\n', ...
        storage.annualServed_kWh);
    fprintf('Unmet demand: %.2f kWh\n', ...
        storage.annualUnmet_kWh);
    fprintf('Curtailed energy: %.2f kWh\n', ...
        storage.annualCurtailed_kWh);
    fprintf('Battery losses: %.2f kWh\n', ...
        storage.annualBatteryLoss_kWh);
    fprintf('Change in stored energy: %.2f kWh\n', ...
        storage.deltaStoredEnergy_kWh);

    fprintf('\nReliability and Battery Utilization\n\n');

    fprintf('Energy served: %.4f%%\n', ...
        storage.energyServed_pct);
    fprintf('Hourly reliability: %.4f%%\n', ...
        storage.hourlyReliability_pct);
    fprintf('Hours with unmet demand: %.0f h\n', ...
        storage.hoursUnmet);
    fprintf('Shortage events: %d\n', ...
        storage.shortageEvents);
    fprintf('Longest shortage: %.0f h\n', ...
        storage.longestShortage_h);
    fprintf('PV curtailment: %.2f%%\n', ...
        storage.curtailment_pct);
    fprintf('Initial SOC: %.2f%%\n', storage.initialSOC*100);
    fprintf('Final SOC: %.2f%%\n', storage.finalSOC*100);
    fprintf('Minimum SOC: %.2f%%\n', storage.minSOC*100);
    fprintf('Maximum SOC: %.2f%%\n', storage.maxSOC*100);
    fprintf('Peak charging power: %.2f kW\n', ...
        storage.peakCharge_kW);
    fprintf('Peak discharging power: %.2f kW\n', ...
        storage.peakDischarge_kW);
    fprintf('Equivalent full cycles: %.2f\n', ...
        storage.equivalentFullCycles);

    fprintf('\nEnergy Balance Verification\n\n');

    fprintf('Maximum bus residual: %.3e kWh\n', ...
        storage.maxBusResidual_kWh);
    fprintf('Maximum battery residual: %.3e kWh\n', ...
        storage.maxBatteryResidual_kWh);
    fprintf('Annual system residual: %.3e kWh\n', ...
        storage.annualResidual_kWh);

    fprintf('Storage validation: PASSED\n\n');

end

end