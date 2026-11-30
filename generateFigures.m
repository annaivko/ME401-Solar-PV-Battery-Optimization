% ME 401 | Engineering Systems and Applications
% Anna Ivko | Fall 2026

% Generate technical figures for the photovoltaic and
% battery energy storage feasibility study.

% AI documentation: ChatGPT assisted with visualization
% development and figure formatting.

% AI-assisted implementations were independently verified
% by the author through analytical calculations, numerical
% testing, and engineering consistency checks.

function generateFigures(weather, demand, pv, optExpanded, optRefined, sens)

%% Output directory

projectFolder = fileparts(mfilename('fullpath'));
figureFolder = fullfile(projectFolder,'figures');

if ~isfolder(figureFolder)
    mkdir(figureFolder);
end

%% Figure settings

navy = [0.12 0.25 0.40];
blue = [0.27 0.48 0.68];
teal = [0.16 0.48 0.45];
gold = [0.81 0.61 0.25];
red  = [0.68 0.29 0.24];
gray = [0.56 0.59 0.62];
dark = [0.18 0.18 0.18];

monthNames = {'Jan','Feb','Mar','Apr','May','Jun', ...
              'Jul','Aug','Sep','Oct','Nov','Dec'};

dt = weather.dt_h;

r = sens.recommendedStorage;
b = sens.baselineStorage;

alternative = sens.finalDesigns( ...
    sens.finalDesigns.Target_pct == 99.9,:);

recommended = sens.recommended;

alternativeLabel = sprintf('%.0f kWp / %.0f kWh', ...
    alternative.PV_kW,alternative.Battery_kWh);

recommendedLabel = sprintf('%.0f kWp / %.0f kWh', ...
    recommended.PV_kW,recommended.Battery_kWh);

designs = [optExpanded.results; optRefined.results];

[~,uniqueIndex] = unique( ...
    [designs.PV_kW designs.Battery_kWh], ...
    'rows','stable');

designs = designs(uniqueIndex,:);

monthIndex = month(weather.timeLocal(:));

assert(numel(weather.timeLocal) == weather.nHours);
assert(numel(demand.load_kW) == weather.nHours);
assert(numel(pv.power_kW) == weather.nHours);

%% Figure 1: Monthly environmental conditions

monthlyGHI = accumarray(monthIndex, ...
    weather.GHI_Wm2(:)*dt/1000,[12 1],@sum);

monthlyPOA = accumarray(monthIndex, ...
    pv.POA_Wm2(:)*dt/1000,[12 1],@sum);

monthlyTemperature = accumarray(monthIndex, ...
    weather.temperature_C(:),[12 1],@mean);

f = newFigure(1250,700);
ax = axes(f);

yyaxis(ax,'left');

h = bar(ax,1:12, ...
    [monthlyGHI monthlyPOA],'grouped');

h(1).FaceColor = blue;
h(2).FaceColor = gold;

h(1).EdgeColor = 'none';
h(2).EdgeColor = 'none';

ylabel(ax,'Monthly solar irradiation (kWh/m^2)');

ylim(ax,[0 1.15*max([monthlyGHI; monthlyPOA])]);

yyaxis(ax,'right');

p = plot(ax,1:12,monthlyTemperature, ...
    '-o','Color',red, ...
    'LineWidth',1.8, ...
    'MarkerSize',5, ...
    'MarkerFaceColor',red);

ylabel(ax,'Mean ambient temperature (°C)');

xticks(ax,1:12);
xticklabels(ax,monthNames);

xlim(ax,[0.5 12.5]);
xlabel(ax,'Month');

title(ax,'Monthly Solar Resource and Ambient Temperature');

subtitle(ax,'Kayenta, Arizona | Typical meteorological year');

lg = legend(ax,[h(1) h(2) p], ...
    {'Global horizontal irradiation', ...
     'Plane-of-array irradiation', ...
     'Ambient temperature'}, ...
    'Location','northoutside', ...
    'Orientation','horizontal');

formatLegend(lg);
formatAxes(ax);

ax.YAxis(1).Color = navy;
ax.YAxis(2).Color = red;

exportFigure(f,figureFolder, ...
    'Fig01_Environmental_Conditions');

%% Figure 2: Modeled community electricity demand

hourIndex = hour(weather.timeLocal(:)) + 1;

meanLoad = accumarray(hourIndex, ...
    demand.load_kW(:),[24 1],@mean);

base = accumarray(hourIndex, ...
    demand.baseLoad_kW(:),[24 1],@mean);

morning = accumarray(hourIndex, ...
    demand.morningLoad_kW(:),[24 1],@mean);

