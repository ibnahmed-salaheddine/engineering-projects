%% SIZING - Off-grid PV supply for a rural house (Azilal, Morocco)
% Run this script to print every step of the calculation and to plot
% the monthly solar irradiation of Azilal (PVGIS data).
clear; clc; close all;

%% 1) Energy needs of the house
names  = {'LED lamps','Refrigerator','Television','Phone chargers', ...
          'Computer + router','Water pump','Radio'};
nb     = [8   1   1  4  1   1   1 ];      % number of appliances
P      = [7 100  40  5 50 300  10 ];      % unit power (W)
t      = [5   6   4  4  3 0.5   4 ];      % hours of use per day
E_app  = nb .* P .* t;                    % energy per appliance (Wh/day)
Ej     = sum(E_app);                      % daily energy (Wh/day)
Pmax   = sum(nb .* P);                    % power if everything runs together (W)

fprintf('===== 1) ENERGY NEEDS =====\n');
for k = 1:numel(names)
    fprintf('%-22s %2d x %4g W x %4.1f h = %5.0f Wh/day\n', names{k}, nb(k), P(k), t(k), E_app(k));
end
fprintf('Daily energy Ej = %.0f Wh/day\n', Ej);
fprintf('Maximum power Pmax = %.0f W\n\n', Pmax);

%% 2) Solar resource in Azilal (PVGIS-SARAH3, average 2016-2023)
% lat 31.96 N, lon -6.57, altitude 1353 m, panels facing south
months = {'Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'};
H_hor = [3.71 4.40 5.40 6.36 6.96 7.67 7.46 6.65 5.91 4.82 3.84 3.45]; % kWh/m2/day, horizontal
H_45  = [6.47 6.36 6.31 6.17 5.84 5.97 6.04 6.06 6.44 6.39 6.14 6.29]; % kWh/m2/day, tilted 45 deg
Hs    = 4;   % full-sun hours used (cautious: worst PVGIS month = 5.09)

fprintf('===== 2) SOLAR RESOURCE (PVGIS) =====\n');
fprintf('December, horizontal: %.2f kWh/m2/day\n', H_hor(12));
fprintf('December, tilted 45 deg: %.2f kWh/m2/day\n', H_45(12));
fprintf('Lowest month at 45 deg (average): %.2f kWh/m2/day\n', min(H_45));
fprintf('Worst month observed 2016-2023 at 45 deg: 5.09 kWh/m2/day (January 2018)\n');
fprintf('Value used Hs = %d h (margin for dust, clouds, shade)\n\n', Hs);

figure('Name','Solar irradiation in Azilal');
bar([H_hor' H_45']); grid on;
set(gca,'XTick',1:12,'XTickLabel',months);
hold on; plot([0.5 12.5],[Hs Hs],'r--','LineWidth',1.5);
legend('Horizontal','Tilted 45 deg','Value used Hs = 4 h','Location','south');
ylabel('Irradiation (kWh/m^2/day)'); title('Azilal - average monthly irradiation (PVGIS 2016-2023)');

%% 3) PV array (Canadian Solar CS6P-255P module)
k_loss = 0.65;                   % overall loss coefficient
Pmod  = 255;  Vmp = 30.2;  Imp = 8.43;  Voc = 37.4;  Isc = 9.00;  % STC data
beta_Voc = -0.31/100;            % temperature coefficient of Voc (per degC)
Pc    = Ej / (Hs * k_loss);      % peak power needed (Wp)
Npan  = ceil(Pc / Pmod);         % number of panels
Pinst = Npan * Pmod;             % installed power
Eprod = Pinst * Hs * k_loss;     % estimated daily production
fprintf('===== 3) PANELS =====\n');
fprintf('Pc = Ej/(Hs*k) = %.0f/(%d*%.2f) = %.0f Wp\n', Ej, Hs, k_loss, Pc);
fprintf('Number of panels = ceil(%.0f/%d) = %d  -> %d Wp installed\n', Pc, Pmod, Npan, Pinst);
fprintf('Estimated production = %.0f Wh/day (margin %.0f %%)\n', Eprod, (Eprod/Ej-1)*100);
fprintf('Wiring: %d panels in PARALLEL -> Vmp = %.1f V, Imp = %.1f A, Isc = %.1f A\n\n', ...
        Npan, Vmp, Npan*Imp, Npan*Isc);

%% 4) Battery (LiFePO4 48 V)
Nj = 2;  DoD = 0.8;  eta_inv = 0.9;  Ubat = 48;   % Nj: days of autonomy
C_Ah = Ej * Nj / (Ubat * DoD * eta_inv);
fprintf('===== 4) BATTERY =====\n');
fprintf('C = Ej*Nj/(U*DoD*eta) = %.0f*%d/(%d*%.1f*%.1f) = %.1f Ah\n', Ej, Nj, Ubat, DoD, eta_inv, C_Ah);
fprintf('Energy to store = %.2f kWh -> choice: 48 V 100 Ah (4.8 kWh), e.g. Pylontech US5000\n\n', C_Ah*Ubat/1000);

%% 5) Inverter
Pinv = 1.5 * Pmax;
fprintf('===== 5) INVERTER =====\n');
fprintf('Pinv >= 1.5*Pmax = %.0f W -> choice: 1000 W, 48 V DC / 230 V 50 Hz, pure sine wave\n\n', Pinv);

%% 6) Boost converter + voltage check in cold weather
Vbat_min = 44.5;  Vbat_max = 53.5;    % battery voltage range (US5000 datasheet)
f  = 10e3;                            % switching frequency (Hz)
D  = 1 - Vmp/Ubat;
Dmin = 1 - Vmp/Vbat_min;  Dmax = 1 - Vmp/Vbat_max;
Ipv  = Npan*Imp;  Iout = Pinst/Ubat;
dI = 0.10*Ipv;   dV = 0.01*Ubat;      % ripple: 10 % on the current, 1 % on the voltage
L  = Vmp*D/(dI*f);
C  = Iout*D/(dV*f);
Tmin = -10;                            % cautious minimum temperature (degC)
Voc_cold = Voc*(1 + beta_Voc*(Tmin-25));
fprintf('===== 6) MPPT BOOST CONVERTER =====\n');
fprintf('Nominal D = 1 - %.1f/%d = %.3f (from %.2f to %.2f depending on the battery charge)\n', Vmp, Ubat, D, Dmin, Dmax);
fprintf('L = %.2f mH   C = %.2f mF   (f = %g kHz)\n', L*1e3, C*1e3, f/1e3);
fprintf('Voc at %d degC = %.1f V < %.1f V (empty battery) -> the boost converter always works\n', Tmin, Voc_cold, Vbat_min);
