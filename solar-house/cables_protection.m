%% SIZING OF THE CABLES AND THE PROTECTIONS
% Voltage drop in direct current (outward + return):
%     dU = 2 * rho * L * I / S      =>      S = 2 * rho * L * I / dU_max
% rho = 0.023 ohm.mm2/m (hot copper, value of the UTE C15-712 guide).
clear; clc;
rho = 0.023;
sections = [1.5 2.5 4 6 10 16 25 35];          % standard cross-sections (mm2)
Iz       = [ 17  23 31 40 54 73 95 117];        % approx. current capacity of each section (A)

%% The three DC links
% Two conditions: 1) voltage drop <= dU_max; 2) the cable carries the fuse rating (Iz >= In)
%        name                      L(m)  I_service(A)     U(V)  dU_max(%)  fuse In(A)
links = {'Panels -> MPPT boost',   10,  3*8.43,          30.2,  3,        40;
         'Boost -> battery',       1,  765/48,          48,    1,        25;
         'Battery -> inverter',    1,  1000/(44.5*0.9), 44.5,  1,        40};

fprintf('===== CABLES (DC side) =====\n');
for k = 1:size(links,1)
    [name,L,I,U,dUp,In] = links{k,:};
    dUmax = dUp/100*U;
    S_min = 2*rho*L*I/dUmax;
    S = sections(find(sections >= S_min & Iz >= In, 1));   % both conditions together
    dU = 2*rho*L*I/S;
    fprintf('%-24s I = %5.1f A  S_min(drop) = %5.2f mm2  fuse %2d A -> %4.1f mm2  (drop %.2f V = %.1f %%)\n', ...
            name, I, S_min, In, S, dU, dU/U*100);
end

%% Protections
Isc = 9.00;  Np = 3;  I_fuse_module = 15;   % maximum fuse accepted by the module (CS6P datasheet: 15 A)
I_reverse = (Np-1)*Isc;
fprintf('\n===== PROTECTIONS =====\n');
fprintf('Possible reverse current in one panel: (%d-1) x %.0f = %.0f A > %d A accepted\n', Np, Isc, I_reverse, I_fuse_module);
fprintf(' -> one fuse per panel, rated between 1.5 x Isc = %.1f A and %d A: gPV fuse 15 A\n', 1.5*Isc, I_fuse_module);
fprintf('DC disconnector on the panel side: >= 1.25 x %d x Isc = %.0f A -> 40 A DC switch-disconnector\n', Np, 1.25*Np*Isc);
fprintf('Boost -> battery: 1.25 x %.0f A = %.0f A -> 25 A fuse\n', 765/48, 1.25*765/48);
fprintf('Battery -> inverter: 1.25 x %.0f A = %.0f A -> 40 A fuse (starting peak tolerated)\n', 1000/(44.5*0.9), 1.25*1000/(44.5*0.9));
fprintf('230 V side: maximum current %.1f A -> circuit breakers 10 A lighting (1.5 mm2), 16 A sockets (2.5 mm2)\n', 1000/230);
fprintf('            + 30 mA residual current device (protection of people)\n');
fprintf('DC surge protection on the panel side (mountain site exposed to lightning) + earthing of the frames\n');
