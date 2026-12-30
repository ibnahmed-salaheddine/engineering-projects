function ml_build_dataset(n_sim)
% ML_BUILD_DATASET  Builds the training data for the machine learning part.
%
%   ml_build_dataset        -> 60 simulations per fault (faults 1 and 2)
%   ml_build_dataset(10)    -> quick test (10 simulations per fault)
%
% Result: ../machine-learning/dataset.mat
%   X     : N x 30 x 5   windows of 30 samples (step 0.5 s = 15 s)
%           columns = [V1 V2 V3 (%), unbalance of zone 1 (%), frequency (Hz)]
%   y     : N x 1        class: 0 normal, 1 phase loss,
%                        2 substation loss, 3 under-frequency
%   meta  : N x 6        [hour, k0 (index of the fault, 0 if normal), dP, H, difficult, sigmaV]
%           number of samples after the fault = 31 - k0  (used for the detection time)
%
% What varies, to stay close to reality:
%   - the hour of the fault -> REAL loads of Tetouan (load1, load2)
%   - the position of the fault in the window (k0)
%   - fault 3: lost production dP 5..30 % and inertia H 3..7 s
%   - sensor noise + "difficult" normal cases:
%     short voltage dip 3..8 % (motor start, switching)
%     slow frequency drift down to 49.5..50.2 Hz in 5..15 s
%     (EN 50160: 50 Hz +/- 1 % = 49.5..50.5 Hz is normal operation)
%     -> overlaps with small under-frequencies (minimum 49.4..49.8 Hz):
%        the model must recognise the SHAPE (sudden drop), not only the value
%
% The simulation results are kept in simulations.mat: if this file exists,
% the dataset is rebuilt WITHOUT running Simulink again.

if nargin < 1, n_sim = 60; end
rng(1);                                   % reproducible results
model = 'grid_3zones';
W = 30;  dt = 0.5;                        % window: 30 samples, one every 0.5 s
N_per_class = 400;
% sensor noise: V 0.5 % (voltage transformer class 0.5, IEC 61869-3),
% unbalance 0.2 % (assumption), frequency 0.01 Hz (typical accuracy of a relay)
sigV = 0.5;  sigDQ = 0.2;  sigF = 0.01;

rows = randi([6 140], 2, n_sim);          % random hours (index of 10 min)
if exist('simulations.mat', 'file')       % simulations already done: use them again
    S = load('simulations.mat', 'res');
    res = S.res;
    fprintf('simulations.mat found: %d simulations used again (no Simulink run).\n', numel(res));
else
    res = run_simulations(model, rows, n_sim);
end
PRE = vertcat(res.pre);                   % normal states (before the fault) at different hours

