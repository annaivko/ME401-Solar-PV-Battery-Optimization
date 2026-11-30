% ME 401 | Engineering Systems and Applications
% Anna Ivko | Fall 2026

% Verify computational models against analytical solutions,
% limiting cases, and independent energy balance calculations.

% AI documentation: ChatGPT assisted with verification
% methodology and test-case development.

% AI-assisted implementations were independently verified
% by the author through analytical calculations, numerical
% testing, and engineering consistency checks.

function verification = validateModel(weather, demand, ~, sens, optExpanded, optRefined)

%% Verification tolerances

tol = 1e-6;

Test = strings(0,1);
Expected = zeros(0,1);
Calculated = zeros(0,1);
Tolerance = zeros(0,1);

%% Weather data

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Annual weather observations", ...
    8760, weather.nHours, 0);

annualGHI = sum(weather.GHI_Wm2) ...
    * weather.dt_h/1000;

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Annual horizontal irradiation", ...
    2022.12, annualGHI, 0.01);

timeOffset = hours(weather.timeLocal ...
    - weather.timeUTC);

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Local time offset error", ...
    0, max(abs(timeOffset + 7)), tol);

%% Electricity demand

expectedDemand = 10*18*365;

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Annual community demand (kWh)", ...
    expectedDemand, demand.annualEnergy_kWh, tol);

expectedMeanLoad = expectedDemand/8760;

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Mean community load (kW)", ...
    expectedMeanLoad, demand.meanLoad_kW, tol);

componentSum = demand.baseLoad_kW ...
    + demand.morningLoad_kW ...
    + demand.eveningLoad_kW ...
    + demand.heatingLoad_kW ...
    + demand.coolingLoad_kW;

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Demand component balance", ...
    0, max(abs(componentSum-demand.load_kW)), tol);

%% PV thermal and electrical calculations

% Analytical test conditions:
% POA irradiance = 1000 W/m^2
% Ambient temperature = 30 C
% Wind speed = 2 m/s

testWeather = weather;

testWeather.nHours = 1;
testWeather.dt_h = 1;

testWeather.timeLocal = ...
    datetime(2025,6,21,12,0,0);

testWeather.temperature_C = 30;
testWeather.windSpeed_ms = 2;

testWeather.GHI_Wm2 = 1000;
testWeather.DNI_Wm2 = 0;
testWeather.DHI_Wm2 = 1000;
testWeather.zenith_deg = 15;

% A horizontal array receiving only diffuse radiation
% has POA irradiance equal to the specified DHI.

pvTest = calculatePVPower(testWeather,35,0);

expectedPOA = 1000;

expectedTemperature = ...
    30 + 1000/(25 + 6.84*2);

expectedPower = ...
    35*0.90*(1-0.004*(expectedTemperature-25));

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Horizontal diffuse irradiance (W/m2)", ...
    expectedPOA, pvTest.POA_Wm2, tol);

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Faiman module temperature (C)", ...
    expectedTemperature, pvTest.moduleTemp_C, tol);

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Temperature-corrected PV power (kW)", ...
    expectedPower, pvTest.power_kW, tol);

%% Nighttime PV generation

nightWeather = testWeather;

nightWeather.GHI_Wm2 = 0;
nightWeather.DNI_Wm2 = 0;
nightWeather.DHI_Wm2 = 0;
nightWeather.zenith_deg = 120;

nightPV = calculatePVPower(nightWeather,35,0);

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Zero-irradiance PV generation", ...
    0, nightPV.power_kW, tol);

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Zero-irradiance module temperature", ...
    nightWeather.temperature_C, ...
    nightPV.moduleTemp_C, tol);

%% Battery test parameters

p.etaCharge = 0.95;
p.etaDischarge = 0.95;
p.socMin = 0.10;
p.socMax = 0.90;
p.socInitial = 0.50;
p.powerRatio = 0.50;

capacity = 120;

%% Battery charging

r = batteryTest(25,10,capacity,p);

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Charging: final stored energy (kWh)", ...
    74.25, r.storedEnergy_kWh(end), tol);

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Charging: energy loss (kWh)", ...
    0.75, r.annualBatteryLoss_kWh, tol);

%% Battery discharging

r = batteryTest(0,10,capacity,p);

expectedStored = 60-10/0.95;

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Discharging: final stored energy (kWh)", ...
    expectedStored, r.storedEnergy_kWh(end), tol);

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Discharging: energy loss (kWh)", ...
    10/0.95-10, r.annualBatteryLoss_kWh, tol);

%% Maximum SOC

pCase = p;
pCase.socInitial = 0.90;

r = batteryTest(25,10,capacity,pCase);

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Full battery: curtailed energy (kWh)", ...
    15, r.annualCurtailed_kWh, tol);

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Full battery: final SOC", ...
    0.90, r.finalSOC, tol);

%% Minimum SOC

pCase = p;
pCase.socInitial = 0.10;

r = batteryTest(0,10,capacity,pCase);

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Empty usable storage: unmet demand (kWh)", ...
    10, r.annualUnmet_kWh, tol);

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Empty usable storage: final SOC", ...
    0.10, r.finalSOC, tol);

%% Balanced generation and demand

