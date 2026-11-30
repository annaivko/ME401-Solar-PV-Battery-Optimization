% ME 401 | Engineering Systems and Applications
% Anna Ivko | Fall 2026
%
% Solar PV and Battery Storage Optimization
% Off-Grid Community near Kayenta, Arizona
%
% Master script for reproducing the complete computational
% feasibility study, including model verification, system
% optimization, sensitivity analysis, and technical figures.
%
% AI documentation: ChatGPT assisted with workflow
% organization, MATLAB implementation, and documentation.

% AI-assisted implementations were independently verified
% by the author through analytical calculations, numerical
% testing, and engineering consistency checks.

%% Initialize project

clear;
clc;
close all;

projectTimer = tic;

projectFolder = fileparts(mfilename('fullpath'));

if isempty(projectFolder)
    projectFolder = pwd;
end

cd(projectFolder);

fprintf('\n');
fprintf('ME 401 | Engineering Systems and Applications\n');
fprintf('Solar PV and Battery Storage Optimization\n');
fprintf('Kayenta, Arizona\n');
fprintf('Fall 2026\n\n');

%% Project configuration

nHomes = 10;
dailyUse_kWh = 18;

baselinePV_kW = 35;
baselineBattery_kWh = 120;

tilt_deg = 35;

cost.pv_USDperkW = 2000;
cost.battery_USDperkWh = 500;

%% Stage 1: Weather data

fprintf('\nStage 1: Weather Data Processing\n');

weather = loadWeatherData();

%% Stage 2: Community electricity demand

fprintf('\nStage 2: Electricity Demand Modeling\n');

demand = generateDemand(weather, ...
    nHomes,dailyUse_kWh);

%% Stage 3: Photovoltaic performance

fprintf('\nStage 3: Photovoltaic Performance\n');

pv = calculatePVPower(weather, ...
    baselinePV_kW,tilt_deg);

%% Stage 4: Baseline battery simulation

fprintf('\nStage 4: Baseline Battery Simulation\n');

storage = simulatePVStorage(weather, ...
    demand,pv,baselineBattery_kWh);

%% Stage 5A: Initial optimization

fprintf('\nStage 5A: Initial Optimization\n');

pvSizes = 20:5:100;
batterySizes = 40:20:600;

optInitial = optimizeSystem(weather, ...
    demand,pv,cost,pvSizes,batterySizes);

archiveSweep(optInitial,projectFolder,'initial');

%% Stage 5B: Expanded optimization

fprintf('\nStage 5B: Expanded Optimization\n');

pvSizes = 20:5:150;
batterySizes = 40:20:1000;

optExpanded = optimizeSystem(weather, ...
    demand,pv,cost,pvSizes,batterySizes);

archiveSweep(optExpanded,projectFolder,'expanded');

%% Stage 5C: Refined optimization

fprintf('\nStage 5C: Refined Optimization\n');

pvSizes = 90:2:200;
batterySizes = 200:10:700;

optRefined = optimizeSystem(weather, ...
    demand,pv,cost,pvSizes,batterySizes);

archiveSweep(optRefined,projectFolder,'refined');

%% Stage 6: Sensitivity and economic analysis

fprintf('\nStage 6: Sensitivity and Economic Analysis\n');

sens = sensitivityAnalysis(weather, ...
    demand,pv,optExpanded,optRefined);

%% Stage 7: Analytical verification

fprintf('\nStage 7: Analytical Verification\n');

verification = validateModel(weather, ...
    demand,pv,sens,optExpanded,optRefined);

assert(verification.nFailed == 0, ...
    'Model verification failed.');

%% Save computational results

save(fullfile(projectFolder, ...
    'finalProjectWorkspace.mat'), ...
    'weather','demand','pv','storage', ...
    'optInitial','optExpanded','optRefined', ...
    'sens','verification','cost');

%% Stage 8: Technical figures

fprintf('\nStage 8: Technical Figure Generation\n');

generateFigures(weather,demand,pv, ...
    optExpanded,optRefined,sens);