evening = accumarray(hourIndex, ...
    demand.eveningLoad_kW(:),[24 1],@mean);

heating = accumarray(hourIndex, ...
    demand.heatingLoad_kW(:),[24 1],@mean);

cooling = accumarray(hourIndex, ...
    demand.coolingLoad_kW(:),[24 1],@mean);

hourOffset = median(minute(weather.timeLocal(:)))/60;

timeHour = (0:23)' + hourOffset;

f = newFigure(1250,720);
ax = axes(f);

a = area(ax,timeHour, ...
    [base morning evening heating cooling]);

componentColors = [gray; blue; navy; red; teal];

for k = 1:numel(a)

    a(k).FaceColor = componentColors(k,:);
    a(k).EdgeColor = 'none';
    a(k).FaceAlpha = 0.88;

end

hold(ax,'on');

p = plot(ax,timeHour,meanLoad, ...
    'Color',dark,'LineWidth',1.8);

meanReference = yline(ax,demand.meanLoad_kW,'--', ...
    'Color',dark,'LineWidth',1.2);

xlabel(ax,'Local standard time (h)');
ylabel(ax,'Mean community demand (kW)');

title(ax,'Modeled Daily Community Electricity Demand');

subtitle(ax,sprintf( ...
    '%d households | Mean demand: %.2f kW', ...
    demand.nHomes,demand.meanLoad_kW));

xlim(ax,[0 24]);
xticks(ax,0:3:24);

ylim(ax,[0 1.12*max(meanLoad)]);

lg = legend(ax,[a(:); p; meanReference], ...
    {'Base load','Morning load','Evening load', ...
     'Heating contribution','Cooling contribution', ...
     'Total demand','Annual mean demand'}, ...
    'Location','northoutside', ...
    'Orientation','horizontal', ...
    'NumColumns',4);

formatLegend(lg);
formatAxes(ax);

exportFigure(f,figureFolder,'Fig02_Demand_Profile');

%% Figure 3: PV thermal performance

pvScale = recommended.PV_kW/pv.ratedPower_kW;

monthlyNoThermal = accumarray(monthIndex, ...
    pv.powerNoThermal_kW(:)*pvScale*dt/1000, ...
    [12 1],@sum);

monthlyCorrected = accumarray(monthIndex, ...
    pv.power_kW(:)*pvScale*dt/1000, ...
    [12 1],@sum);

annualNoThermal = sum(monthlyNoThermal);
annualCorrected = sum(monthlyCorrected);

thermalLoss = annualNoThermal-annualCorrected;

if annualNoThermal > 0

    thermalLossPct = 100*thermalLoss/annualNoThermal;

else

    thermalLossPct = 0;

end

f = newFigure(1250,700);
ax = axes(f);

h = bar(ax,1:12, ...
    [monthlyNoThermal monthlyCorrected],'grouped');

h(1).FaceColor = gray;
h(2).FaceColor = navy;

h(1).EdgeColor = 'none';
h(2).EdgeColor = 'none';

xticks(ax,1:12);
xticklabels(ax,monthNames);

xlim(ax,[0.5 12.5]);

ylim(ax,[0 ...
    1.15*max([monthlyNoThermal; monthlyCorrected])]);

xlabel(ax,'Month');
ylabel(ax,'Monthly PV electrical generation (MWh)');

title(ax,sprintf( ...
    'PV Thermal Performance: %.0f kWp Array', ...
    recommended.PV_kW));

subtitle(ax,sprintf( ...
    'Annual net thermal loss: %.2f MWh (%.2f%%)', ...
    thermalLoss,thermalLossPct));

lg = legend(ax,h, ...
    {'Constant cell temperature (25°C)', ...
     'Faiman temperature correction'}, ...
    'Location','northoutside', ...
    'Orientation','horizontal');

formatLegend(lg);
formatAxes(ax);

exportFigure(f,figureFolder, ...
    'Fig03_PV_Thermal_Performance');

%% Figure 4: Recommended system operation

% Weather timestamps represent hourly interval centers
% for visualization of the dispatch results.

tCenter = r.timeLocal(:);

tEdge = [tCenter-hours(dt/2); ...
         tCenter(end)+hours(dt/2)];

assert(numel(r.SOC) == numel(tEdge));

% Select a seven-day period surrounding minimum SOC.

[~,minimumIndex] = min(r.SOC);

windowLength = min(weather.nHours,round(168/dt));

startIndex = minimumIndex-floor(windowLength/2);

startIndex = max(1,startIndex);

startIndex = min(startIndex, ...
    weather.nHours-windowLength+1);

idx = startIndex:startIndex+windowLength-1;

