% init_models.m
% Run this script before pv_azilal.slx or pv_azilal_mppt.slx.
Ts      = 1e-6;     % simulation step (s): 100 points per 10 kHz switching period
Ts_mppt = 1e-3;     % the MPPT algorithm runs every 1 ms
