%% HOUR-BY-HOUR ENERGY BALANCE - 4 days of December in Azilal
% Day 1 sunny, days 2 and 3 very cloudy, day 4 sunny.
% Shows the battery state of charge (SOC) and checks the autonomy.
% Time step: 15 minutes. The model is deliberately simple.
clear; clc; close all;

%% System parameters (from sizing.m)
Pc      = 765;      % peak power of the panels (Wp)
k_pv    = 0.85;     % losses on the panel side: temperature, dust, cables, MPPT
eta_inv = 0.90;     % inverter efficiency
eta_bat = 0.95;     % battery charging efficiency
E_bat   = 48*100;   % battery capacity (Wh): 48 V x 100 Ah
SOC_min = 20;       % maximum discharge 80 % -> never below 20 %
SOC0    = 60;       % charge at the start of the simulation (%)

%% Solar irradiation (tilted 45 deg, facing south)
% PVGIS: 6.29 kWh/m2/day on average in December. Cloudy days: 1.5 kWh/m2/day.
H_day = [6.29 1.5 1.5 6.29];           % kWh/m2 for each of the 4 days
sunrise = 7.4; sunset = 17.4;          % approximate solar hours on 21 December (~10 h of daylight)
dt = 0.25;                             % time step (h)
t  = 0:dt:4*24-dt;                     % 4 days
h  = mod(t,24);                        % hour of the day
day = floor(t/24) + 1;

shape = zeros(size(t));                % half-sine profile between sunrise and sunset
ok = h > sunrise & h < sunset;
shape(ok) = sin(pi*(h(ok)-sunrise)/(sunset-sunrise));
area_1d = sum(shape(day==1))*dt;       % so that the integral over one day = 1
G = 1000 * H_day(day) .* shape / area_1d;  % irradiance (W/m2)
P_pv = Pc * G/1000 * k_pv;             % power produced (W)

%% Consumption hour by hour (total = 1460 Wh/day)
P_load = zeros(size(t));
P_load = P_load + 25;                                   % refrigerator: 100 W x 25 % of the time
P_load = P_load + 56  * (h>=18 & h<23);                 % 8 LED lamps x 7 W, 18h-23h
P_load = P_load + 40  * (h>=19 & h<23);                 % television, 19h-23h
P_load = P_load + 20  * (h>=20 & h<24);                 % 4 chargers x 5 W, 20h-24h
P_load = P_load + 50  * (h>=19 & h<22);                 % computer + router, 19h-22h
P_load = P_load + 300 * (h>=11 & h<11.5);               % pump, 30 min at 11h (full sun)
P_load = P_load + 10  * ((h>=7 & h<9) | (h>=12 & h<14));% radio
fprintf('Consumption per day: %.0f Wh\n', sum(P_load(day==1))*dt);

%% Battery simulation
SOC = zeros(size(t)); SOC(1) = SOC0;
E_lost = 0; E_missing = 0;
for k = 1:numel(t)-1
    P_dc = P_load(k)/eta_inv;                 % what the battery and the panels must supply
    surplus = P_pv(k) - P_dc;                 % >0: charging, <0: discharging
    if surplus > 0
        dE = surplus*eta_bat*dt;
    else
        dE = surplus*dt;
    end
    E = SOC(k)/100*E_bat + dE;
    if E > E_bat,               E_lost = E_lost + (E-E_bat); E = E_bat; end
    if E < SOC_min/100*E_bat,   E_missing = E_missing + (SOC_min/100*E_bat - E); E = SOC_min/100*E_bat; end
    SOC(k+1) = E/E_bat*100;
end

for j = 1:4
    fprintf('Day %d: production %.0f Wh, minimum SOC %.0f %%\n', j, sum(P_pv(day==j))*dt, min(SOC(day==j)));
end
fprintf('Missing energy over the 4 days: %.0f Wh (0 = the house never ran out of power)\n', E_missing);

%% Plots
figure('Name','4-day balance','Position',[100 100 1000 650]);
subplot(2,1,1);
area(t, P_pv, 'FaceColor',[1 0.75 0.2], 'EdgeColor','none'); hold on;
plot(t, P_load, 'b', 'LineWidth', 1.2); grid on;
ylabel('Power (W)'); xlim([0 96]); set(gca,'XTick',0:6:96);
legend('Panel production','House consumption','Location','northeast');
title('Azilal, December: day 1 sunny, days 2-3 cloudy, day 4 sunny');
subplot(2,1,2);
plot(t, SOC, 'Color',[0 0.5 0], 'LineWidth', 2); hold on;
plot([0 96],[SOC_min SOC_min],'r--','LineWidth',1.2); grid on;
ylabel('Battery charge SOC (%)'); xlabel('Time (hours)');
ylim([0 100]); xlim([0 96]); set(gca,'XTick',0:6:96);
legend('State of charge','20 % limit (80 % discharge)','Location','southeast');