r = batteryTest(10,10,capacity,p);

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Balanced generation and load: SOC change", ...
    0, r.finalSOC-r.initialSOC, tol);

%% Charging power limit

pCase = p;
pCase.socInitial = 0.10;

r = batteryTest(100,10,capacity,pCase);

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Maximum charging power (kW)", ...
    60, r.peakCharge_kW, tol);

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Power-limited charge curtailment (kWh)", ...
    30, r.annualCurtailed_kWh, tol);

%% Discharging power limit

pCase = p;
pCase.socInitial = 0.90;

r = batteryTest(0,80,capacity,pCase);

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Maximum discharging power (kW)", ...
    60, r.peakDischarge_kW, tol);

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Power-limited unmet demand (kWh)", ...
    20, r.annualUnmet_kWh, tol);

%% Annual energy conservation

systems = {sens.baselineStorage, ...
           sens.recommendedStorage};

systemNames = ["Baseline"; "Recommended"];

for k = 1:numel(systems)

    r = systems{k};

    residual = r.annualGeneration_kWh ...
        - r.annualServed_kWh ...
        - r.annualCurtailed_kWh ...
        - r.annualBatteryLoss_kWh ...
        - r.deltaStoredEnergy_kWh;

    [Test, Expected, Calculated, Tolerance] = addTest( ...
        Test, Expected, Calculated, Tolerance, ...
        systemNames(k) + " annual energy residual", ...
        0, residual, tol);

    [Test, Expected, Calculated, Tolerance] = addTest( ...
        Test, Expected, Calculated, Tolerance, ...
        systemNames(k) + " cyclic SOC residual", ...
        0, r.finalSOC-r.initialSOC, 1e-8);

end

%% Minimum-cost design verification

designs = [optExpanded.results; optRefined.results];

for k = 1:height(sens.finalDesigns)

    target = sens.finalDesigns.Target_pct(k);

    if target == 100

        feasible = designs.Unmet_kWh <= 1e-6 ...
            & designs.HoursUnmet == 0;

    else

        feasible = designs.EnergyServed_pct >= target;

    end

    minCost = min(designs.CAPEX_USD(feasible));

    selectedCost = sens.finalDesigns.CAPEX_USD(k);

    [Test, Expected, Calculated, Tolerance] = addTest( ...
        Test, Expected, Calculated, Tolerance, ...
        sprintf('Minimum CAPEX at %.1f%% target',target), ...
        minCost, selectedCost, tol);

end

%% Sensitivity baseline verification

for k = 3:4

    target = sens.finalDesigns.Target_pct(k);

    idx = sens.operational.DesignTarget_pct == target ...
        & sens.operational.Scenario == "Baseline";

    [Test, Expected, Calculated, Tolerance] = addTest( ...
        Test, Expected, Calculated, Tolerance, ...
        sprintf('Sensitivity baseline at %.1f%%',target), ...
        sens.finalDesigns.Unmet_kWh(k), ...
        sens.operational.Unmet_kWh(idx), 1e-5);

end

%% Recommended design reliability

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Recommended annual unmet demand (kWh)", ...
    0, sens.recommendedStorage.annualUnmet_kWh, tol);

[Test, Expected, Calculated, Tolerance] = addTest( ...
    Test, Expected, Calculated, Tolerance, ...
    "Recommended hours with unmet demand", ...
    0, sens.recommendedStorage.hoursUnmet, 0);

%% Verification results

AbsoluteError = abs(Calculated-Expected);

Passed = isfinite(Calculated) ...
    & AbsoluteError <= Tolerance;

Status = repmat("FAIL",numel(Test),1);
Status(Passed) = "PASS";

verification.results = table( ...
    Test, Expected, Calculated, AbsoluteError, ...
    Tolerance, Status);

verification.nTests = numel(Test);
verification.nPassed = sum(Passed);
verification.nFailed = sum(~Passed);

%% Export verification results

projectFolder = fileparts(mfilename('fullpath'));
resultsFolder = fullfile(projectFolder,'results');

if ~isfolder(resultsFolder)
    mkdir(resultsFolder);
end

writetable(verification.results, ...
    fullfile(resultsFolder,'model_verification.csv'));

%% Summary

fprintf('\nIndependent Engineering Verification\n\n');

disp(verification.results);

fprintf('Total tests: %d\n',verification.nTests);
fprintf('Passed: %d\n',verification.nPassed);
fprintf('Failed: %d\n',verification.nFailed);

assert(all(Passed), ...
    'One or more verification tests failed.');

fprintf('Model verification: PASSED\n\n');

end

%% Single-hour battery test

function r = batteryTest(generation, load, capacity, p)

w.nHours = 1;
w.dt_h = 1;
w.timeLocal = datetime(2025,1,1,12,0,0);

d.load_kW = load;

pv.power_kW = generation;
pv.ratedPower_kW = generation;

r = simulatePVStorage(w,d,pv,capacity,p,false);

end

%% Append verification test

function [names, expected, calculated, tolerance] = ...
    addTest(names, expected, calculated, tolerance, ...
    name, reference, result, tol)

names(end+1,1) = string(name);
expected(end+1,1) = reference;
calculated(end+1,1) = result;
tolerance(end+1,1) = tol;

end