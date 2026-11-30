% ME 401 | Engineering Systems and Applications
% Anna Ivko | Fall 2026

% Determine minimum-cost PV and battery configurations
% subject to annual electricity reliability constraints.

% AI documentation: ChatGPT assisted with cyclic SOC initialization, constraint
% evaluation, and results organization. 

% AI-assisted implementations were independently verified
% by the author through analytical calculations, numerical
% testing, and engineering consistency checks.

function opt = optimizeSystem(weather, demand, pv, cost, pvSizes, batterySizes)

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

if nargin < 4 || isempty(cost)
    cost.pv_USDperkW = 2000;
    cost.battery_USDperkWh = 500;
end

if nargin < 5 || isempty(pvSizes)
    pvSizes = 20:5:100;
end

if nargin < 6 || isempty(batterySizes)
    batterySizes = 40:20:600;
end

validateattributes(pvSizes, {'numeric'}, ...
    {'vector','positive','finite','nonempty'});

validateattributes(batterySizes, {'numeric'}, ...
    {'vector','positive','finite','nonempty'});

validateattributes(cost.pv_USDperkW, {'numeric'}, ...
    {'scalar','positive','finite'});

validateattributes(cost.battery_USDperkWh, {'numeric'}, ...
    {'scalar','positive','finite'});

%% Battery parameters

p.etaCharge = 0.95;
p.etaDischarge = 0.95;
p.socMin = 0.10;
p.socMax = 0.90;
p.socInitial = 0.50;
p.powerRatio = 0.50;

%% Optimization parameters

targets = [95; 99; 99.9; 100];

socTolerance = 1e-8;
maxIterations = 50;

nPV = numel(pvSizes);
nBattery = numel(batterySizes);
nDesigns = nPV*nBattery;

opt.pvSizes_kW = pvSizes;
opt.batterySizes_kWh = batterySizes;
opt.costParameters = cost;
opt.batteryParameters = p;
opt.reliabilityTargets_pct = targets;
opt.socTolerance = socTolerance;

%% Initialize results

PV_kW = zeros(nDesigns,1);
Battery_kWh = zeros(nDesigns,1);
CAPEX_USD = zeros(nDesigns,1);

Generation_kWh = zeros(nDesigns,1);
Served_kWh = zeros(nDesigns,1);
Unmet_kWh = zeros(nDesigns,1);
Curtailed_kWh = zeros(nDesigns,1);
BatteryLoss_kWh = zeros(nDesigns,1);

EnergyServed_pct = zeros(nDesigns,1);
HourlyReliability_pct = zeros(nDesigns,1);
HoursUnmet = zeros(nDesigns,1);
ShortageEvents = zeros(nDesigns,1);
LongestShortage_h = zeros(nDesigns,1);

EquivalentFullCycles = zeros(nDesigns,1);
InitialSOC_pct = zeros(nDesigns,1);
FinalSOC_pct = zeros(nDesigns,1);
SOCResidual = zeros(nDesigns,1);
Iterations = zeros(nDesigns,1);

ReliabilityMap = zeros(nBattery,nPV);
CostMap = zeros(nBattery,nPV);

%% Parameter sweep

fprintf('\nPV and Battery Sizing Optimization\n\n');
fprintf('PV configurations: %d\n', nPV);
fprintf('Battery configurations: %d\n', nBattery);
fprintf('Total design combinations: %d\n\n', nDesigns);

idx = 0;

for i = 1:nPV

    ratedPower = pvSizes(i);

    % Scale normalized PV generation for each array size.
    pvCase = pv;

    pvCase.ratedPower_kW = ratedPower;

    pvCase.power_kW = ...
        pv.powerPerkW * ratedPower;

    pvCase.annualEnergy_kWh = ...
        sum(pvCase.power_kW)*weather.dt_h;

    for j = 1:nBattery

        idx = idx + 1;
        capacity = batterySizes(j);

        [r, iteration] = cyclicSimulation( ...
            weather, demand, pvCase, capacity, ...
            p, socTolerance, maxIterations);

        %% Design parameters and cost

        PV_kW(idx) = ratedPower;
        Battery_kWh(idx) = capacity;

        CAPEX_USD(idx) = ...
            cost.pv_USDperkW*ratedPower ...
            + cost.battery_USDperkWh*capacity;

        %% Annual energy performance

        Generation_kWh(idx) = r.annualGeneration_kWh;
        Served_kWh(idx) = r.annualServed_kWh;
        Unmet_kWh(idx) = r.annualUnmet_kWh;
        Curtailed_kWh(idx) = r.annualCurtailed_kWh;
        BatteryLoss_kWh(idx) = r.annualBatteryLoss_kWh;

        %% Reliability

        EnergyServed_pct(idx) = r.energyServed_pct;

        HourlyReliability_pct(idx) = ...
            r.hourlyReliability_pct;

        HoursUnmet(idx) = r.hoursUnmet;
        ShortageEvents(idx) = r.shortageEvents;

        LongestShortage_h(idx) = ...
            r.longestShortage_h;

        %% Battery performance

        EquivalentFullCycles(idx) = ...
            r.equivalentFullCycles;

        InitialSOC_pct(idx) = 100*r.initialSOC;
        FinalSOC_pct(idx) = 100*r.finalSOC;

        SOCResidual(idx) = ...
            abs(r.finalSOC-r.initialSOC);

        Iterations(idx) = iteration;

        ReliabilityMap(j,i) = r.energyServed_pct;
        CostMap(j,i) = CAPEX_USD(idx);

    end

    fprintf('Completed PV capacity %5.1f kW (%d/%d)\n', ...
        ratedPower, i, nPV);

