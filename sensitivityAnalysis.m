% ME 401 | Engineering Systems and Applications
% Anna Ivko | Fall 2026

% Evaluate operational and economic sensitivity of
% high-reliability PV and battery configurations.

% AI documentation: ChatGPT assisted with sensitivity
% study formulation, economic comparisons, and results organization.

% AI-assisted implementations were independently verified
% by the author through analytical calculations, numerical
% testing, and engineering consistency checks.

function sens = sensitivityAnalysis(weather, demand, pv, optExpanded, optRefined)

%% Combine optimization results

designs = unique([optExpanded.results; ...
                  optRefined.results], ...
                  'rows', 'stable');

targets = [95; 99; 99.9; 100];

selected = zeros(numel(targets),1);

for k = 1:numel(targets)

    selected(k) = selectDesign( ...
        designs, designs.CAPEX_USD, targets(k));

end

sens.finalDesigns = designs(selected,:);

sens.finalDesigns.Target_pct = targets;

sens.finalDesigns = movevars( ...
    sens.finalDesigns, 'Target_pct', 'Before', 1);

%% Configurations for operational sensitivity

% Compare both high-reliability alternatives.
configurations = sens.finalDesigns(3:4,:);

p = optExpanded.batteryParameters;

%% Sensitivity parameters

scenario = [
    "Baseline"
    "Demand -20%"
    "Demand +20%"
    "Solar resource -10%"
    "Ambient temperature +5 C"
    "Reduced battery efficiency"
    "Battery capacity -10%"
    "Combined stress case"
];

demandFactor = [1; 0.8; 1.2; 1; 1; 1; 1; 1.2];

solarFactor = [1; 1; 1; 0.9; 1; 1; 1; 0.9];

tempChange = [0; 0; 0; 0; 5; 0; 0; 0];

batteryEfficiency = [
    0.95
    0.95
    0.95
    0.95
    0.95
    0.90
    0.95
    0.90
];

capacityFactor = [1; 1; 1; 1; 1; 1; 0.9; 0.9];

nScenarios = numel(scenario);
nCases = height(configurations)*nScenarios;

%% Initialize operational results

DesignTarget_pct = zeros(nCases,1);
Scenario = strings(nCases,1);

PV_kW = zeros(nCases,1);
Battery_kWh = zeros(nCases,1);
AvailableBattery_kWh = zeros(nCases,1);

Generation_kWh = zeros(nCases,1);
Demand_kWh = zeros(nCases,1);
Served_kWh = zeros(nCases,1);
Unmet_kWh = zeros(nCases,1);
Curtailed_kWh = zeros(nCases,1);
BatteryLoss_kWh = zeros(nCases,1);

EnergyServed_pct = zeros(nCases,1);
HourlyReliability_pct = zeros(nCases,1);
HoursUnmet = zeros(nCases,1);
LongestShortage_h = zeros(nCases,1);
EquivalentFullCycles = zeros(nCases,1);
SOCResidual = zeros(nCases,1);

idx = 0;

%% Operational sensitivity

for i = 1:height(configurations)

    ratedPower = configurations.PV_kW(i);
    batteryCapacity = configurations.Battery_kWh(i);

    for j = 1:nScenarios

        idx = idx + 1;

        weatherCase = weather;
        demandCase = demand;
        pvCase = pv;
        batteryCase = p;

        %% Modify operating conditions

        demandCase.load_kW = ...
            demand.load_kW*demandFactor(j);

        weatherCase.temperature_C = ...
            weather.temperature_C + tempChange(j);

        weatherCase.GHI_Wm2 = ...
            weather.GHI_Wm2*solarFactor(j);

        weatherCase.DNI_Wm2 = ...
            weather.DNI_Wm2*solarFactor(j);

        weatherCase.DHI_Wm2 = ...
            weather.DHI_Wm2*solarFactor(j);

        %% Recalculate PV generation

        % Preserve geometry while adjusting irradiance
        % and temperature-dependent electrical output.

        POA = pv.POA_Wm2*solarFactor(j);

        moduleTemp = weatherCase.temperature_C ...
            + POA./(pv.U0 ...
            + pv.U1*weatherCase.windSpeed_ms);

        temperatureFactor = max(0, ...
            1 + pv.gamma*(moduleTemp ...
            - pv.referenceTemp_C));

        pvCase.ratedPower_kW = ratedPower;

        pvCase.power_kW = ratedPower ...
            .* (POA/pv.referenceG_Wm2) ...
            .* temperatureFactor ...
            .* pv.systemDerate;

        pvCase.POA_Wm2 = POA;
        pvCase.moduleTemp_C = moduleTemp;

        %% Modify battery performance

        batteryCase.etaCharge = ...
            batteryEfficiency(j);

        batteryCase.etaDischarge = ...
            batteryEfficiency(j);

        availableCapacity = ...
            batteryCapacity*capacityFactor(j);

        %% Cyclic simulation

        r = runCyclic(weatherCase, demandCase, ...
            pvCase, availableCapacity, batteryCase);

        %% Store operational results

        DesignTarget_pct(idx) = ...
            configurations.Target_pct(i);

        Scenario(idx) = scenario(j);

        PV_kW(idx) = ratedPower;
        Battery_kWh(idx) = batteryCapacity;

        AvailableBattery_kWh(idx) = ...
            availableCapacity;

        Generation_kWh(idx) = ...
            r.annualGeneration_kWh;

        Demand_kWh(idx) = r.annualDemand_kWh;
        Served_kWh(idx) = r.annualServed_kWh;
        Unmet_kWh(idx) = r.annualUnmet_kWh;

        Curtailed_kWh(idx) = ...
            r.annualCurtailed_kWh;

        BatteryLoss_kWh(idx) = ...
            r.annualBatteryLoss_kWh;

        EnergyServed_pct(idx) = ...
            r.energyServed_pct;

        HourlyReliability_pct(idx) = ...
            r.hourlyReliability_pct;

        HoursUnmet(idx) = r.hoursUnmet;

        LongestShortage_h(idx) = ...
            r.longestShortage_h;

        EquivalentFullCycles(idx) = ...
            r.equivalentFullCycles;

        SOCResidual(idx) = ...
            abs(r.finalSOC-r.initialSOC);

    end