edgeIndex = startIndex:idx(end)+1;

weekEdges = tEdge(edgeIndex);

generationPower = r.generation_kWh(idx)/dt;
demandPower = r.demand_kWh(idx)/dt;

generationPower = generationPower(:);
demandPower = demandPower(:);

f = newFigure(1250,850);

layout = tiledlayout(f,2,1, ...
    'TileSpacing','compact', ...
    'Padding','loose');

ax1 = nexttile(layout);

p1 = stairs(ax1,weekEdges, ...
    [generationPower; generationPower(end)], ...
    'Color',gold,'LineWidth',1.5);

hold(ax1,'on');

p2 = stairs(ax1,weekEdges, ...
    [demandPower; demandPower(end)], ...
    'Color',navy,'LineWidth',1.6);

ylabel(ax1,'Electrical power (kW)');

title(ax1,'(a) PV Generation and Community Demand');

ylim(ax1,[0 1.12*max([generationPower; demandPower])]);

xlim(ax1,[weekEdges(1) weekEdges(end)]);

lg = legend(ax1,[p1 p2], ...
    {'PV generation','Community demand'}, ...
    'Location','northoutside', ...
    'Orientation','horizontal');

formatLegend(lg);
formatAxes(ax1);

ax1.XTickLabel = [];

ax2 = nexttile(layout);

socWeek = 100*r.SOC(edgeIndex);

p3 = plot(ax2,weekEdges,socWeek, ...
    'Color',teal,'LineWidth',1.9);

hold(ax2,'on');

p4 = yline(ax2,100*r.parameters.socMin,'--', ...
    'Color',red,'LineWidth',1.2);

p5 = yline(ax2,100*r.parameters.socMax,'--', ...
    'Color',gray,'LineWidth',1.2);

[minSOC,minWeekIndex] = min(socWeek);

p6 = scatter(ax2,weekEdges(minWeekIndex), ...
    minSOC,55,'o','filled', ...
    'MarkerFaceColor',red, ...
    'MarkerEdgeColor','w', ...
    'LineWidth',0.8);

ylabel(ax2,'Battery state of charge (%)');

xlabel(ax2,'Local standard time (TMY calendar)');

title(ax2,'(b) Battery State of Charge');

ylim(ax2,[0 100]);

yticks(ax2,0:20:100);

xlim(ax2,[weekEdges(1) weekEdges(end)]);

xtickformat(ax2,'MMM dd');

lg = legend(ax2,[p3 p4 p5 p6], ...
    {'Battery SOC','Minimum permitted SOC', ...
     'Maximum permitted SOC','Minimum observed SOC'}, ...
    'Location','northoutside', ...
    'Orientation','horizontal', ...
    'NumColumns',2);

formatLegend(lg);
formatAxes(ax2);

linkaxes([ax1 ax2],'x');

title(layout, ...
    'Recommended System Operation During a Low-SOC Period', ...
    'FontName','Arial', ...
    'FontSize',15, ...
    'FontWeight','bold');

exportFigure(f,figureFolder, ...
    'Fig04_Critical_Week_Operation');

%% Figure 5: Reliability maps

% Display unmet demand rather than served demand
% to distinguish high-reliability configurations.
%
% Nonlinear color mapping improves visibility of small
% differences near zero unmet demand.
%
% Colorbar ticks are equally spaced in the displayed
% color coordinate and labeled with physical values.
%
% Contours interpolate between evaluated grid points.

f = newFigure(1400,1100);

layout = tiledlayout(f,2,1, ...
    'TileSpacing','loose', ...
    'Padding','loose');

%% Figure 5a: Expanded grid

ax1 = nexttile(layout);

levelsExpanded = [0 0.01 0.1 1 5 10 25 50];

drawReliabilityMap(ax1, ...
    optExpanded.pvSizes_kW, ...
    optExpanded.batterySizes_kWh, ...
    optExpanded.reliabilityMap, ...
    levelsExpanded);

hold(ax1,'on');

drawReliabilityContours(ax1, ...
    optExpanded.pvSizes_kW, ...
    optExpanded.batterySizes_kWh, ...
    optExpanded.reliabilityMap,[95 99 99.9]);

pBase = scatter(ax1,35,120,75,'o','filled', ...
    'MarkerFaceColor',red, ...
    'MarkerEdgeColor','w', ...
    'LineWidth',1.2);

pAlt = scatter(ax1, ...
    alternative.PV_kW,alternative.Battery_kWh, ...
    85,'s','filled', ...
    'MarkerFaceColor',gold, ...
    'MarkerEdgeColor',dark, ...
    'LineWidth',1.1);