end

%% Assemble design results

opt.results = table( ...
    PV_kW, Battery_kWh, CAPEX_USD, ...
    Generation_kWh, Served_kWh, Unmet_kWh, ...
    Curtailed_kWh, BatteryLoss_kWh, ...
    EnergyServed_pct, HourlyReliability_pct, ...
    HoursUnmet, ShortageEvents, LongestShortage_h, ...
    EquivalentFullCycles, InitialSOC_pct, ...
    FinalSOC_pct, SOCResidual, Iterations);

opt.reliabilityMap = ReliabilityMap;
opt.costMap = CostMap;
opt.nDesigns = nDesigns;

%% Minimum-cost feasible designs

nTargets = numel(targets);

OptimalPV_kW = nan(nTargets,1);
OptimalBattery_kWh = nan(nTargets,1);
OptimalCAPEX_USD = nan(nTargets,1);

ActualEnergyServed_pct = nan(nTargets,1);
ActualHourlyReliability_pct = nan(nTargets,1);

AnnualUnmet_kWh = nan(nTargets,1);
AnnualCurtailed_kWh = nan(nTargets,1);

AnnualHoursUnmet = nan(nTargets,1);
MaxShortage_h = nan(nTargets,1);

FeasibleDesigns = zeros(nTargets,1);
SelectedIndex = nan(nTargets,1);

for k = 1:nTargets

    if targets(k) == 100

        feasible = Unmet_kWh <= 1e-6 ...
            & HoursUnmet == 0;

    else

        feasible = EnergyServed_pct >= targets(k);

    end

    candidates = find(feasible);

    FeasibleDesigns(k) = numel(candidates);

    if isempty(candidates)
        continue
    end

    % Minimize CAPEX. Resolve cost ties using unmet energy.
    ranking = [CAPEX_USD(candidates), ...
               Unmet_kWh(candidates)];

    [~,order] = sortrows(ranking,[1 2]);

    best = candidates(order(1));

    SelectedIndex(k) = best;

    OptimalPV_kW(k) = PV_kW(best);

    OptimalBattery_kWh(k) = Battery_kWh(best);

    OptimalCAPEX_USD(k) = CAPEX_USD(best);

    ActualEnergyServed_pct(k) = ...
        EnergyServed_pct(best);

    ActualHourlyReliability_pct(k) = ...
        HourlyReliability_pct(best);

    AnnualUnmet_kWh(k) = Unmet_kWh(best);

    AnnualCurtailed_kWh(k) = Curtailed_kWh(best);

    AnnualHoursUnmet(k) = HoursUnmet(best);

    MaxShortage_h(k) = LongestShortage_h(best);

end

opt.summary = table(targets, ...
    OptimalPV_kW, OptimalBattery_kWh, ...
    OptimalCAPEX_USD, ActualEnergyServed_pct, ...
    ActualHourlyReliability_pct, AnnualUnmet_kWh, ...
    AnnualCurtailed_kWh, AnnualHoursUnmet, ...
    MaxShortage_h, FeasibleDesigns, SelectedIndex, ...
    'VariableNames', { ...
    'Target_pct','PV_kW','Battery_kWh','CAPEX_USD', ...
    'EnergyServed_pct','HourlyReliability_pct', ...
    'Unmet_kWh','Curtailed_kWh','HoursUnmet', ...
    'LongestShortage_h','FeasibleDesigns','DesignIndex'});

%% Pareto frontier

% Retain designs not dominated by a lower-cost design
% with equal or lower unmet electricity demand.

[~,order] = sortrows([CAPEX_USD, Unmet_kWh],[1 2]);

bestUnmet = inf;
pareto = false(nDesigns,1);

