function sim = simulate_flight(rocket)
% SIMULATE_FLIGHT  1-D vertical flight from liftoff to apogee.
%   sim = simulate_flight(rocket)
%   Input  : rocket with geometry, fixed (incl. launchAlt [in], surfacefinish [in]),
%            and motor (from read_eng; lbf, lbm, s).
%   Output : sim.t [s], sim.h [ft above launch], sim.v [ft/s], sim.mach, sim.cd,
%            sim.mass [lbm], plus apogee, tApogee, maxVelocity, maxMach, tBurn.
%   Internally uses feet, slugs, lbf, seconds. Forces: thrust, drag, gravity.
%   Mass falls with the impulse delivered. No wind, no rail, no descent phase.

g0       = 32.174;                 % ft/s^2
lbm2slug = 1 / g0;
motor    = rocket.motor;
h0       = rocket.fixed.launchAlt / 12;   % launch altitude above sea level [ft]

G = drag_geometry(rocket);

%% Mass
[~, mi] = calc_cg(rocket);                 % total launch mass includes full propellant
propLbm = motor.propMass;
dryLbm  = mi.totalMass - propLbm;

%% Thrust curve and cumulative impulse (force in lbf)
tt = motor.time(:);   TT = motor.thrust(:);
if tt(1) > 0, tt = [0; tt]; TT = [0; TT]; end
imp   = cumtrapz(tt, TT);
Itot  = imp(end);
tBurn = tt(end);

if max(TT) <= (dryLbm + propLbm)
    error('simulate_flight:noLiftoff', ...
        'Peak thrust (%.1f lbf) does not exceed launch weight (%.1f lbf).', ...
        max(TT), dryLbm + propLbm);
end

thrustAt = @(t) interp1(tt, TT, t, 'linear', 0);
massLbm  = @(t) dryLbm + propLbm * (1 - interp1(tt, imp, min(t, tBurn), 'linear') / Itot);

%% Integrate
opts = odeset('Events', @stopEvents, 'MaxStep', 0.05, 'RelTol', 1e-6, 'AbsTol', 1e-6);
[t, y] = ode45(@rhs, [0 600], [0; 0], opts);

h = y(:, 1);  v = y(:, 2);

%% Post-process
n = numel(t);
mach = zeros(n, 1);  cd = zeros(n, 1);  mass = zeros(n, 1);
for k = 1:n
    [rho, a, mu] = atmosphere(h0 + max(h(k), 0));
    mach(k) = abs(v(k)) / a;
    cd(k)   = calc_cd(G, mach(k), rho * abs(v(k)) * G.Lref / mu);
    mass(k) = massLbm(t(k));
end

[apogee, iMax] = max(h);
sim.t = t;  sim.h = h;  sim.v = v;  sim.mach = mach;  sim.cd = cd;  sim.mass = mass;
sim.apogee      = apogee;           % ft above launch level
sim.apogeeMSL   = apogee + h0;      % ft above sea level
sim.tApogee     = t(iMax);
sim.maxVelocity = max(v);
sim.maxMach     = max(mach);
sim.tBurn       = tBurn;

if sim.maxMach > 0.8
    warning('simulate_flight:mach', ...
        ['Max Mach is %.2f. Barrowman and this drag model assume subsonic flight ' ...
        '(below about 0.8), so drag is underestimated and apogee is optimistic.'], sim.maxMach);
end

%% Nested functions
    function dy = rhs(tNow, state)
        hh = state(1);  vv = state(2);
        m  = massLbm(tNow) * lbm2slug;           % slugs
        T  = thrustAt(tNow);                     % lbf
        if hh <= 0 && vv <= 0 && T <= m * g0     % sitting on the pad
            dy = [0; 0];
            return
        end
        [rho, a, mu] = atmosphere(h0 + max(hh, 0));
        Cd = calc_cd(G, abs(vv) / a, rho * abs(vv) * G.Lref / mu);
        D  = 0.5 * rho * vv * abs(vv) * Cd * G.Aref;   % lbf, signed to oppose motion
        dy = [vv; (T - D) / m - g0];
    end

    function [value, isterminal, direction] = stopEvents(tNow, state)
        if tNow < tBurn, apogeeVal = 1; else, apogeeVal = state(2); end
        groundVal = state(1);                    % returning to the ground
        if tNow < 0.5, groundVal = 1; end
        value      = [apogeeVal; groundVal];
        isterminal = [1; 1];
        direction  = [-1; -1];
    end
end
