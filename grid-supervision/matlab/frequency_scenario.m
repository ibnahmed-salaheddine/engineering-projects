% frequency_scenario.m
% Fault 3: under-frequency after the loss of a power plant.
% Calculates the grid frequency for 30 s (swing equation), with and without
% load shedding, then plots the two curves.

% ---- Parameters (origin in brackets) ----
f0     = 50;     % nominal frequency, Hz (Moroccan grid)
H      = 5;      % inertia of the machines, s (typical value 2 to 9 s)
D      = 1;      % load damping, pu (typical value)
R      = 0.05;   % governor droop, 5 % (typical value)
Tg     = 2;      % reaction time of the power plants, s (assumption)
dP     = 0.25;   % lost production, 25 % (assumption of the scenario)
t_f    = 2;      % time of the fault, s
f_shed = 49.0;   % load shedding threshold, Hz (ENTSO-E)
P_shed = 0.05;   % load disconnected, 5 % (ENTSO-E)

dt = 0.001;  t = (0:dt:30)';  N = numel(t);

[f_without, ~]    = simulate(t, dt, N, f0, H, D, R, Tg, dP, t_f, f_shed, 0);
[f_with, t_shed]  = simulate(t, dt, N, f0, H, D, R, Tg, dP, t_f, f_shed, P_shed);

% Variable read by scada_live.m: [time, frequency]
freq = [t, f_with];

% ---- Results ----
fprintf('Without load shedding: minimum %.2f Hz, final %.2f Hz\n', min(f_without), f_without(end));
fprintf('With load shedding: starts at t = %.2f s, minimum %.2f Hz, final %.2f Hz\n', ...
        t_shed, min(f_with), f_with(end));

figure;
plot(t, f_without, 'r', t, f_with, 'b', 'LineWidth', 1.5); hold on;
yline(49.0, 'k--', 'Critical threshold 49.0 Hz (load shedding)');
yline(49.5, 'g--', 'Normal limit 49.5 Hz');
grid on; xlabel('Time (s)'); ylabel('Frequency (Hz)');
legend('Without load shedding', 'With 5 % load shedding', 'Location', 'southeast');
title('Fault 3: under-frequency after the loss of 25 % of the production');

% ---- Step-by-step calculation ----
function [f, t_shed] = simulate(t, dt, N, f0, H, D, R, Tg, dP, t_f, f_shed, P_shed)
    df = 0; Pm = 0; active = false; t_shed = NaN;
    f = zeros(N,1);
    for i = 1:N
        f(i) = f0 + f0*df;
        if P_shed > 0 && ~active && f(i) < f_shed
            active = true; t_shed = t(i);         % the load stays disconnected
        end
        P = dP * (t(i) >= t_f);
        Ps = P_shed * active;
        ddf = (Pm - P + Ps - D*df) / (2*H);       % swing equation
        dPm = (-df/R - Pm) / Tg;                  % governor of the power plants
        df = df + ddf*dt;  Pm = Pm + dPm*dt;
    end
end
