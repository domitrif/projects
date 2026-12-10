%% DOpenRocket single file version
%  Dominic Trif
%  11/28/26
% 
% Extra files needed
%   .eng motor file. Read comments under constant.enginefile
%
% All units in imperial unless stated otherwise
%
% KEY ASSUMPTIONS
%   Subsonic flight (Mach < 0.8), 1-D vertical, no wind, standard atmosphere;
%   4 flat solid fins; hollow fiberglass nose and tube; motor aft end flush
%   with the rocket's aft end; fin trailing edge flush with the aft end.
%
% REFERENCES
%   Barrowman, J. (1967), The Practical Calculation of the Aerodynamic
%   Characteristics of Slender Finned Vehicles.
%   Niskanen, S. (2013), OpenRocket Technical Documentation.

clear; clc;
clear; clc;

%% Predetermined values
constants.surfacefinish = 0.0024;      
constants.enginefile = 'motor.eng';    % Add in any .eng file. Some are provided in the "motors" folder
constants.finthickness = 0.125;
constants.launchAlt = 0;
constants.fincount = 4;
constants.wallthickness = 0.1875;      % in, nose and fuselage shell
constants.density = 0.0668;            % lbm/in^3, fiberglass (about 1.85 g/cm^3)
constants.avionicsmass = 1.5 * 2.20462262;   % 1.5 kg -> lbm
constants.avionicsfrac = 0.5;          % avionics at this fraction of nose length, from the tip

%% User inputs
valid = false;
while ~valid
    param.nosetype = strtrim(input("Pick a nosecone shape (Conical / Ogive Tangent): ", "s"));
    switch lower(param.nosetype)
        case 'conical'
            noseKey = 'cone';          % key used by nose_profile
            valid = true;
            %% Use drag function for conical later on
        case 'ogive tangent'
            noseKey = 'ogive';
            valid = true;
            %% Use drag f for ogive later on
        otherwise
            disp("Not a valid option, try again.");
    end
end
param.noselength = input("Nose Length (in): ");
param.bodylength = input("Fuselage Length (in): ");
param.bodydiameter = input("Fuselage Diameter (in): ");
param.rootchord = input("Root Chord (in): ");
param.tipchord = input("Tip Chord (in): ");
param.finspan = input("Fin Span (in): ");

%% Build the rocket struct (the local functions read rocket.geometry and rocket.fixed)
rocket.geometry.noseType = noseKey;
rocket.geometry.noseLength = param.noselength;
rocket.geometry.bodyRadius = param.bodydiameter / 2;
rocket.geometry.bodyLength = param.noselength + param.bodylength;  % total length incl. nose
rocket.geometry.rootChord = param.rootchord;
rocket.geometry.tipChord = param.tipchord;
rocket.geometry.span = param.finspan;
rocket.fixed = constants;

%% Results (inches from nose tip)
results.cgX = NaN;
results.cpX = NaN;

try
    rocket.motor = read_eng(constants.enginefile);
    [results.cgX, cgInfo] = calc_cg(rocket);                   % launch (full propellant)
    cgBurnout = calc_cg(rocket, 0);                            % all propellant gone
    fprintf('Center of gravity:  %.2f in (launch), %.2f in (burnout)\n', results.cgX, cgBurnout);
    fprintf('Launch mass: %.2f lbm\n', cgInfo.totalMass);
catch err
    warning('CG calculation failed: %s', err.message);
end

try
    [results.cpX, cpInfo] = calc_cp(rocket);
    fprintf('Center of pressure: %.2f in from the nose tip\n', results.cpX);
catch err
    warning('calc_cp failed: %s', err.message);
end

if ~isnan(results.cgX) && ~isnan(results.cpX)
    fprintf('Stability margin: %.2f calibers (launch)\n', ...
        (results.cpX - results.cgX) / param.bodydiameter);
end