for k = 1:nDesigns

    r = order(k);

    if Unmet_kWh(r) < bestUnmet - 1e-7

        pareto(r) = true;
        bestUnmet = Unmet_kWh(r);

    end

end

opt.pareto = sortrows(opt.results(pareto,:), ...
    'CAPEX_USD');

%% Recommended configuration

primary = find(targets == 99.9,1);

opt.recommended = opt.summary(primary,:);
opt.recommendedStorage = [];

if ~isnan(SelectedIndex(primary))

    best = SelectedIndex(primary);

    pvBest = pv;

    pvBest.ratedPower_kW = PV_kW(best);

    pvBest.power_kW = ...
        pv.powerPerkW * PV_kW(best);

    pvBest.annualEnergy_kWh = ...
        sum(pvBest.power_kW)*weather.dt_h;

    [opt.recommendedStorage, ~] = cyclicSimulation( ...
        weather, demand, pvBest, Battery_kWh(best), ...
        p, socTolerance, maxIterations);

end

%% Verification

assert(height(opt.results) == nDesigns);

assert(all(EnergyServed_pct >= -1e-8 ...
    & EnergyServed_pct <= 100 + 1e-8));

assert(all(SOCResidual <= socTolerance));

assert(all(Unmet_kWh >= -1e-8));
assert(all(Curtailed_kWh >= -1e-8));
assert(all(CAPEX_USD > 0));

for k = 1:nTargets

    if FeasibleDesigns(k) == 0
        continue
    end

    if targets(k) == 100

        feasible = Unmet_kWh <= 1e-6 ...
            & HoursUnmet == 0;

    else

        feasible = EnergyServed_pct >= targets(k);

    end

    assert(abs(OptimalCAPEX_USD(k) ...
        - min(CAPEX_USD(feasible))) < 1e-6, ...
        'Minimum-cost verification failed.');

end

%% Export results

projectFolder = fileparts(mfilename('fullpath'));
resultsFolder = fullfile(projectFolder,'results');

if ~isfolder(resultsFolder)
    mkdir(resultsFolder);
end

writetable(opt.results, ...
    fullfile(resultsFolder,'design_sweep.csv'));

writetable(opt.summary, ...
    fullfile(resultsFolder,'optimal_designs.csv'));

writetable(opt.pareto, ...
    fullfile(resultsFolder,'pareto_frontier.csv'));

%% Summary

fprintf('\nOptimization Summary\n\n');

disp(opt.summary(:,{ ...
    'Target_pct','PV_kW','Battery_kWh','CAPEX_USD', ...
    'EnergyServed_pct','Unmet_kWh','HoursUnmet', ...
    'FeasibleDesigns'}));

fprintf('Total configurations evaluated: %d\n', nDesigns);

fprintf('Pareto-optimal configurations: %d\n', ...
    height(opt.pareto));

fprintf('Maximum cyclic SOC residual: %.3e\n', ...
    max(SOCResidual));

fprintf('Maximum initialization iterations: %d\n', ...
    max(Iterations));

fprintf('\nPrimary Design Target: 99.9%%\n\n');

if isnan(SelectedIndex(primary))

    fprintf('No feasible configuration found.\n');
    fprintf('Expand or revise the design space.\n');

else

    fprintf('Recommended PV capacity: %.2f kW\n', ...
        opt.recommended.PV_kW);

    fprintf('Recommended battery capacity: %.2f kWh\n', ...
        opt.recommended.Battery_kWh);

    fprintf('Estimated capital cost: $%.2f\n', ...
        opt.recommended.CAPEX_USD);

    fprintf('Energy served: %.4f%%\n', ...
        opt.recommended.EnergyServed_pct);

    fprintf('Hourly reliability: %.4f%%\n', ...
        opt.recommended.HourlyReliability_pct);

    fprintf('Annual unmet demand: %.2f kWh\n', ...
        opt.recommended.Unmet_kWh);

    fprintf('Annual curtailed energy: %.2f kWh\n', ...
        opt.recommended.Curtailed_kWh);

    fprintf('Hours with unmet demand: %.0f h\n', ...
        opt.recommended.HoursUnmet);

    fprintf('Longest shortage: %.0f h\n', ...
        opt.recommended.LongestShortage_h);

end

fprintf('\nOptimization validation: PASSED\n\n');

end

%% Cyclic annual battery simulation

function [r, iteration] = cyclicSimulation( ...
    weather, demand, pv, capacity, p, tolerance, maxIterations)

for iteration = 1:maxIterations

    r = simulatePVStorage( ...
        weather, demand, pv, capacity, p, false);

    residual = abs(r.finalSOC-r.initialSOC);

    if residual <= tolerance
        return
    end

    p.socInitial = r.finalSOC;

end

error('Cyclic SOC initialization did not converge.');

end