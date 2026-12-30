% prepare_load.m
% Prepares the load of the 3 zones for Simulink (From Workspace block).
% Run it ONCE, in the folder that contains load_peak_day.csv.

T  = readtable('load_peak_day.csv');
t  = T.t_s;                       % time: 1 s of simulation = 10 real minutes
fp = 0.90;                        % power factor (assumption of the project)
k  = tan(acos(fp));               % Q = P * k

load1 = [t, T.Zone1_kW*1e3, T.Zone1_kW*1e3*k];   % [time, P (W), Q (var)]
load2 = [t, T.Zone2_kW*1e3, T.Zone2_kW*1e3*k];
load3 = [t, T.Zone3_kW*1e3, T.Zone3_kW*1e3*k];

fprintf('Load ready: load1, load2, load3 (%d rows, %d columns)\n', size(load1));