%% Plots: profile (top) and altitude vs. time (bottom) in one figure
fig = figure('Position', [100 60 1100 800], 'Visible', 'on');
movegui(fig, 'onscreen');
tl = tiledlayout(2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');

ax1 = nexttile(tl);
plot_rocket(rocket, results, ax1);

%% Flight simulation
if isfield(rocket, 'motor')
    try
        flight = simulate_flight(rocket);
        fprintf('Apogee: %.0f ft above launch (%.1f s), max speed %.0f ft/s (Mach %.2f)\n', ...
            flight.apogee, flight.tApogee, flight.maxVelocity, flight.maxMach);
        ax2 = nexttile(tl);
        plot_altitude(flight, ax2);
    catch err
        warning('Flight simulation failed: %s', err.message);
    end
end

%% ========================== LOCAL FUNCTIONS ==========================
% Local functions in a script must come after all script code. The order below
% follows the data flow: geometry -> mass -> aerodynamics -> flight -> plots.

function [x, r] = nose_profile(noseType, L, R, n)
% NOSE_PROFILE  Radius vs. axial position for a nosecone.
%   [x, r] = nose_profile(noseType, L, R, n)
%   Inputs : noseType - 'cone' | 'ogive' | 'parabolic' | 'ellipsoid' | 'vonkarman'
%            L        - nosecone length [in]
%            R        - base (body) radius [in]
%            n        - number of points (default 200)
%   Outputs: x - stations from the tip (0) to L [in], row vector
%            r - radius at each station [in], row vector
%   r(end) equals R for every shape.

    if nargin < 4, n = 200; end
    x = linspace(0, L, n);
    u = x / L;   % normalized position, 0 at tip, 1 at shoulder

    switch lower(noseType)
        case 'cone'
            r = R * u;
        case 'ogive'            % tangent ogive
            rho = (R^2 + L^2) / (2*R);
            r = sqrt(rho^2 - (L - x).^2) + R - rho;
        case 'parabolic'        % full parabola (K' = 1)
            r = R * (2*u - u.^2);
        case 'ellipsoid'
            r = R * sqrt(1 - (1 - u).^2);
        case 'vonkarman'        % Haack series, C = 0
            theta = acos(1 - 2*u);
            r = (R / sqrt(pi)) * sqrt(theta - sin(2*theta) / 2);
        otherwise
            error('nose_profile:unknownType', 'Unknown nosecone type: %s', noseType);
    end

    r = real(r);   % guards against tiny negative values under sqrt at the tip
end

function motor = read_eng(filename)
% READ_ENG  Read a RASP .eng motor file (first motor in the file).
%   motor = read_eng(filename)
%   The .eng format is metric; this is the ONE place it is converted, to
%   inches, pounds-mass, and pounds-force. Fields returned:
%     name, diameter [in], length [in], propMass [lbm], totalMass [lbm],
%     casingMass [lbm] (total - propellant), time [s], thrust [lbf], burnTime [s]

    mm2in = 1 / 25.4;
    kg2lb = 2.20462262;
    N2lbf = 1 / 4.4482216;

    fid = fopen(filename, 'r');
    if fid < 0
        error('read_eng:noFile', 'Could not open engine file: %s', filename);
    end
    cleaner = onCleanup(@() fclose(fid)); 

    header = {};
    data   = zeros(0, 2);
    while true
        txtLine = fgetl(fid);
        if ~ischar(txtLine), break; end
        txtLine = strtrim(txtLine);
        if isempty(txtLine) || txtLine(1) == ';', continue; end   % comments and blanks
        tok = strsplit(txtLine);
        if isempty(header)
            header = tok;                       % name dia len delays prop total mfr
        else
            vals = str2double(tok(1:min(2, numel(tok))));
            if numel(vals) < 2 || any(isnan(vals)), break; end   % next motor starts
            data(end+1, :) = vals; %#ok<AGROW>
        end
    end

    if numel(header) < 6 || isempty(data)
        error('read_eng:badFormat', 'Engine file is not in the expected RASP format.');
    end

    motor.name       = header{1};
    motor.diameter   = str2double(header{2}) * mm2in;
    motor.length     = str2double(header{3}) * mm2in;
    motor.propMass   = str2double(header{5}) * kg2lb;
    motor.totalMass  = str2double(header{6}) * kg2lb;
    motor.casingMass = motor.totalMass - motor.propMass;
    motor.time       = data(:, 1);
    motor.thrust     = data(:, 2) * N2lbf;
    motor.burnTime   = data(end, 1);
end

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
    crossTerm = px .* py2 - px2 .* py;
    A      = 0.5 * sum(crossTerm);
    x_fins = sum((px + px2) .* crossTerm) / (6 * A);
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

function [cpX, info] = calc_cp(rocket)
% CALC_CP  Center of pressure by the Barrowman method (subsonic, small alpha).
%   [cpX, info] = calc_cp(rocket)
%   Input  : rocket.geometry (inches): noseType, noseLength, bodyLength (total,
%            nose tip to aft end), bodyRadius, rootChord, tipChord, span
%            rocket.fixed.fincount
%   Output : cpX  - CP location, inches aft of the nose tip
%            info - struct with per-component CNalpha and CP, for debugging
%                   and for the stability calculation later
%   Assumptions: body tube lift is neglected (classic Barrowman); trailing
%   edge of the fins is flush with the aft end; no boattail or transitions;
%   fin formulas intended for 3 or 4 fins.

    g    = rocket.geometry;
    N    = rocket.fixed.fincount;
    R    = g.bodyRadius;
    d    = 2 * R;
    xAft = g.bodyLength;

    %% Nosecone: CNalpha = 2 for every shape; only the CP location changes
    % Nose CP fractions: cone 2/3 of nose length, tangent ogive about 0.466
    % (standard Barrowman / model-rocketry values; see Barrowman, 1967).
    switch lower(g.noseType)
        case 'cone',  noseFrac = 0.666;   % fraction of nose length from the tip
        case 'ogive', noseFrac = 0.466;   % tangent ogive
        otherwise
            error('calc_cp:unknownNose', 'No CP fraction for nose type: %s', g.noseType);
    end
    CNa_nose = 2;
    x_nose   = noseFrac * g.noseLength;

    %% Fins (trapezoidal)
    cr = g.rootChord;
    ct = g.tipChord;
    s  = g.span;

    xRootLE = xAft - cr;             % fin root leading edge, from nose tip
    Xr      = cr - ct;               % leading-edge sweep (axial offset, root LE to tip LE)

    % Mid-chord line: root mid-chord at cr/2, tip mid-chord at Xr + ct/2 (both
    % measured aft of the root leading edge), so its axial offset is:
    midSweep = (Xr + ct/2) - cr/2;
    Lf       = sqrt(s^2 + midSweep^2);

    CNa_fins_alone = (4 * N * (s/d)^2) / (1 + sqrt(1 + (2*Lf/(cr + ct))^2));
    K_fb           = 1 + R / (s + R);              % fin-body interference factor
    CNa_fins       = K_fb * CNa_fins_alone;

    % Fin CP, measured aft of the root leading edge
    Xf     = (Xr/3) * (cr + 2*ct) / (cr + ct) ...
           + (1/6) * ((cr + ct) - (cr*ct) / (cr + ct));
    x_fins = xRootLE + Xf;

    %% Combine: CNalpha-weighted average of component CP locations
    CNa_total = CNa_nose + CNa_fins;
    cpX = (CNa_nose * x_nose + CNa_fins * x_fins) / CNa_total;

    info.CNa_nose  = CNa_nose;
    info.CNa_fins  = CNa_fins;
    info.CNa_total = CNa_total;
    info.x_nose    = x_nose;
    info.x_fins    = x_fins;
    info.K_fb      = K_fb;
end

function [rho, a, mu, T] = atmosphere(h)
% ATMOSPHERE  International Standard Atmosphere, imperial units.
%   [rho, a, mu, T] = atmosphere(h)
%   Input  : h   - altitude above sea level [ft] (scalar or array)
%   Outputs: rho - density [slug/ft^3]
%            a   - speed of sound [ft/s]
%            mu  - dynamic viscosity [slug/(ft s)] (Sutherland's law)
%            T   - temperature [deg R]
%   Troposphere to 36,089 ft, isothermal above that.

    T0 = 518.67;  lapse = 0.00356616;  rho0 = 0.0023769;
    g0 = 32.174;  Rgas  = 1716.49;     hTrop = 36089;
    expo = g0 / (Rgas * lapse) - 1;            % about 4.2559

    h   = max(h, 0);
    T   = T0 - lapse * min(h, hTrop);
    rho = rho0 * (T ./ T0) .^ expo;

    above = h > hTrop;
    if any(above(:))
        T11   = T0 - lapse * hTrop;
        rho11 = rho0 * (T11 / T0) ^ expo;
        rho(above) = rho11 * exp(-g0 * (h(above) - hTrop) / (Rgas * T11));
    end

    a  = sqrt(1.4 * Rgas * T);
    mu = 2.2697e-8 * T .^ 1.5 ./ (T + 198.72);
end

function G = drag_geometry(rocket)
% DRAG_GEOMETRY  Geometry terms the drag model needs, computed once per rocket.
%   G = drag_geometry(rocket)
%   Takes the rocket struct (inches) and returns a struct in FEET and FT^2:
%     Aref (body cross-section), Lref (total length), fineness (length/diameter),
%     Sbody (wetted area of nose + tube), Sfin (wetted area of all fins, both
%     sides), tOverC (fin thickness / mean chord), finFrontal (N * t * span),
%     cos2Sweep (cos^2 of the fin leading-edge sweep angle), rough (roughness).

    g = rocket.geometry;
    c = rocket.fixed;
    in2ft = 1/12;

    R = g.bodyRadius;  L = g.noseLength;  xAft = g.bodyLength;
    cr = g.rootChord;  ct = g.tipChord;   s = g.span;
    N  = c.fincount;   thk = c.finthickness;

    % Nose wetted area: integral of 2*pi*r ds along the profile
    [x, r] = nose_profile(g.noseType, L, R, 400);
    ds     = sqrt(diff(x).^2 + diff(r).^2);
    rm     = (r(1:end-1) + r(2:end)) / 2;
    S_nose = sum(2 * pi * rm .* ds);
    S_tube = 2 * pi * R * (xAft - L);

    cMean = (cr + ct) / 2;
    Afin  = cMean * s;
    tanLE = (cr - ct) / s;                 % leading-edge sweep (trailing edge is vertical)

    G.Aref        = pi * R^2          * in2ft^2;
    G.Lref        = xAft              * in2ft;
    G.fineness    = xAft / (2 * R);
    G.Sbody       = (S_nose + S_tube) * in2ft^2;
    G.Sfin        = 2 * N * Afin      * in2ft^2;
    G.tOverC      = thk / cMean;
    G.finFrontal  = N * thk * s       * in2ft^2;
    G.cos2Sweep   = 1 / (1 + tanLE^2);
    G.rough       = c.surfacefinish   * in2ft;
end

function [Cd, parts] = calc_cd(G, M, Re)
% CALC_CD  Zero-angle-of-attack drag coefficient, referenced to body cross-section.
%   [Cd, parts] = calc_cd(G, M, Re)
%   Inputs : G  - struct from drag_geometry
%            M  - Mach number
%            Re - Reynolds number based on total rocket length
%   Outputs: Cd    - total drag coefficient
%            parts - struct with each contribution, so terms can be tuned one at a time
%   First-pass model, intended for M < 0.8 (no wave drag is modeled).
%   Sources: form factors and base-drag constants follow the approach in Niskanen,
%   OpenRocket Technical Documentation (2013); the roughness floor is the
%   Schlichting fully-rough flat-plate result. Constants are approximate, so
%   validate against OpenRocket and tune.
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

function flight = simulate_flight(rocket)
% SIMULATE_FLIGHT  1-D vertical flight from liftoff to apogee.
%   flight = simulate_flight(rocket)
%   Input  : rocket with geometry, fixed (incl. launchAlt [in], surfacefinish [in]),
%            and motor (from read_eng; lbf, lbm, s).
%   Output : flight.t [s], flight.h [ft above launch], flight.v [ft/s], flight.mach,
%            flight.Cd, flight.mass [lbm], plus apogee, tApogee, maxVelocity,
%            maxMach, tBurn.
%   Internally uses feet, slugs, lbf, seconds. Forces: thrust, drag, gravity.
%   Mass falls with the impulse delivered. No wind, no rail, no descent phase.

    P.g0 = 32.174;                              % ft/s^2
    motor = rocket.motor;
    P.h0 = rocket.fixed.launchAlt / 12;         % launch altitude above sea level [ft]
    P.G  = drag_geometry(rocket);

    %% Mass
    [~, mi] = calc_cg(rocket);                  % total launch mass includes full propellant
    P.propLbm = motor.propMass;
    P.dryLbm  = mi.totalMass - P.propLbm;

    %% Thrust curve and cumulative impulse (force in lbf)
    tt = motor.time(:);   TT = motor.thrust(:);
    if tt(1) > 0, tt = [0; tt]; TT = [0; TT]; end
    P.tt = tt;  P.TT = TT;
    P.imp   = cumtrapz(tt, TT);
    P.Itot  = P.imp(end);
    P.tBurn = tt(end);

    if max(TT) <= (P.dryLbm + P.propLbm)
        error('simulate_flight:noLiftoff', ...
            'Peak thrust (%.1f lbf) does not exceed launch weight (%.1f lbf).', ...
            max(TT), P.dryLbm + P.propLbm);
    end

    %% Integrate (state = [altitude; velocity])
    opts = odeset('Events', @(t, y) flightEvents(t, y, P), ...
                  'MaxStep', 0.05, 'RelTol', 1e-6, 'AbsTol', 1e-6);
    [t, y] = ode45(@(t, y) flightRhs(t, y, P), [0 600], [0; 0], opts);

    h = y(:, 1);
    v = y(:, 2);

    %% Post-process: Mach, drag coefficient, and mass at every saved time step
    n = numel(t);
    mach = zeros(n, 1);  CdHist = zeros(n, 1);  massHist = zeros(n, 1);
    for k = 1:n
        [rho, a, mu] = atmosphere(P.h0 + max(h(k), 0));
        mach(k)     = abs(v(k)) / a;
        CdHist(k)   = calc_cd(P.G, mach(k), rho * abs(v(k)) * P.G.Lref / mu);
        massHist(k) = massLbm(t(k), P);
    end

    [apogee, iMax] = max(h);
    flight.t = t;  flight.h = h;  flight.v = v;
    flight.mach = mach;  flight.Cd = CdHist;  flight.mass = massHist;
    flight.apogee      = apogee;          % ft above launch level
    flight.apogeeMSL   = apogee + P.h0;   % ft above sea level
    flight.tApogee     = t(iMax);
    flight.maxVelocity = max(v);
    flight.maxMach     = max(mach);
    flight.tBurn       = P.tBurn;

    if flight.maxMach > 0.8
        warning('simulate_flight:mach', ...
            ['Max Mach is %.2f. Barrowman and this drag model assume subsonic flight ' ...
             '(below about 0.8), so drag is underestimated and apogee is optimistic.'], flight.maxMach);
    end
end

function T = thrustAt(t, P)
% THRUSTAT  Thrust [lbf] at time t, linearly interpolated; zero outside the curve.
    T = interp1(P.tt, P.TT, t, 'linear', 0);
end

function m = massLbm(t, P)
% MASSLBM  Rocket mass [lbm] at time t; propellant falls with delivered impulse.
    delivered = interp1(P.tt, P.imp, min(t, P.tBurn), 'linear') / P.Itot;
    m = P.dryLbm + P.propLbm * (1 - delivered);
end

function dy = flightRhs(tNow, state, P)
% FLIGHTRHS  Equations of motion: d[h; v]/dt for thrust, drag, and gravity.
    hh = state(1);  vv = state(2);
    m  = massLbm(tNow, P) / P.g0;               % slugs
    T  = thrustAt(tNow, P);                     % lbf
    if hh <= 0 && vv <= 0 && T <= m * P.g0      % sitting on the pad
        dy = [0; 0];
        return
    end
    [rho, a, mu] = atmosphere(P.h0 + max(hh, 0));
    Cd = calc_cd(P.G, abs(vv) / a, rho * abs(vv) * P.G.Lref / mu);
    D  = 0.5 * rho * vv * abs(vv) * Cd * P.G.Aref;   % lbf, signed to oppose motion
    dy = [vv; (T - D) / m - P.g0];
end

function [value, isterminal, direction] = flightEvents(tNow, state, P)
% FLIGHTEVENTS  Stop at apogee (velocity crosses zero after burnout) or on ground return.
    if tNow < P.tBurn, apogeeVal = 1; else, apogeeVal = state(2); end
    groundVal = state(1);
    if tNow < 0.5, groundVal = 1; end            % ignore the pad at the start
    value      = [apogeeVal; groundVal];
    isterminal = [1; 1];
    direction  = [-1; -1];
end

function ax = plot_rocket(rocket, results, ax)
% PLOT_ROCKET  To-scale side profile with CG and CP markers.
%   ax = plot_rocket(rocket, results, ax)
%   Inputs : rocket  - struct; uses rocket.geometry (all lengths in inches):
%                        noseType, noseLength, bodyLength (total, nose tip to
%                        aft end), bodyRadius, rootChord, tipChord, span
%            results - struct with fields cgX and cpX [in from nose tip];
%                      NaN or missing values are skipped
%            ax      - (optional) axes handle to draw into
%   Output : ax - axes handle
%   All positions and plot axes are in inches.
%   Assumes bodyLength INCLUDES the nosecone. Change xAft if you decide otherwise.
%   Fins are drawn as one pair (top and bottom) as a side-view simplification.

    g = rocket.geometry;
    if nargin < 3 || isempty(ax)
        fig = figure('Position', [100 200 1200 350], 'Visible', 'on');
        movegui(fig, 'onscreen');   % pull the window back if it opened off-screen
        ax = axes(fig);
    end
    hold(ax, 'on');

    s    = 1;                  % drawn in inches, no unit scaling
    R    = g.bodyRadius;
    L    = g.noseLength;
    xAft = g.bodyLength;

    finColor  = [0.55 0.65 0.80];
    bodyColor = [0.85 0.85 0.85];
    noseColor = [0.75 0.55 0.45];

    % --- Fins first, so the body draws over the roots ----------------------
    fx = [xAft - g.rootChord, xAft, xAft, xAft - g.tipChord];
    fy = [R,                  R,    R + g.span, R + g.span];
    patch(ax, s*fx,  s*fy, finColor, 'EdgeColor', 'k');
    patch(ax, s*fx, -s*fy, finColor, 'EdgeColor', 'k');

    % --- Body tube ---------------------------------------------------------
    patch(ax, s*[L xAft xAft L], s*[R R -R -R], bodyColor, 'EdgeColor', 'k');

    % --- Nosecone (top edge, then mirrored bottom edge as one closed shape) -
    [x, r] = nose_profile(g.noseType, L, R, 200);
    patch(ax, s*[x fliplr(x)], s*[r -fliplr(r)], noseColor, 'EdgeColor', 'k');

    % --- Centerline --------------------------------------------------------
    plot(ax, s*[0 xAft], [0 0], 'k-.', 'LineWidth', 0.5);

    % --- CG and CP markers (skipped if missing or NaN) ----------------------
    handles = gobjects(0);
    names   = {};
    yLab = (R + g.span) * 1.1;   % label height, clear of body and fins
    if isfield(results, 'cgX') && ~isnan(results.cgX)
        plot(ax, s*[results.cgX results.cgX], s*[0 -yLab], 'b--', 'LineWidth', 1);
        text(ax, s*results.cgX, -s*yLab, sprintf('CG = %.2f in', results.cgX), ...
            'Color', 'b', 'HorizontalAlignment', 'center', ...
            'VerticalAlignment', 'top', 'FontWeight', 'bold');
        handles(end+1) = plot(ax, s*results.cgX, 0, 'o', 'MarkerSize', 10, ...
            'MarkerFaceColor', 'b', 'MarkerEdgeColor', 'k');
        names{end+1} = 'Center of gravity';
    end
    if isfield(results, 'cpX') && ~isnan(results.cpX)
        plot(ax, s*[results.cpX results.cpX], s*[0 yLab], 'r--', 'LineWidth', 1);
        text(ax, s*results.cpX, s*yLab, sprintf('CP = %.2f in', results.cpX), ...
            'Color', 'r', 'HorizontalAlignment', 'center', ...
            'VerticalAlignment', 'bottom', 'FontWeight', 'bold');
        handles(end+1) = plot(ax, s*results.cpX, 0, '^', 'MarkerSize', 10, ...
            'MarkerFaceColor', 'r', 'MarkerEdgeColor', 'k');
        names{end+1} = 'Center of pressure';
    end
    if ~isempty(handles)
        legend(ax, handles, names, 'Location', 'northeast');
    end

    % --- Stability margin in the title, colored by value --------------------
    ttl = 'Rocket profile';
    ttlColor = 'k';
    if numel(handles) == 2
        cal = (results.cpX - results.cgX) / (2*R);
        ttl = sprintf('Stability margin: %.2f calibers', cal);
        if cal < 1, ttlColor = [0.8 0 0]; else, ttlColor = [0 0.5 0]; end
    end
    title(ax, ttl, 'Color', ttlColor);

    % --- True scale: equal axes, padded limits ------------------------------
    axis(ax, 'equal');
    pad = 0.05 * xAft;
    xlim(ax, s*[-pad, xAft + pad]);
    ylim(ax, s*[-(R + g.span) * 1.5, (R + g.span) * 1.5]);
    xlabel(ax, 'Distance from nose tip (in)');
    ylabel(ax, 'Radius (in)');
    grid(ax, 'on');
    box(ax, 'on');
    drawnow;
end

function ax = plot_altitude(flight, ax)
% PLOT_ALTITUDE  Altitude vs. time, with burnout and apogee marked.
%   ax = plot_altitude(flight, ax)
%   Input  : flight - struct from simulate_flight; ax - (optional) axes handle
%   Altitude is in feet above the launch level.

    if nargin < 2 || isempty(ax)
        fig = figure('Position', [150 150 900 450], 'Visible', 'on');
        movegui(fig, 'onscreen');
        ax = axes(fig);
    end
    hold(ax, 'on');

    plot(ax, flight.t, flight.h, 'b-', 'LineWidth', 1.8);

    % Burnout point
    hBurn = interp1(flight.t, flight.h, min(flight.tBurn, flight.t(end)));
    plot(ax, flight.tBurn, hBurn, 'ks', 'MarkerFaceColor', [1 0.7 0.2], 'MarkerSize', 8);
    text(ax, flight.tBurn, hBurn, '  Burnout', 'VerticalAlignment', 'top');

    % Apogee point
    plot(ax, flight.tApogee, flight.apogee, 'ro', 'MarkerFaceColor', 'r', 'MarkerSize', 8);
    text(ax, flight.tApogee, flight.apogee, sprintf('  Apogee: %.0f ft', flight.apogee), ...
        'VerticalAlignment', 'bottom', 'FontWeight', 'bold');

    grid(ax, 'on');
    box(ax, 'on');
    xlabel(ax, 'Time (s)');
    ylabel(ax, 'Altitude above launch (ft)');
    title(ax, sprintf('Altitude vs. time  (apogee %.0f ft at %.1f s)', flight.apogee, flight.tApogee));
    xlim(ax, [0, flight.t(end) * 1.1]);
    ylim(ax, [0, flight.apogee * 1.15]);
    drawnow;
end
