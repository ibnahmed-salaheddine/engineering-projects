function [z1, z2] = ml_find_loads(model)
% ML_FIND_LOADS  Finds the fixed RLC loads of zone 1 (~50.8 MW) and zone 2
% (~35 MW) in the model, without knowing the names of the blocks.
blocks = find_system(model, 'SearchDepth', 1, 'Type', 'Block');
cand = struct('block', {}, 'P', {}, 'Q', {}, 'nameP', {}, 'nameQ', {});
for i = 1:numel(blocks)
    try
        p = fieldnames(get_param(blocks{i}, 'DialogParameters'));
    catch
        continue
    end
    if any(strcmp(p, 'ActivePower')) && any(strcmp(p, 'InductivePower'))
        c.block = blocks{i};
        c.P = evalin('base', get_param(blocks{i}, 'ActivePower'));
        c.Q = evalin('base', get_param(blocks{i}, 'InductivePower'));
        c.nameP = 'ActivePower';  c.nameQ = 'InductivePower';
        cand(end+1) = c; %#ok<AGROW>
    end
end
if numel(cand) < 2
    error('RLC loads not found in %s (%d found, 2 expected).', model, numel(cand));
end
[~, i1] = min(abs([cand.P] - 50.8e6));
[~, i2] = min(abs([cand.P] - 35.0e6));
if i1 == i2
    error('The loads of zone 1 and zone 2 cannot be told apart.');
end
z1 = cand(i1);  z2 = cand(i2);
end