pRec = scatter(ax1, ...
    recommended.PV_kW,recommended.Battery_kWh, ...
    145,'p','filled', ...
    'MarkerFaceColor','w', ...
    'MarkerEdgeColor',dark, ...
    'LineWidth',1.5);

xlabel(ax1,'PV capacity (kWp)');
ylabel(ax1,'Nominal battery capacity (kWh)');

title(ax1,'(a) Expanded Design Space');

xlim(ax1,[min(optExpanded.pvSizes_kW) ...
          max(optExpanded.pvSizes_kW)]);

ylim(ax1,[min(optExpanded.batterySizes_kWh) ...
          max(optExpanded.batterySizes_kWh)]);

xticks(ax1,20:20:140);
yticks(ax1,200:200:1000);

lg = legend(ax1,[pBase pAlt pRec], ...
    {'Baseline: 35 / 120', ...
     ['99.9% optimum: ' alternativeLabel], ...
     ['Recommended: ' recommendedLabel]}, ...
    'Location','northoutside', ...
    'Orientation','horizontal', ...
    'NumColumns',3);

formatLegend(lg);
formatAxes(ax1);

ax1.XGrid = 'off';
ax1.YGrid = 'off';

%% Figure 5b: Refined grid

ax2 = nexttile(layout);

levelsRefined = [0 0.01 0.1 0.5 1 2 5];

drawReliabilityMap(ax2, ...
    optRefined.pvSizes_kW, ...
    optRefined.batterySizes_kWh, ...
    optRefined.reliabilityMap, ...
    levelsRefined);

hold(ax2,'on');

drawReliabilityContours(ax2, ...
    optRefined.pvSizes_kW, ...
    optRefined.batterySizes_kWh, ...
    optRefined.reliabilityMap,[99 99.9]);

pAlt = scatter(ax2, ...
    alternative.PV_kW,alternative.Battery_kWh, ...
    85,'s','filled', ...
    'MarkerFaceColor',gold, ...
    'MarkerEdgeColor',dark, ...
    'LineWidth',1.1);

pRec = scatter(ax2, ...
    recommended.PV_kW,recommended.Battery_kWh, ...
    145,'p','filled', ...
    'MarkerFaceColor','w', ...
    'MarkerEdgeColor',dark, ...
    'LineWidth',1.5);

xlabel(ax2,'PV capacity (kWp)');
ylabel(ax2,'Nominal battery capacity (kWh)');

title(ax2,'(b) Refined High-Reliability Design Space');

xlim(ax2,[min(optRefined.pvSizes_kW) ...
          max(optRefined.pvSizes_kW)]);

ylim(ax2,[min(optRefined.batterySizes_kWh) ...
          max(optRefined.batterySizes_kWh)]);

xticks(ax2,90:20:190);
yticks(ax2,200:100:700);

lg = legend(ax2,[pAlt pRec], ...
    {['99.9% optimum: ' alternativeLabel], ...
     ['Recommended: ' recommendedLabel]}, ...
    'Location','northoutside', ...
    'Orientation','horizontal');

formatLegend(lg);
formatAxes(ax2);

ax2.XGrid = 'off';
ax2.YGrid = 'off';

exportFigure(f,figureFolder,'Fig05_Reliability_Map');

%% Figure 6: Cost-reliability Pareto frontier

[~,order] = sortrows( ...
    [designs.CAPEX_USD designs.Unmet_kWh], ...
    [1 2]);

bestUnmet = inf;
keep = false(height(designs),1);

for k = 1:numel(order)

    currentIndex = order(k);

    if designs.Unmet_kWh(currentIndex) < bestUnmet-1e-7

        keep(currentIndex) = true;

        bestUnmet = designs.Unmet_kWh(currentIndex);

    end

end

pareto = sortrows(designs(keep,:),'CAPEX_USD');

f = newFigure(1450,1050);

layout = tiledlayout(f,2,1, ...
    'TileSpacing','loose', ...
    'Padding','loose');

%% Figure 6a: Complete design space

ax1 = nexttile(layout);

pAll = scatter(ax1, ...
    designs.CAPEX_USD/1000, ...
    designs.Unmet_kWh/1000, ...
    9,[0.82 0.84 0.86],'filled');

hold(ax1,'on');

pPareto = plot(ax1, ...
    pareto.CAPEX_USD/1000, ...
    pareto.Unmet_kWh/1000, ...
    '-o','Color',navy, ...
    'LineWidth',1.6, ...
    'MarkerSize',3, ...
    'MarkerFaceColor',navy);

