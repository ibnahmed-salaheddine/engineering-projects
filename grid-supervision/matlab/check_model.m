function check_model
% CHECK_MODEL  Quick test of the Simulink model (about one minute).
%   - finds the 2 RLC loads (zones 1 and 2) and the 2 breakers (22 kV)
%   - runs ONE short simulation of fault 1 (phase loss in zone 1 at t = 60 s)

model = 'grid_3zones';
evalin('base', 'prepare_load');
load_system(model);
cleanup = onCleanup(@() close_system(model, 0));   % closes without saving

[z1, z2] = ml_find_loads(model);
fprintf('Zone 1 load: P = %.1f MW, Q = %.1f Mvar\n', z1.P/1e6, z1.Q/1e6);
fprintf('Zone 2 load: P = %.1f MW, Q = %.1f Mvar\n', z2.P/1e6, z2.Q/1e6);

ml_set_breaker([model '/Three-Phase Breaker1'], 60);
ml_set_breaker([model '/Three-Phase Breaker2'], 200);     % after the end: stays closed
evalin('base', sprintf('out = sim(''%s'', ''StopTime'', ''61'');', model));
[pre, post] = ml_measurements(evalin('base', 'out'), 60);

fprintf('Before the fault: V = %.1f %.1f %.1f %%  Unbalance = %.1f %%\n', pre(1:3), pre(4));
fprintf('After the fault : V = %.1f %.1f %.1f %%  Unbalance = %.1f %%\n', post(1:3), post(4));
end