% ---------- Construction of the windows ----------
N = 4 * N_per_class;
X = zeros(N, W, 5);  y = zeros(N, 1);  meta = zeros(N, 6);
n = 0;
for c = 0:3
    for j = 1:N_per_class
        n = n + 1;
        k0 = randi([6 29]);               % start of the fault in the window
                                          % (from 25 to 2 samples after the fault)
        dP = 0; H = 0; difficult = 0;
        r  = randi(size(PRE, 1));
        x  = repmat([PRE(r, :), 50], W, 1);
        hour = res(r).hour;
        switch c
            case 0  % ---- normal (30 % of difficult cases) ----
                x(:, 5) = 50 + cumsum(0.005 * randn(W, 1));      % small variations
                if rand < 0.3
                    difficult = 1;
                    k0 = randi([6 24]);
                    z = randi(3);  d = 3 + 5*rand;  l = randi([2 6]);
                    x(k0:k0+l-1, z) = x(k0:k0+l-1, z) - d;       % short voltage dip
                    fe = 49.5 + 0.7*rand;                        % 49.5..50.2 Hz (EN 50160)
                    Lr = randi([10 30]);                         % slow drift: 5..15 s
                    k1 = randi([1 15]);
                    ramp = min(1, max(0, ((1:W)' - k1) / Lr));
                    x(:, 5) = x(:, 5) + (fe - 50) * ramp;
                end
                k0 = 0;
            case {1, 2}  % ---- faults simulated with Simulink ----
                idx = find([res.fault] == c);
                r = idx(randi(numel(idx)));
                hour = res(r).hour;
                x = repmat([res(r).pre, 50], W, 1);
                x(k0:end, 1:4) = repmat(res(r).post, W - k0 + 1, 1);
                x(:, 5) = 50 + cumsum(0.005 * randn(W, 1));
            case 3  % ---- under-frequency (swing equation) ----
                dP = 0.05 + 0.25*rand;  H = 3 + 4*rand;
                f  = frequency(dP, H, (k0 - 1) * dt, W, dt);
                x(:, 5) = f;
                difficult = dP < 0.15;    % small loss: the frequency stays > 49 Hz
        end
        % sensor noise
        x(:, 1:3) = x(:, 1:3) + sigV * randn(W, 3);
        x(:, 4)   = abs(x(:, 4) + sigDQ * randn(W, 1));
        x(:, 5)   = x(:, 5) + sigF * randn(W, 1);
        X(n, :, :) = x;  y(n) = c;
        meta(n, :) = [hour, k0, dP, H, difficult, sigV];
    end
end

columns = {'V1_pct', 'V2_pct', 'V3_pct', 'Unbalance1_pct', 'Freq_Hz'};
classes = {'Normal', 'Phase loss', 'Substation loss', 'Under-frequency'};
target  = fullfile('..', 'machine-learning', 'dataset.mat');
save(target, 'X', 'y', 'meta', 'columns', 'classes', 'dt', '-v7');
fprintf('=== Dataset created: %s (%d windows, %d per class) ===\n', target, N, N_per_class);
end

% ---------------------------------------------------------------------
function res = run_simulations(model, rows, n_sim)
% Simulink runs of faults 1 and 2 at different hours of the day.
evalin('base', 'prepare_load');
L1 = evalin('base', 'load1');  L2 = evalin('base', 'load2');
open_system(model);
[z1, z2] = ml_find_loads(model);
b1 = [model '/Three-Phase Breaker1'];  b2 = [model '/Three-Phase Breaker2'];

% The model is saved here and put back as it was at the end
orig = {z1.block, z1.nameP, get_param(z1.block, z1.nameP); z1.block, z1.nameQ, get_param(z1.block, z1.nameQ);
        z2.block, z2.nameP, get_param(z2.block, z2.nameP); z2.block, z2.nameQ, get_param(z2.block, z2.nameQ)};
nb = fieldnames(get_param(b1, 'DialogParameters'));
ib = find(contains(lower(nb), 'switch') & contains(lower(nb), 'time'), 1);
orig(end+1, :) = {b1, nb{ib}, get_param(b1, nb{ib})};
orig(end+1, :) = {b2, nb{ib}, get_param(b2, nb{ib})};
cleanup = onCleanup(@() restore(orig));

res = struct('fault', {}, 'hour', {}, 'pre', {}, 'post', {});
if exist('simulations_partial.mat', 'file')   % go on if MATLAB was closed
    S = load('simulations_partial.mat', 'res', 'rows');
    res = S.res;  rows = S.rows;
    fprintf('Going on: %d simulations already done.\n', numel(res));
end
t_start = tic;
for fault = 1:2
    for s = 1:n_sim
        done = (fault - 1) * n_sim + s;
        if done <= numel(res), continue; end
        i  = rows(fault, s);
        tf = i - 1;                       % time of the fault in s of simulation
        set_param(z1.block, z1.nameP, num2str(L1(i, 2)), z1.nameQ, num2str(L1(i, 3)));
        set_param(z2.block, z2.nameP, num2str(L2(i, 2)), z2.nameQ, num2str(L2(i, 3)));
        if fault == 1
            ml_set_breaker(b1, tf);  ml_set_breaker(b2, 200);
        else
            ml_set_breaker(b1, 200); ml_set_breaker(b2, tf);
        end
        evalin('base', sprintf('out = sim(''%s'', ''StopTime'', ''%d'');', model, tf + 1));
        [pre, post] = ml_measurements(evalin('base', 'out'), tf);
        res(end+1) = struct('fault', fault, 'hour', tf/6, 'pre', pre, 'post', post); %#ok<AGROW>
        save('simulations_partial.mat', 'res', 'rows');
        fprintf('Simulation %3d / %d (fault %d, %02d:%02d) - %.0f s elapsed\n', ...
                done, 2*n_sim, fault, floor(tf/6), mod(tf*10, 60), toc(t_start));
    end
end
save('simulations.mat', 'res', 'rows');
delete('simulations_partial.mat');
end

% ---------------------------------------------------------------------
function f = frequency(dP, H, tf, W, dt)
% Same equation as frequency_scenario.m (D = 1, R = 5 %, Tg = 2 s,
% 5 % load shedding below 49.0 Hz), sampled every dt seconds.
D = 1; R = 0.05; Tg = 2; f0 = 50; h = 0.001;
T = (W - 1) * dt;  t = 0:h:T;
df = 0; Pm = 0; active = false; ff = zeros(size(t));
for i = 1:numel(t)
    ff(i) = f0 + f0*df;
    if ~active && ff(i) < 49.0, active = true; end
    P = dP * (t(i) >= tf);  Ps = 0.05 * active;
    ddf = (Pm - P + Ps - D*df) / (2*H);
    dPm = (-df/R - Pm) / Tg;
    df = df + ddf*h;  Pm = Pm + dPm*h;
end
f = interp1(t, ff, (0:W-1)' * dt);
end

function restore(orig)
for k = 1:size(orig, 1)
    set_param(orig{k, 1}, orig{k, 2}, orig{k, 3});
end
fprintf('Model put back as before (loads and breakers).\n');
end