pAlt = scatter(ax1, ...
    alternative.CAPEX_USD/1000, ...
    alternative.Unmet_kWh/1000, ...
    80,'s','filled', ...
    'MarkerFaceColor',gold, ...
    'MarkerEdgeColor',dark);

pRec = scatter(ax1, ...
    recommended.CAPEX_USD/1000, ...
    recommended.Unmet_kWh/1000, ...
    130,'p','filled', ...
    'MarkerFaceColor',teal, ...
    'MarkerEdgeColor',dark);

xlabel(ax1,'Estimated CAPEX (thousand USD)');
ylabel(ax1,'Annual unmet demand (MWh)');

title(ax1,'(a) Complete Cost-Reliability Design Space');

xlim(ax1,[0 1.03*max(designs.CAPEX_USD)/1000]);

ylim(ax1,[-0.5 1.05*max(designs.Unmet_kWh)/1000]);

lg = legend(ax1,[pAll pPareto pAlt pRec], ...
    {'Evaluated configurations','Pareto frontier', ...
     '99.9% optimum','Recommended design'}, ...
    'Location','northoutside', ...
    'Orientation','horizontal', ...
    'NumColumns',4);

formatLegend(lg);
formatAxes(ax1);

%% Figure 6b: High-reliability region

ax2 = nexttile(layout);

pAll = scatter(ax2, ...
    designs.CAPEX_USD/1000, ...
    designs.Unmet_kWh, ...
    12,[0.82 0.84 0.86],'filled');

hold(ax2,'on');

pPareto = plot(ax2, ...
    pareto.CAPEX_USD/1000, ...
    pareto.Unmet_kWh, ...
    '-o','Color',navy, ...
    'LineWidth',1.6, ...
    'MarkerSize',3, ...
    'MarkerFaceColor',navy);

maximumUnmet = ...
    sens.recommendedStorage.annualDemand_kWh*0.001;

pTarget = yline(ax2,maximumUnmet,'--', ...
    'Color',red,'LineWidth',1.3);

pAlt = scatter(ax2, ...
    alternative.CAPEX_USD/1000, ...
    alternative.Unmet_kWh, ...
    85,'s','filled', ...
    'MarkerFaceColor',gold, ...
    'MarkerEdgeColor',dark, ...
    'LineWidth',1.1);

pRec = scatter(ax2, ...
    recommended.CAPEX_USD/1000, ...
    recommended.Unmet_kWh, ...
    145,'p','filled', ...
    'MarkerFaceColor',teal, ...
    'MarkerEdgeColor',dark, ...
    'LineWidth',1.1);

xlabel(ax2,'Estimated CAPEX (thousand USD)');
ylabel(ax2,'Annual unmet demand (kWh)');

title(ax2,'(b) High-Reliability Design Region');

lowerCost = max(0, ...
    sens.finalDesigns.CAPEX_USD(2)/1000-25);

upperCost = recommended.CAPEX_USD/1000+45;

xlim(ax2,[lowerCost upperCost]);

ylim(ax2,[-35 ...
    1.2*sens.finalDesigns.Unmet_kWh(2)]);

lg = legend(ax2,[pAll pPareto pTarget pAlt pRec], ...
    {'Evaluated configurations', ...
     'Pareto frontier', ...
     sprintf('99.9%% constraint: %.1f kWh',maximumUnmet), ...
     sprintf('99.9%% optimum: $%.0fk', ...
             alternative.CAPEX_USD/1000), ...
     sprintf('Recommended: $%.0fk', ...
             recommended.CAPEX_USD/1000)}, ...
    'Location','northoutside', ...
    'Orientation','horizontal', ...
    'NumColumns',3);

formatLegend(lg);
formatAxes(ax2);

exportFigure(f,figureFolder,'Fig06_Pareto_Frontier');

%% Figure 7: Annual energy distribution

% All configurations use cyclic annual SOC conditions.

energy = [
    b.annualServed_kWh, ...
    b.annualBatteryLoss_kWh, ...
    b.annualCurtailed_kWh;

    alternative.Served_kWh, ...
    alternative.BatteryLoss_kWh, ...
    alternative.Curtailed_kWh;

    r.annualServed_kWh, ...
    r.annualBatteryLoss_kWh, ...
    r.annualCurtailed_kWh
]/1000;

generation = [
    b.annualGeneration_kWh;
    alternative.Generation_kWh;
    r.annualGeneration_kWh
]/1000;

assert(all(abs(sum(energy,2)-generation) < 1e-5), ...
    'Annual energy distribution does not balance.');

curtailmentPct = 100*energy(:,3)./generation;

f = newFigure(1250,800);
ax = axes(f);

% Set bar width separately to avoid argument-order errors.

