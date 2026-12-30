function [pre, post] = ml_measurements(out, tf)
% ML_MEASUREMENTS  Steady-state values just BEFORE and just AFTER the fault (t = tf).
%   pre / post = [V1 V2 V3 unbalance], voltages in % (lowest phase).
pre = zeros(1, 4);  post = zeros(1, 4);
names = {'V1', 'V2', 'V3', 'Deseq1'};     % To Workspace blocks of the model
for k = 1:4
    s = out.get(names{k});
    t = s.Time;  d = squeeze(s.Data);
    if size(d, 1) ~= numel(t), d = d.'; end
    if k <= 3
        v = 100 * min(d, [], 2);          % pu -> %, lowest phase
    else
        v = d(:, 1);                      % already in %
    end
    [t, iu] = unique(t, 'last');  v = v(iu);
    pre(k)  = interp1(t, v, tf - 0.3, 'previous');   % just before the fault
    post(k) = v(end);                                % end: steady state after the fault
end
end
