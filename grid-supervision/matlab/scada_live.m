function scada_live(fault, speed)
% SCADA_LIVE  Sends the grid measurements in real time to the PLC simulated
%             by PLCSIM Advanced (instance "PFA"), through the .NET API.
%
%   scada_live(1)      fault 1: phase loss in zone 1       (Simulink results "out")
%   scada_live(2)      fault 2: substation loss in zone 2  (Simulink results "out")
%   scada_live(3)      fault 3: under-frequency            (variable "freq")
%   scada_live(n, 2)   same thing, twice as fast
%
% Principle (like a data acquisition system):
%   MATLAB -> writes V[1..3], Deseq1, Freq, Heure, Vie in DB_SCADA
%   PLC (FB_Surveillance) -> compares with the limits, decides the state, the
%                            alarms, the load shedding, the fault code, the cost
%   WinCC  -> reads DB_SCADA and shows the overview and the alarms
%
% The PLC tag names are in French: see the glossary in the README.
%
% Before: "PFA" in RUN (green) in PLCSIM Advanced; MATLAB started as administrator.
%   Faults 1 and 2: set the breaker times, then run the simulation (creates "out").
%   Fault 3       : run frequency_scenario (creates "freq").
% Stop: Ctrl+C.

if nargin < 2, speed = 1; end
plc = connect_plc();

% ---- 1) Reset of the PLC (normal values + Reset) ----
write_measurements(plc, [100 100 100], 0, 50, 0, 0);
plc.WriteBool('DB_SCADA.Reset', true);   pause(0.3);
plc.WriteBool('DB_SCADA.Reset', false);  pause(0.2);
fprintf('\n=== Real-time link MATLAB -> PLC: fault %d ===\n', fault);

% ---- 2) Measurements to send ----
if fault == 1 || fault == 2
    [tt, V1] = read_signal('V1');
    [~,  V2] = read_signal('V2');
    [~,  V3] = read_signal('V3');
    try [~, DQ] = read_signal('Deseq1'); catch, DQ = zeros(numel(tt), 1); end
    dt = 0.5;                               % 0.5 s of simulation = 5 real minutes
    tg = (0:dt:tt(end))';
    V  = {V1, V2, V3};
    Vz = zeros(numel(tg), 3);
    for z = 1:3
        Vi = interp1(tt, V{z}, tg, 'previous', 'extrap');
        Vz(:, z) = 100 * min(Vi, [], 2);    % lowest phase, in % of Un
    end
    DQ = interp1(tt, DQ, tg, 'previous', 'extrap');
    F  = 50 * ones(numel(tg), 1);           % phasor simulation: fixed frequency, 50 Hz
    startup = tg < 2;                       % start of the simulation: ignored
    Vz(startup, :) = 100;  DQ(startup) = 0;
    minutes = round(tg * 10);               % 1 s of simulation = 10 real minutes
    period = 0.25 / speed;                  % one day (24 h) lasts about 72 s
else
    fr = evalin('base', 'freq');            % [t f] in real seconds
    dt = 0.1;
    tg = (0:dt:fr(end, 1))';
    F  = interp1(fr(:, 1), fr(:, 2), tg);
    Vz = repmat([98 98 98], numel(tg), 1);  % normal voltages during fault 3
    DQ = zeros(numel(tg), 1);
    minutes = 20*60 + floor(tg / 60);       % assumption: event at 20:00 (peak load)
    period = dt / speed;                    % speed 1 = real time
end

