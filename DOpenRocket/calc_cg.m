function [cgX, info] = calc_cg(rocket, propRemaining)
% CALC_CG  Center of gravity, mass-weighted over all components.
%   [cgX, info] = calc_cg(rocket, propRemaining)
%   Inputs : rocket.geometry (inches): noseType, noseLength, bodyLength (total,
%              nose tip to aft end), bodyRadius, rootChord, tipChord, span
%            rocket.fixed: fincount, finthickness [in], wallthickness [in],
%              density [lbm/in^3], avionicsmass [lbm], avionicsfrac (fraction
%              of nose length from the tip)
%            rocket.motor (from read_eng): diameter, length, casingMass, propMass
%            propRemaining - propellant mass left [lbm]; default = full load
%   Outputs: cgX  - CG, inches aft of the nose tip
%            info - per-component mass [lbm] and position [in], and total mass
%   Assumptions: nose and tube are hollow shells of uniform wall thickness
%   (solid tip where the radius is smaller than the wall); fins are solid flat
%   plates; the motor's aft end is flush with the rocket's aft end; the
%   propellant CG stays at the motor's midpoint as it burns.

if nargin < 2 || isempty(propRemaining)
    propRemaining = rocket.motor.propMass;
end
m = rocket.motor;
propRemaining = min(max(propRemaining, 0), m.propMass);

g    = rocket.geometry;
c    = rocket.fixed;
R    = g.bodyRadius;
L    = g.noseLength;
xAft = g.bodyLength;
t    = c.wallthickness;
rho  = c.density;
tubeLen = xAft - L;

%% Fit checks
assert(t < R, 'calc_cg:wall', 'Wall thickness must be smaller than the body radius.');
assert(m.length <= tubeLen, 'calc_cg:motorLength', ...
    'Motor (%.2f in) is longer than the fuselage (%.2f in).', m.length, tubeLen);
assert(m.diameter <= 2*(R - t), 'calc_cg:motorDiameter', ...
    'Motor (%.2f in) does not fit the tube inner diameter (%.2f in).', m.diameter, 2*(R - t));

%% Nosecone shell: integrate the shell cross-section along the nose
[x, r] = nose_profile(g.noseType, L, R, 400);
rIn    = max(r - t, 0);                 % inner radius (solid at the very tip)
dV     = pi * (r.^2 - rIn.^2);          % shell area at each station
V_nose = trapz(x, dV);
x_nose = trapz(x, x .* dV) / V_nose;
m_nose = rho * V_nose;

%% Body tube shell
m_tube = rho * pi * (R^2 - (R - t)^2) * tubeLen;
x_tube = L + tubeLen / 2;

%% Fins: solid trapezoid plates; centroid from the polygon (shoelace)
cr = g.rootChord;  ct = g.tipChord;  s = g.span;
px  = [xAft - cr, xAft, xAft, xAft - ct];   % root LE, root TE, tip TE, tip LE
py  = [0, 0, s, s];
px2 = circshift(px, -1);
py2 = circshift(py, -1);
cross  = px .* py2 - px2 .* py;
A      = 0.5 * sum(cross);
x_fins = sum((px + px2) .* cross) / (6 * A);
m_fins = c.fincount * rho * c.finthickness * abs(A);

%% Avionics bay (point mass in the nose)
m_av = c.avionicsmass;
x_av = c.avionicsfrac * L;

%% Motor: casing and remaining propellant, both centered on the motor
x_motor = xAft - m.length / 2;
m_case  = m.casingMass;
m_prop  = propRemaining;

%% Combine
names  = {'nose', 'tube', 'fins', 'avionics', 'casing', 'propellant'};
masses = [m_nose, m_tube, m_fins, m_av, m_case, m_prop];
xs     = [x_nose, x_tube, x_fins, x_av, x_motor, x_motor];
cgX    = sum(masses .* xs) / sum(masses);

info.names     = names;
info.mass      = masses;
info.x         = xs;
info.totalMass = sum(masses);
end
