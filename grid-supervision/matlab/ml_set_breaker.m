function ml_set_breaker(blk, t)
% ML_SET_BREAKER  Writes the opening time [t] in a three-phase breaker.
names = fieldnames(get_param(blk, 'DialogParameters'));
i = find(contains(lower(names), 'switch') & contains(lower(names), 'time'), 1);
if isempty(i)
    error('Parameter "Switching times" not found in %s', blk);
end
set_param(blk, names{i}, sprintf('[%g]', t));
end
