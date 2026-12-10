function [Cd, parts] = calc_cd(G, M, Re)
% CALC_CD  Zero-angle-of-attack drag coefficient, referenced to body cross-section.
%   [Cd, parts] = calc_cd(G, M, Re)
%   Inputs : G  - struct from drag_geometry
%            M  - Mach number
%            Re - Reynolds number based on total rocket length
%   Outputs: Cd    - total drag coefficient
%            parts - struct with each contribution, so terms can be tuned one at a time
%   First-pass model, intended for M < 0.8 (no wave drag is modeled).
%   Terms: body skin friction, fin skin friction, fin leading-edge pressure drag,
%   fin trailing-edge (base) drag, and rocket base drag.

Re = max(Re, 1);
Mc = min(M, 1);

%% Flat-plate skin friction: laminar, blended to turbulent, with a roughness floor
ReLam = 1e4;  ReTurb = 5e5;
CfLam  = @(R) 1.328 ./ sqrt(R);
CfTurb = @(R) 0.455 ./ (log10(R)) .^ 2.58;
if Re < ReLam
    Cf = CfLam(Re);
elseif Re < ReTurb
    frac = (Re - ReLam) / (ReTurb - ReLam);
    Cf = CfLam(ReLam) + frac * (CfTurb(ReTurb) - CfLam(ReLam));
else
    CfRough = (1.89 + 1.62 * log10(G.Lref / G.rough)) ^ (-2.5);
    Cf = max(CfTurb(Re), CfRough);
end
Cf = Cf * (1 - 0.1 * Mc^2);            % simple compressibility correction

%% Skin friction with form factors
f  = G.fineness;
Fb = 1 + 60 / f^3 + 0.0025 * f;        % body form factor
Cd_fric_body = Cf * Fb * G.Sbody / G.Aref;
Cd_fric_fins = Cf * (1 + 2 * G.tOverC) * G.Sfin / G.Aref;

%% Pressure drag
cStag  = 1 + Mc^2 / 4 + Mc^4 / 40;     % stagnation pressure coefficient
Cd_fin_LE = cStag * G.cos2Sweep * G.finFrontal / G.Aref;
baseC  = 0.12 + 0.13 * Mc^2;           % blunt-base drag coefficient
Cd_fin_TE = baseC * G.finFrontal / G.Aref;
Cd_base   = baseC;

Cd = Cd_fric_body + Cd_fric_fins + Cd_fin_LE + Cd_fin_TE + Cd_base;

parts.fricBody = Cd_fric_body;
parts.fricFins = Cd_fric_fins;
parts.finLE    = Cd_fin_LE;
parts.finTE    = Cd_fin_TE;
parts.base     = Cd_base;
end