h = bar(ax,1:3,energy,'stacked');

h(1).BarWidth = 0.58;

h(1).FaceColor = teal;
h(2).FaceColor = gray;
h(3).FaceColor = gold;

for k = 1:numel(h)

    h(k).EdgeColor = 'none';

end

hold(ax,'on');

pDemand = yline(ax,r.annualDemand_kWh/1000,'--', ...
    'Color',dark, ...
    'LineWidth',1.25);

for k = 1:3

    text(ax,k,generation(k)+0.025*max(generation), ...
        sprintf('%.2f MWh',generation(k)), ...
        'HorizontalAlignment','center', ...
        'VerticalAlignment','bottom', ...
        'FontName','Arial', ...
        'FontSize',11, ...
        'FontWeight','bold', ...
        'Color',dark);

    labelPosition = sum(energy(k,1:2)) + energy(k,3)/2;

    text(ax,k,labelPosition, ...
        sprintf('%.1f%% curtailed',curtailmentPct(k)), ...
        'HorizontalAlignment','center', ...
        'VerticalAlignment','middle', ...
        'FontName','Arial', ...
        'FontSize',10.5, ...
        'FontWeight','normal', ...
        'Color',dark);

end

xticks(ax,1:3);

xticklabels(ax,{ ...
    sprintf('35 kWp / 120 kWh (%.1f%% curtailed)', ...
        curtailmentPct(1)), ...
    alternativeLabel, ...
    recommendedLabel});

xlim(ax,[0.4 3.6]);

ylim(ax,[0 1.17*max(generation)]);

xlabel(ax,'System configuration');
ylabel(ax,'Annual electrical energy (MWh)');

title(ax,'Annual Photovoltaic Energy Distribution');

subtitle(ax,'Comparison of baseline and high-reliability designs');

lg = legend(ax,[h(:); pDemand], ...
    {'Served community demand', ...
     'Battery conversion losses', ...
     'Curtailed generation', ...
     'Annual community demand'}, ...
    'Location','northoutside', ...
    'Orientation','horizontal', ...
    'NumColumns',2);

formatLegend(lg);
formatAxes(ax);

ax.XGrid = 'off';

exportFigure(f,figureFolder, ...
    'Fig07_Energy_Distribution');

%% Figure 8: Operational sensitivity

s = sens.operational;

lowCost = s(s.DesignTarget_pct == 99.9,:);
highReliability = s(s.DesignTarget_pct == 100,:);

assert(isequal(lowCost.Scenario, ...
    highReliability.Scenario), ...
    'Operational sensitivity scenarios are misaligned.');

values = [lowCost.Unmet_kWh ...
          highReliability.Unmet_kWh];

scenarioLabels = cellstr(lowCost.Scenario);

scenarioLabels = strrep(scenarioLabels, ...
    'Ambient temperature +5 C', ...
    'Ambient temperature +5°C');

scenarioLabels = strrep(scenarioLabels, ...
    'Reduced battery efficiency', ...
    'Battery efficiency: 90% each way');

f = newFigure(1450,850);
ax = axes(f);

h = barh(ax,values,'grouped');

h(1).FaceColor = blue;
h(2).FaceColor = teal;

h(1).EdgeColor = 'none';
h(2).EdgeColor = 'none';

yticks(ax,1:height(lowCost));

yticklabels(ax,scenarioLabels);

set(ax,'YDir','reverse');

xlabel(ax,'Annual unmet electricity demand (kWh)');

title(ax,'Operational Sensitivity of High-Reliability Designs');

maxValue = max(values(:));

xlim(ax,[0 1.18*maxValue]);

lg = legend(ax,h, ...
    {alternativeLabel,recommendedLabel}, ...
    'Location','northoutside', ...
    'Orientation','horizontal');

formatLegend(lg);
formatAxes(ax);

ax.YGrid = 'off';

% No numeric bar-end labels are shown in order to keep the
% operational sensitivity figure visually clean. The values
% are read directly from the axis scale.

exportFigure(f,figureFolder, ...
    'Fig08_Operational_Sensitivity');

%% Figure 9: Economic sensitivity

e = sens.economic;

e = e(e.Target_pct == 100,:);

baseCost = recommended.CAPEX_USD;

costDifference = (e.CAPEX_USD-baseCost)/1000;

[costDifference,order] = sort(costDifference);

costLabels = cellstr(e.CostScenario(order));

f = newFigure(1350,750);
ax = axes(f);

h = barh(ax,costDifference, ...
    'FaceColor','flat', ...
    'EdgeColor','none');

h.BarWidth = 0.62;