end

sens.operational = table( ...
    DesignTarget_pct, Scenario, PV_kW, ...
    Battery_kWh, AvailableBattery_kWh, ...
    Generation_kWh, Demand_kWh, Served_kWh, ...
    Unmet_kWh, Curtailed_kWh, BatteryLoss_kWh, ...
    EnergyServed_pct, HourlyReliability_pct, ...
    HoursUnmet, LongestShortage_h, ...
    EquivalentFullCycles, SOCResidual);

%% Economic sensitivity

baseCost = optExpanded.costParameters;

costScenario = [
    "Baseline"
    "PV cost -20%"
    "PV cost +20%"
    "Battery cost -20%"
    "Battery cost +20%"
    "Both costs -20%"
    "Both costs +20%"
];

pvCostFactor = [1; 0.8; 1.2; 1; 1; 0.8; 1.2];

batteryCostFactor = [1; 1; 1; 0.8; 1.2; 0.8; 1.2];

economicTargets = [99.9; 100];

nEconomic = numel(costScenario) ...
    * numel(economicTargets);

CostScenario = strings(nEconomic,1);
Target_pct = zeros(nEconomic,1);

PVUnitCost_USDperkW = zeros(nEconomic,1);
BatteryUnitCost_USDperkWh = zeros(nEconomic,1);

OptimalPV_kW = zeros(nEconomic,1);
OptimalBattery_kWh = zeros(nEconomic,1);

CAPEX_USD = zeros(nEconomic,1);
ActualEnergyServed_pct = zeros(nEconomic,1);
AnnualUnmet_kWh = zeros(nEconomic,1);

idx = 0;

for i = 1:numel(costScenario)

    pvCost = baseCost.pv_USDperkW ...
        * pvCostFactor(i);

    batteryCost = baseCost.battery_USDperkWh ...
        * batteryCostFactor(i);

    revisedCost = pvCost*designs.PV_kW ...
        + batteryCost*designs.Battery_kWh;

    for j = 1:numel(economicTargets)

        idx = idx + 1;

        target = economicTargets(j);

        best = selectDesign( ...
            designs, revisedCost, target);

        CostScenario(idx) = costScenario(i);
        Target_pct(idx) = target;

        PVUnitCost_USDperkW(idx) = pvCost;

        BatteryUnitCost_USDperkWh(idx) = ...
            batteryCost;

        OptimalPV_kW(idx) = designs.PV_kW(best);

        OptimalBattery_kWh(idx) = ...
            designs.Battery_kWh(best);

        CAPEX_USD(idx) = revisedCost(best);

        ActualEnergyServed_pct(idx) = ...
            designs.EnergyServed_pct(best);

        AnnualUnmet_kWh(idx) = ...
            designs.Unmet_kWh(best);

    end

end

sens.economic = table( ...
    CostScenario, Target_pct, ...
    PVUnitCost_USDperkW, ...
    BatteryUnitCost_USDperkWh, ...
    OptimalPV_kW, OptimalBattery_kWh, ...
    CAPEX_USD, ActualEnergyServed_pct, ...
    AnnualUnmet_kWh);

%% Baseline comparison

% Recalculate WS4 configuration using cyclic SOC.
pvBaseline = pv;

pvBaseline.ratedPower_kW = 35;

pvBaseline.power_kW = pv.powerPerkW*35;

sens.baselineStorage = runCyclic( ...
    weather, demand, pvBaseline, 120, p);

%% Recommended candidate

recommended = sens.finalDesigns(4,:);

pvRecommended = pv;

pvRecommended.ratedPower_kW = ...
    recommended.PV_kW;

