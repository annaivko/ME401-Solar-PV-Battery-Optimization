% ME 401 | Engineering Systems and Applications
% Anna Ivko | Fall 2026

% Import and validate hourly NSRDB weather data for Kayenta, AZ.
% Dataset: TMY-2025

% AI documentation: ChatGPT assisted with validation logic and code organization. 

% AI-assisted implementations were independently verified
% by the author through analytical calculations, numerical
% testing, and engineering consistency checks.

function weather = loadWeatherData(filename)

%% Locate data

if nargin == 0
    projectFolder = fileparts(mfilename('fullpath'));
    files = dir(fullfile(projectFolder, '*.csv'));

    assert(numel(files) == 1, ...
        'Specify the weather CSV filename.');

    filename = fullfile(files(1).folder, files(1).name);
end

assert(isfile(filename), 'Weather file not found.');

%% Import data

opts = detectImportOptions(filename, ...
    'NumHeaderLines', 2, ...
    'VariableNamingRule', 'preserve');

raw = readtable(filename, opts);
n = height(raw);

%% Site parameters

weather.latitude = 36.73;
weather.longitude = -110.26;
weather.elevation_m = 1745;
weather.utcOffset_h = -7;
weather.dt_h = 1;
weather.nHours = n;

%% Time conversion

% Assign a common non-leap year to the TMY records.
timeUTC = datetime(2025 * ones(n,1), ...
    raw.Month, raw.Day, raw.Hour, raw.Minute, zeros(n,1));

% Convert UTC to local standard time.
weather.timeUTC = timeUTC;
weather.timeLocal = timeUTC + hours(weather.utcOffset_h);
weather.sourceYear = raw.Year;

%% Environmental variables

weather.temperature_C = raw.Temperature;
weather.GHI_Wm2 = raw.GHI;
weather.DNI_Wm2 = raw.DNI;
weather.DHI_Wm2 = raw.DHI;
weather.windSpeed_ms = raw.("Wind Speed");
weather.zenith_deg = raw.("Solar Zenith Angle");

%% Data validation

assert(n == 8760, ...
    'Incorrect number of hourly observations.');

assert(all(hours(diff(timeUTC)) == 1), ...
    'Discontinuous timestamps.');

values = [weather.temperature_C, ...
          weather.GHI_Wm2, ...
          weather.DNI_Wm2, ...
          weather.DHI_Wm2, ...
          weather.windSpeed_ms, ...
          weather.zenith_deg];

assert(all(isfinite(values(:))), ...
    'Missing or nonfinite weather data.');

assert(all(all(values(:,2:5) >= 0)), ...
    'Negative irradiance or wind speed.');

assert(all(weather.zenith_deg >= 0 & ...
           weather.zenith_deg <= 180), ...
    'Invalid solar zenith angle.');

%% Annual resource statistics

weather.annualGHI_kWhm2 = ...
    sum(weather.GHI_Wm2) * weather.dt_h / 1000;

weather.meanTemperature_C = mean(weather.temperature_C);
weather.minTemperature_C = min(weather.temperature_C);
weather.maxTemperature_C = max(weather.temperature_C);
weather.meanWindSpeed_ms = mean(weather.windSpeed_ms);

%% Summary

fprintf('\nWeather Data Summary | Kayenta, AZ\n\n');
fprintf('Dataset: NSRDB TMY-2025\n');
fprintf('Latitude: %.2f deg\n', weather.latitude);
fprintf('Longitude: %.2f deg\n', weather.longitude);
fprintf('Elevation: %.0f m\n', weather.elevation_m);
fprintf('Observations: %d\n', n);
fprintf('Annual GHI: %.2f kWh/m^2\n', weather.annualGHI_kWhm2);
fprintf('Mean temperature: %.2f C\n', weather.meanTemperature_C);
fprintf('Minimum temperature: %.2f C\n', weather.minTemperature_C);
fprintf('Maximum temperature: %.2f C\n', weather.maxTemperature_C);
fprintf('Mean wind speed: %.2f m/s\n', weather.meanWindSpeed_ms);
fprintf('Missing values: 0\n');
fprintf('Data validation: PASSED\n\n');

end