for k = 1:numel(costDifference)

    if costDifference(k) < 0

        h.CData(k,:) = teal;

    elseif costDifference(k) > 0

        h.CData(k,:) = red;

    else

        h.CData(k,:) = gray;

    end

end

hold(ax,'on');

xline(ax,0,'-','Color',dark,'LineWidth',1);

yticks(ax,1:height(e));
yticklabels(ax,costLabels);

xlabel(ax,'Change in minimum CAPEX (thousand USD)');

title(ax,'Optimized Capital Cost Sensitivity');

subtitle(ax,sprintf( ...
    '100%% modeled reliability constraint | Baseline CAPEX: $%.0f,000', ...
    baseCost/1000));

axisLimit = ceil( ...
    max(abs(costDifference))*1.25/20)*20;

axisLimit = max(axisLimit,20);

xlim(ax,[-axisLimit axisLimit]);

xticks(ax,-axisLimit:20:axisLimit);

formatAxes(ax);

ax.YGrid = 'off';

labelOffset = 0.025*axisLimit;

for k = 1:numel(costDifference)

    v = costDifference(k);

    if v < 0

        text(ax,v-labelOffset,k, ...
            sprintf('%+.1f',v), ...
            'HorizontalAlignment','right', ...
            'VerticalAlignment','middle', ...
            'FontName','Arial', ...
            'FontSize',11, ...
            'Color',dark);

    else

        text(ax,v+labelOffset,k, ...
            sprintf('%+.1f',v), ...
            'HorizontalAlignment','left', ...
            'VerticalAlignment','middle', ...
            'FontName','Arial', ...
            'FontSize',11, ...
            'Color',dark);

    end

end

exportFigure(f,figureFolder, ...
    'Fig09_Economic_Sensitivity');

%% Verify figure exports

pngFiles = dir(fullfile(figureFolder,'Fig*.png'));
pdfFiles = dir(fullfile(figureFolder,'Fig*.pdf'));
figFiles = dir(fullfile(figureFolder,'Fig*.fig'));

assert(numel(pngFiles) >= 9, ...
    'One or more PNG exports are missing.');

assert(numel(pdfFiles) >= 9, ...
    'One or more PDF exports are missing.');

assert(numel(figFiles) >= 9, ...
    'One or more MATLAB figure files are missing.');

%% Summary

fprintf('\nTechnical Figure Generation\n\n');

fprintf('Figures generated: 9\n');
fprintf('Export formats: PNG, PDF, FIG\n');
fprintf('PNG resolution: 300 DPI\n');

fprintf('PNG files found: %d\n',numel(pngFiles));
fprintf('PDF files found: %d\n',numel(pdfFiles));
fprintf('FIG files found: %d\n',numel(figFiles));

fprintf('\nOutput directory:\n%s\n',figureFolder);

fprintf('\nFigure generation: COMPLETE\n\n');

end

%% Local function: Create figure

function f = newFigure(width,height)

f = figure( ...
    'Color','w', ...
    'Units','pixels', ...
    'Position',[50 50 width height], ...
    'InvertHardcopy','off');

end

%% Local function: Format axes

function formatAxes(ax)

set(ax, ...
    'FontName','Arial', ...
    'FontSize',11, ...
    'LineWidth',0.8, ...
    'TickDir','out', ...
    'TickLength',[0.006 0.006], ...
    'Box','off', ...
    'Color','w', ...
    'XColor',[0.18 0.18 0.18], ...
    'YColor',[0.18 0.18 0.18], ...
    'GridColor',[0.35 0.35 0.35], ...
    'GridAlpha',0.10, ...
    'Layer','top');

ax.Title.FontSize = 14;
ax.Title.FontWeight = 'bold';

ax.Subtitle.FontSize = 11;
ax.Subtitle.FontWeight = 'normal';

ax.XLabel.FontSize = 12;
ax.YLabel.FontSize = 12;

ax.XLabel.FontWeight = 'normal';
ax.YLabel.FontWeight = 'normal';

grid(ax,'on');

if ~isempty(ax.Toolbar)

    ax.Toolbar.Visible = 'off';

end

end

%% Local function: Format legend

function formatLegend(lg)

% Consistent legend formatting across technical figures.

lg.Box = 'off';
lg.FontName = 'Arial';
lg.FontSize = 11;
lg.FontWeight = 'normal';
lg.Color = 'none';
lg.TextColor = [0.18 0.18 0.18];
lg.Interpreter = 'none';
lg.AutoUpdate = 'off';

% Standardize symbol and line sample dimensions.
lg.ItemTokenSize = [24 12];

% Organize legend entries into balanced rows.
nEntries = numel(lg.String);