pvRecommended.power_kW = ...
    pv.powerPerkW*recommended.PV_kW;

sens.recommendedStorage = runCyclic( ...
    weather, demand, pvRecommended, ...
    recommended.Battery_kWh, p);

sens.recommended = recommended;

%% Verification

assert(all(sens.operational.SOCResidual <= 1e-8));

assert(all(sens.operational.EnergyServed_pct ...
    >= -1e-8 & ...
    sens.operational.EnergyServed_pct ...
    <= 100 + 1e-8));

assert(all(sens.operational.Unmet_kWh >= -1e-8));

assert(all(sens.economic.CAPEX_USD > 0));

% Compare baseline sensitivity cases against optimization.
for i = 1:height(configurations)

    row = (i-1)*nScenarios + 1;

    assert(abs(sens.operational.Unmet_kWh(row) ...
        - configurations.Unmet_kWh(i)) < 1e-5, ...
        'Baseline sensitivity result does not match optimization.');

end

%% Export results

projectFolder = fileparts(mfilename('fullpath'));

resultsFolder = fullfile(projectFolder,'results');

if ~isfolder(resultsFolder)
    mkdir(resultsFolder);
end

writetable(sens.finalDesigns, ...
    fullfile(resultsFolder,'final_optimal_designs.csv'));

writetable(sens.operational, ...
    fullfile(resultsFolder,'operational_sensitivity.csv'));

writetable(sens.economic, ...
    fullfile(resultsFolder,'economic_sensitivity.csv'));

%% Summary

fprintf('\nFinal Minimum-Cost Designs\n\n');

disp(sens.finalDesigns(:,{ ...
    'Target_pct','PV_kW','Battery_kWh', ...
    'CAPEX_USD','EnergyServed_pct', ...
    'Unmet_kWh','HoursUnmet'}));

fprintf('\nOperational Sensitivity\n\n');

disp(sens.operational(:,{ ...
    'DesignTarget_pct','Scenario', ...
    'EnergyServed_pct','Unmet_kWh', ...
    'HoursUnmet','LongestShortage_h'}));

fprintf('\nEconomic Sensitivity\n\n');

disp(sens.economic(:,{ ...
    'CostScenario','Target_pct', ...
    'OptimalPV_kW','OptimalBattery_kWh', ...
    'CAPEX_USD'}));

fprintf('\nCyclic Baseline Comparison\n\n');

fprintf('PV capacity: 35 kW\n');
fprintf('Battery capacity: 120 kWh\n');

fprintf('Energy served: %.4f%%\n', ...
    sens.baselineStorage.energyServed_pct);

fprintf('Annual unmet demand: %.2f kWh\n', ...
    sens.baselineStorage.annualUnmet_kWh);

fprintf('\nRecommended Configuration\n\n');

fprintf('PV capacity: %.2f kW\n', ...
    recommended.PV_kW);

fprintf('Battery capacity: %.2f kWh\n', ...
    recommended.Battery_kWh);

fprintf('Capital cost: $%.2f\n', ...
    recommended.CAPEX_USD);

fprintf('Annual generation: %.2f kWh\n', ...
    sens.recommendedStorage.annualGeneration_kWh);

fprintf('Annual served demand: %.2f kWh\n', ...
    sens.recommendedStorage.annualServed_kWh);

fprintf('Annual unmet demand: %.2f kWh\n', ...
    sens.recommendedStorage.annualUnmet_kWh);

fprintf('Annual curtailment: %.2f kWh\n', ...
    sens.recommendedStorage.annualCurtailed_kWh);

fprintf('Curtailment: %.2f%%\n', ...
    sens.recommendedStorage.curtailment_pct);

fprintf('Annual battery losses: %.2f kWh\n', ...
    sens.recommendedStorage.annualBatteryLoss_kWh);

fprintf('Equivalent full cycles: %.2f\n', ...
    sens.recommendedStorage.equivalentFullCycles);

fprintf('\nSensitivity validation: PASSED\n\n');

end

%% Minimum-cost feasible configuration

function best = selectDesign(designs, revisedCost, target)

if target == 100

    feasible = designs.Unmet_kWh <= 1e-6 ...
        & designs.HoursUnmet == 0;

else

    feasible = designs.EnergyServed_pct >= target;

end

candidates = find(feasible);

assert(~isempty(candidates), ...
    'No feasible configuration for specified target.');

ranking = [revisedCost(candidates), ...
           designs.Unmet_kWh(candidates)];

[~,order] = sortrows(ranking,[1 2]);

best = candidates(order(1));

end

%% Cyclic battery initialization

function r = runCyclic(weather, demand, pv, capacity, p)

for k = 1:50

    r = simulatePVStorage( ...
        weather, demand, pv, capacity, p, false);

    if abs(r.finalSOC-r.initialSOC) <= 1e-8
        return
    end

    p.socInitial = r.finalSOC;

end

error('Cyclic SOC initialization did not converge.');

end