%% Computational study summary

totalDesignEvaluations = optInitial.nDesigns ...
    + optExpanded.nDesigns ...
    + optRefined.nDesigns;

allDesigns = [
    optInitial.results;
    optExpanded.results;
    optRefined.results
];

uniqueDesigns = unique( ...
    [allDesigns.PV_kW allDesigns.Battery_kWh], ...
    'rows');

nUniqueDesigns = size(uniqueDesigns,1);

recommended = sens.recommended;
r = sens.recommendedStorage;

elapsedTime = toc(projectTimer);

%% Export project summary

summary = table( ...
    recommended.PV_kW, ...
    recommended.Battery_kWh, ...
    recommended.CAPEX_USD, ...
    r.energyServed_pct, ...
    r.hourlyReliability_pct, ...
    r.annualGeneration_kWh, ...
    r.annualDemand_kWh, ...
    r.annualServed_kWh, ...
    r.annualUnmet_kWh, ...
    r.annualCurtailed_kWh, ...
    r.curtailment_pct, ...
    r.annualBatteryLoss_kWh, ...
    r.hoursUnmet, ...
    totalDesignEvaluations, ...
    nUniqueDesigns, ...
    verification.nPassed, ...
    verification.nFailed, ...
    'VariableNames',{ ...
    'PV_kW', ...
    'Battery_kWh', ...
    'CAPEX_USD', ...
    'EnergyServed_pct', ...
    'HourlyReliability_pct', ...
    'AnnualGeneration_kWh', ...
    'AnnualDemand_kWh', ...
    'AnnualServed_kWh', ...
    'AnnualUnmet_kWh', ...
    'AnnualCurtailed_kWh', ...
    'Curtailment_pct', ...
    'AnnualBatteryLoss_kWh', ...
    'HoursUnmet', ...
    'TotalDesignEvaluations', ...
    'UniqueDesigns', ...
    'VerificationTestsPassed', ...
    'VerificationTestsFailed'});

writetable(summary, ...
    fullfile(projectFolder,'results', ...
    'project_summary.csv'));

save(fullfile(projectFolder, ...
    'finalProjectWorkspace.mat'), ...
    'summary','totalDesignEvaluations', ...
    'nUniqueDesigns','-append');

%% Final command window output

fprintf('\n');
fprintf('FINAL PROJECT SUMMARY\n\n');

fprintf('Total design evaluations: %d\n', ...
    totalDesignEvaluations);

fprintf('Unique configurations evaluated: %d\n', ...
    nUniqueDesigns);

fprintf('Recommended PV capacity: %.0f kWp\n', ...
    recommended.PV_kW);

fprintf('Recommended battery capacity: %.0f kWh\n', ...
    recommended.Battery_kWh);

fprintf('Estimated capital cost: $%.2f\n', ...
    recommended.CAPEX_USD);

fprintf('Annual energy served: %.4f%%\n', ...
    r.energyServed_pct);

fprintf('Annual unmet demand: %.2f kWh\n', ...
    r.annualUnmet_kWh);

fprintf('Hours with unmet demand: %.0f h\n', ...
    r.hoursUnmet);

fprintf('Annual solar curtailment: %.2f%%\n', ...
    r.curtailment_pct);

fprintf('Verification tests passed: %d/%d\n', ...
    verification.nPassed,verification.nTests);

fprintf('Total execution time: %.2f seconds\n', ...
    elapsedTime);

fprintf('\nProject execution: COMPLETE\n\n');

%% Local function: Archive optimization results

function archiveSweep(opt,projectFolder,label)

archiveFolder = fullfile(projectFolder, ...
    ['results_' label]);

if ~isfolder(archiveFolder)
    mkdir(archiveFolder);
end

writetable(opt.results, ...
    fullfile(archiveFolder,'design_sweep.csv'));

writetable(opt.summary, ...
    fullfile(archiveFolder,'optimal_designs.csv'));

writetable(opt.pareto, ...
    fullfile(archiveFolder,'pareto_frontier.csv'));

end