%% COST AND CO2 STUDY OVER 20 YEARS
% Off-grid PV system compared with a diesel generator.
% Simple calculation without discounting (constant prices).
% Indicative prices in Morocco, December 2026.
clear; clc; close all;

N     = 20;                    % study period (years)
E_yr  = 1.46*365;              % energy used per year (kWh)
E_tot = E_yr*N;                % energy over 20 years (kWh)

%% PV system (MAD)
PV_invest      = 26500;        % complete installation (middle of the 25,000-28,000 budget)
PV_battery2    = 16000;        % new lithium battery after 15 years (6,000 cycles)
PV_inverter2   = 2000;         % new inverter after 10 years
PV_maintenance = 300;          % cleaning and inspection (MAD/year)

%% Diesel generator (MAD)
GE_purchase    = 7000;         % diesel generator 2-3 kVA
GE_life        = 5;            % lifetime (years) -> 4 purchases in 20 years
fuel_per_kWh   = 0.8;          % litres per kWh (small generator running at low load)
fuel_price     = 15;           % MAD/litre (December 2026)
GE_maintenance = 1000;         % oil changes, filters (MAD/year)
L_yr           = E_yr*fuel_per_kWh;             % litres of diesel per year
GE_fuel        = L_yr*fuel_price;               % fuel cost per year

%% Cumulative costs year by year
yr = 0:N;
cost_PV = PV_invest + PV_maintenance*yr + PV_inverter2*(yr>=10) + PV_battery2*(yr>=15);
nb_purchases = 1 + floor(max(yr-1,0)/GE_life);  % a new generator every 5 years
cost_GE = GE_purchase*nb_purchases + (GE_fuel + GE_maintenance)*yr;

payback = yr(find(cost_PV <= cost_GE, 1));

%% Results
fprintf('===== TOTAL COST OVER %d YEARS =====\n', N);
fprintf('PV system        : %6.0f MAD  -> %.1f MAD/kWh\n', cost_PV(end), cost_PV(end)/E_tot);
fprintf('Diesel generator : %6.0f MAD  -> %.1f MAD/kWh\n', cost_GE(end), cost_GE(end)/E_tot);
fprintf('Diesel costs %.1f times more than PV over %d years\n', cost_GE(end)/cost_PV(end), N);
fprintf('PV pays for itself after about %d years\n\n', payback);

%% Environment
fCO2 = 2.68;                                    % kg of CO2 per litre of diesel burnt
fprintf('===== CO2 AVOIDED =====\n');
fprintf('Diesel avoided : %.0f litres/year\n', L_yr);
fprintf('CO2 avoided    : %.0f kg/year, or %.1f tonnes over %d years\n', L_yr*fCO2, L_yr*fCO2*N/1000, N);

%% Plot
figure('Name','Cost study');
plot(yr, cost_GE/1000, 'r-o', yr, cost_PV/1000, 'g-s', 'LineWidth', 1.8); grid on;
xlabel('Years'); ylabel('Cumulative cost (thousand MAD)');
legend('Diesel generator','PV system','Location','northwest');
title(sprintf('Cumulative cost over %d years: PV pays for itself after %d years', N, payback));
