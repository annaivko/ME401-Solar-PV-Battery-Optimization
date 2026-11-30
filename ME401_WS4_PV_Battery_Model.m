%% ME 401 | WS4 preliminary solar PV + battery storage model
% AI-assisted implementation of the student-defined solar/battery model.
% IMPORTANT: Synthetic seven-day inputs. Not site-validated Kayenta data.
% MATLAB R2016b+ (local functions at end of script). No toolboxes required.
clear; clc; close all;

%% Inputs and documented preliminary assumptions
p.dt_h = 1;
p.days = 7;
p.etaCharge = 0.95;
p.etaDischarge = 0.95;
p.socMin = 0.10;
p.socMax = 0.90;
p.socInitial = 0.50;
p.pvDerate = 0.82;
p.battPowerRatio = 0.50;   % kW maximum charge/discharge per kWh nominal capacity

hours = (0:p.days*24-1)';
hod = mod(hours,24);
cloudFactors = [1.00 0.90 0.65 1.00 0.45 0.85 1.00];
sunProfile = max(0,sin(pi*(hod-6)/12));
irradiance_Wm2 = 900 .* sunProfile .* cloudFactors(floor(hours/24)+1)';

% Hypothetical community: 10 homes at 18 kWh/home/day, not observed demand.
shape = 0.72 + 0.28*cos(2*pi*(hod-19)/24) + ...
        0.16*exp(-0.5*((hod-7)/2).^2);
load_kW = 10*18*shape/sum(shape(1:24));

% Each row: [rated PV kW, nominal battery kWh]
scenarios = [15 40; 25 80; 35 120];
nScenario = size(scenarios,1);
results = cell(nScenario,1);
served_pct = zeros(nScenario,1);
unmet_kWh = zeros(nScenario,1);
curtailed_kWh = zeros(nScenario,1);

%% Hourly simulation and scenario comparison
for k=1:nScenario
    results{k} = simulatePVStorage(scenarios(k,1), scenarios(k,2), ...
        irradiance_Wm2, load_kW, p);
    served_pct(k) = results{k}.energyServedPct;
    unmet_kWh(k) = sum(results{k}.unmet_kWh);
    curtailed_kWh(k) = sum(results{k}.curtailed_kWh);
end

fprintf('ME 401 PRELIMINARY PV + BATTERY SIMULATION (MATLAB)\n');
fprintf('Synthetic input data: 168 hours; NOT measured Kayenta data.\n');
fprintf('Community load: %.1f kWh over %d days.\n\n',sum(load_kW)*p.dt_h,p.days);
summary = table(scenarios(:,1),scenarios(:,2),served_pct,unmet_kWh,curtailed_kWh, ...
    'VariableNames',{'PV_kW','Battery_kWh','EnergyServed_percent','Unmet_kWh','Curtailed_kWh'});
disp(summary);

%% Plot middle configuration (25 kW PV / 80 kWh battery)
r = results{2};
f = figure('Color','w','Position',[100 100 1000 660]);
subplot(2,1,1);
plot(hours,load_kW,'LineWidth',1.7); hold on;
plot(hours,r.generation_kW,'LineWidth',1.7);
grid on; ylabel('Electrical power (kW)');
title('Preliminary 7-day PV/battery simulation | 25 kW PV / 80 kWh battery');
legend('Community demand','PV generation','Location','best');
subplot(2,1,2);
plot((0:numel(hours))',100*r.stored_kWh/scenarios(2,2),'LineWidth',1.7); hold on;
yline(100*p.socMin,'--','Minimum SOC');
yline(100*p.socMax,':','Maximum SOC');
grid on; xlabel('Elapsed simulation time (hours)');
ylabel('Battery state of charge (%)'); ylim([0 100]);
sgtitle('Illustrative synthetic data — not a site-specific feasibility result');
exportgraphics(f,'ME401_WS4_MATLAB_output.png','Resolution',180);
writetable(summary,'ME401_WS4_MATLAB_results.csv');
fprintf('Saved ME401_WS4_MATLAB_output.png and ME401_WS4_MATLAB_results.csv\n');

%% Battery dispatch / hourly energy conservation
function r = simulatePVStorage(pv_kW,battery_kWh,irradiance_Wm2,load_kW,p)
    n = numel(load_kW);
    assert(numel(irradiance_Wm2)==n && n>0,'Inputs must be aligned and nonempty');
    assert(all(isfinite(irradiance_Wm2)) && all(irradiance_Wm2>=0));
    assert(all(isfinite(load_kW)) && all(load_kW>=0));
    assert(pv_kW>=0 && battery_kWh>0,'PV must be nonnegative; battery positive');
    assert(0<p.etaCharge && p.etaCharge<=1 && 0<p.etaDischarge && p.etaDischarge<=1);
    assert(0<=p.socMin && p.socMin<=p.socInitial && ...
           p.socInitial<=p.socMax && p.socMax<=1);

    generation_kW = pv_kW .* irradiance_Wm2 / 1000 * p.pvDerate;
    stored_kWh = zeros(n+1,1);
    stored_kWh(1) = p.socInitial*battery_kWh;
    charged_kWh = zeros(n,1); discharged_kWh = zeros(n,1);
    unmet_kWh = zeros(n,1); curtailed_kWh = zeros(n,1);
    powerLimit_kWh = p.battPowerRatio*battery_kWh*p.dt_h;

    for t=1:n
        net_kWh = (generation_kW(t)-load_kW(t))*p.dt_h;
        if net_kWh>=0
            room_kWh = max(0,(p.socMax*battery_kWh-stored_kWh(t))/p.etaCharge);
            charged_kWh(t) = min([net_kWh,powerLimit_kWh,room_kWh]);
            curtailed_kWh(t) = net_kWh-charged_kWh(t);
            stored_kWh(t+1) = stored_kWh(t)+p.etaCharge*charged_kWh(t);
        else
            deficit_kWh = -net_kWh;
            available_kWh = max(0,(stored_kWh(t)-p.socMin*battery_kWh)*p.etaDischarge);
            discharged_kWh(t) = min([deficit_kWh,powerLimit_kWh,available_kWh]);
            unmet_kWh(t) = deficit_kWh-discharged_kWh(t);
            stored_kWh(t+1) = stored_kWh(t)-discharged_kWh(t)/p.etaDischarge;
        end
    end

    tol = 1e-8;
    assert(all(stored_kWh>=p.socMin*battery_kWh-tol));
    assert(all(stored_kWh<=p.socMax*battery_kWh+tol));
    busResidual_kWh = generation_kW*p.dt_h + discharged_kWh + unmet_kWh ...
                     -load_kW*p.dt_h -charged_kWh-curtailed_kWh;
    assert(max(abs(busResidual_kWh))<tol,'Electrical bus energy balance failed');
    storedResidual_kWh = diff(stored_kWh) - ...
                          (p.etaCharge*charged_kWh-discharged_kWh/p.etaDischarge);
    assert(max(abs(storedResidual_kWh))<tol,'Battery state energy balance failed');

    r = struct('generation_kW',generation_kW,'stored_kWh',stored_kWh, ...
        'unmet_kWh',unmet_kWh,'curtailed_kWh',curtailed_kWh, ...
        'charged_kWh',charged_kWh,'discharged_kWh',discharged_kWh, ...
        'energyServedPct',100*(1-sum(unmet_kWh)/(sum(load_kW)*p.dt_h)));
end