lg.Orientation = 'horizontal';

if nEntries <= 3

    lg.NumColumns = nEntries;

elseif nEntries == 4

    lg.NumColumns = 2;

elseif nEntries <= 6

    lg.NumColumns = 3;

else

    lg.NumColumns = 4;

end

lg.Location = 'northoutside';

end

%% Local function: Reliability map

function drawReliabilityMap(ax,pvSizes,batterySizes,R,levels)

assert(isequal(size(R), ...
    [numel(batterySizes),numel(pvSizes)]), ...
    'Reliability grid dimensions are inconsistent.');

% Convert energy served to percentage of unmet demand.

unmetPct = max(0,100-R);

% Cap displayed values at the upper color scale limit.
% Physical reliability contours use the uncapped data.

unmetDisplay = min(unmetPct,levels(end));

% Transform the physical values into evenly spaced
% color coordinates. This preserves legibility near zero.

colorCoordinates = 0:numel(levels)-1;

Z = interp1(levels,colorCoordinates, ...
    unmetDisplay,'linear');

contourf(ax,pvSizes,batterySizes,Z, ...
    linspace(0,colorCoordinates(end),50), ...
    'LineColor','none');

% Sequential palette: low unmet demand is light;
% high unmet demand is dark.

anchorColors = [
    0.96 0.96 0.87;
    0.78 0.88 0.80;
    0.52 0.74 0.70;
    0.27 0.57 0.62;
    0.16 0.36 0.49;
    0.09 0.19 0.32
];

colorMap = interp1( ...
    linspace(0,1,size(anchorColors,1)), ...
    anchorColors,linspace(0,1,256),'linear');

colormap(ax,colorMap);

clim(ax,[0 colorCoordinates(end)]);

cb = colorbar(ax,'eastoutside');

cb.Ticks = colorCoordinates;

tickLabels = arrayfun( ...
    @(v) sprintf('%g',v), ...
    levels,'UniformOutput',false);

% Identify saturation at the maximum displayed value.

tickLabels{end} = sprintf('≥%g',levels(end));

cb.TickLabels = tickLabels;

cb.FontName = 'Arial';
cb.FontSize = 10;
cb.TickDirection = 'out';
cb.LineWidth = 0.7;

cb.Label.String = 'Annual unmet demand (%)';
cb.Label.FontName = 'Arial';
cb.Label.FontSize = 12;
cb.Label.FontWeight = 'normal';

end

%% Local function: Reliability contours

function drawReliabilityContours(ax,pvSizes,batterySizes,R,levels)

% Draw contours separately using the original physical
% reliability values rather than transformed colors.

for k = 1:numel(levels)

    level = levels(k);

    if level < min(R(:)) || level > max(R(:))

        continue

    end

    if level == 99.9

        lineColor = [0.08 0.08 0.08];
        lineWidth = 1.5;
        lineStyle = '-';

    elseif level == 99

        lineColor = [0.22 0.22 0.22];
        lineWidth = 1.2;
        lineStyle = '--';

    else

        lineColor = [0.30 0.30 0.30];
        lineWidth = 1.0;
        lineStyle = ':';

    end

    [C,h] = contour(ax,pvSizes,batterySizes,R, ...
        [level level], ...
        'LineColor',lineColor, ...
        'LineWidth',lineWidth, ...
        'LineStyle',lineStyle);

    % Large label spacing prevents repeated labels
    % from cluttering the reliability contours.

    if ~isempty(C)

        clabel(C,h, ...
            'Color',lineColor, ...
            'FontName','Arial', ...
            'FontSize',10, ...
            'FontWeight','normal', ...
            'LabelSpacing',650);

    end

end

end

%% Local function: Export figure

function exportFigure(f,folder,name)

% Prevent interactive toolbars from appearing in exports.

axs = findall(f,'Type','axes');

for k = 1:numel(axs)

    if ~isempty(axs(k).Toolbar)

        axs(k).Toolbar.Visible = 'off';

    end

end

drawnow;

pngPath = fullfile(folder,[name '.png']);
pdfPath = fullfile(folder,[name '.pdf']);
figPath = fullfile(folder,[name '.fig']);

exportgraphics(f,pngPath, ...
    'Resolution',300, ...
    'BackgroundColor','white');

exportgraphics(f,pdfPath, ...
    'ContentType','vector', ...
    'BackgroundColor','white');

savefig(f,figPath);

assert(isfile(pngPath),'PNG export failed.');
assert(isfile(pdfPath),'PDF export failed.');
assert(isfile(figPath),'MATLAB FIG export failed.');

fprintf('Exported: %s\n',name);

end