% ---- 3) Real-time loop ----
previous = '';
t0 = tic;
for k = 1:numel(tg)
    write_measurements(plc, Vz(k, :), DQ(k), F(k), minutes(k), k);

    % read the decision of the PLC (the PLC decides, not MATLAB)
    state  = [plc.ReadInt16('DB_SCADA.Etat[1]'), plc.ReadInt16('DB_SCADA.Etat[2]'), ...
              plc.ReadInt16('DB_SCADA.Etat[3]')];
    stateF = plc.ReadInt16('DB_SCADA.EtatF');
    code   = plc.ReadInt16('DB_SCADA.Def_Code');
    cost   = plc.ReadInt32('DB_SCADA.Cout_MAD');
    shed   = plc.ReadBool('DB_SCADA.Delestage');
    summary = sprintf('Zone states = [%d %d %d]  Frequency state = %d  Load shedding = %d  Fault = %d  Cost = %d MAD', ...
                      state, stateF, shed, code, cost);
    if ~strcmp(summary, previous)           % only the changes are printed
        if fault == 3
            fprintf('t = %5.1f s | f = %6.2f Hz | %s\n', tg(k), F(k), summary);
        else
            fprintf('%02d:%02d | V = %5.1f %5.1f %5.1f %% | Unbalance = %4.1f %% | %s\n', ...
                    mod(floor(minutes(k)/60), 24), mod(minutes(k), 60), Vz(k, :), DQ(k), summary);
        end
        previous = summary;
    end

    wait = k * period - toc(t0);            % fixed rate (real time)
    if wait > 0, pause(wait); end
end
fprintf('=== End of the scenario (%d measurements sent in %.1f s) ===\n', numel(tg), toc(t0));
end

% =====================================================================
function plc = connect_plc()
persistent p
if ~isempty(p)
    try
        if strcmp(char(p.OperatingState), 'Run'), plc = p; return; end
    catch
    end
end
apiDir = 'C:\Program Files (x86)\Common Files\Siemens\PLCSIMADV\API\7.0';
if ~contains(getenv('PATH'), apiDir)
    setenv('PATH', [apiDir ';' getenv('PATH')]);
end
NET.addAssembly(fullfile(apiDir, 'Siemens.Simatic.Simulation.Runtime.Api.x64.dll'));
p = Siemens.Simatic.Simulation.Runtime.SimulationRuntimeManager.CreateInterface('PFA');
state = char(p.OperatingState);
if ~strcmp(state, 'Run')
    error('The PLC "PFA" is in "%s". Set it to RUN (green light) and try again.', state);
end
p.UpdateTagList(Siemens.Simatic.Simulation.Runtime.ETagListDetails.IOMCTDB, true);
fprintf('Connected to the PLC "PFA" (state: %s).\n', state);
plc = p;
end

% =====================================================================
function write_measurements(plc, V, dq, f, minutes, counter)
% The order matters: the PLC runs in parallel (cycle of a few ms).
% The unbalance and the frequency are written first, THEN the voltages: when
% the voltage of zone 1 drops, the PLC already sees the unbalance and
% diagnoses a "phase loss" (and not a "voltage out of range").
plc.WriteFloat('DB_SCADA.Deseq1', single(dq));
plc.WriteFloat('DB_SCADA.Freq', single(f));
plc.WriteFloat('DB_SCADA.V[1]', single(V(1)));
plc.WriteFloat('DB_SCADA.V[2]', single(V(2)));
plc.WriteFloat('DB_SCADA.V[3]', single(V(3)));
plc.WriteInt16('DB_SCADA.Heure_h', int16(mod(floor(minutes/60), 24)));
plc.WriteInt16('DB_SCADA.Heure_min', int16(mod(minutes, 60)));
plc.WriteInt16('DB_SCADA.Vie', int16(mod(counter, 32000)));   % life counter of the link
end

% =====================================================================
function [t, d] = read_signal(name)
s = [];
try
    out = evalin('base', 'out');
    s = out.get(name);
catch
end
if isempty(s)
    try
        s = evalin('base', name);
    catch
        error(['Signal %s not found. Run the Simulink simulation first in THIS ' ...
               'MATLAB session, wait for the end, then run scada_live again.'], name);
    end
end
t = s.Time;
d = squeeze(s.Data);
if size(d, 1) ~= numel(t), d = d.'; end
[t, ia] = unique(t, 'last');  d = d(ia, :);
end
