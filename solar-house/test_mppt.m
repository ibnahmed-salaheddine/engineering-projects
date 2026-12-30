%% MPPT TEST WITHOUT SIMULINK
% 3 CS6P-255P panels in parallel + ideal boost converter + 48 V battery.
% Irradiance in steps: 1000 -> 600 -> 800 W/m2.
% The script plots the extracted power and calculates the MPPT efficiency.
clear; clc; close all; clear mppt_po;

Np = 3;  Vmp = 30.2; Imp = 8.43; Voc = 37.4; Isc = 9.00;  Vbat = 48;
% Simplified model of the I(V) curve (method of the constants C1, C2)
C2 = (Vmp/Voc - 1) / log(1 - Imp/Isc);
C1 = (1 - Imp/Isc) * exp(-Vmp/(C2*Voc));
Ipv = @(V,G) max(Np*Isc*(G/1000)*(1 - C1*(exp(V/(C2*Voc)) - 1)), 0);

N = 3000;                          % 3000 MPPT steps (1 step = 1 ms -> 3 s)
G = 1000*ones(1,N); G(1001:2000) = 600; G(2001:end) = 800;
Vgrid = linspace(0, Voc, 2000);
Pth = zeros(1,N); Ppv = zeros(1,N); Dlog = zeros(1,N);
D = 0.5;
for k = 1:N
    V = Vbat*(1 - D);              % voltage imposed on the panels by the boost converter
    I = Ipv(V, G(k));
    Ppv(k) = V*I;  Dlog(k) = D;
    Pth(k) = max(Vgrid .* Ipv(Vgrid, G(k)));   % theoretical maximum power
    D = mppt_po(V, I);
end

steady = [201:1000, 1201:2000, 2201:3000];     % the transients are left out
eta = sum(Ppv(steady)) / sum(Pth(steady)) * 100;
fprintf('Theoretical Pmax at 1000 W/m2: %.0f W\n', Pth(1));
fprintf('MPPT efficiency in steady state: %.2f %%\n', eta);
fprintf('(ideal model without losses: expect about 97 to 99 %% in Simulink)\n');

time = (1:N)*1e-3;
subplot(2,1,1); plot(time, Pth, 'r--', time, Ppv, 'b'); grid on;
ylabel('Power (W)'); legend('Theoretical P max','Extracted P (P&O)','Location','best');
title(sprintf('MPPT Perturb and Observe - efficiency %.2f %%', eta));
subplot(2,1,2); plot(time, Dlog); grid on; xlabel('Time (s)'); ylabel('Duty cycle D');
