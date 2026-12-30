function D = mppt_po(V, I)
% MPPT Perturb & Observe for a BOOST converter.
% The same code runs in the "MATLAB Function" block of the Simulink model.
% Inputs:  V = panel voltage (V), I = panel current (A)
% Output:  D = duty cycle sent to the PWM generator
% Boost converter: Vpv = Vbat*(1-D)  => increasing D LOWERS Vpv.
% Give the block a sample time of 1e-3 s (or put a Zero-Order Hold before it).

persistent V_old P_old D_old
if isempty(V_old)
    V_old = 0;  P_old = 0;  D_old = 0.5;    % deliberately starts far from the MPP (ideal D = 0.37)
end

dD   = 0.002;            % perturbation step
Dmin = 0.10;  Dmax = 0.80;

P  = V*I;
dP = P - P_old;
dV = V - V_old;

D = D_old;
if dP > 0                 % the power went up: keep the same direction
    if dV > 0
        D = D_old - dD;   % the voltage was rising -> keep raising it (D goes down)
    else
        D = D_old + dD;
    end
elseif dP < 0             % the power went down: change direction
    if dV > 0
        D = D_old + dD;
    else
        D = D_old - dD;
    end
end

D = min(max(D, Dmin), Dmax);   % safety limits
V_old = V;  P_old = P;  D_old = D;
end
