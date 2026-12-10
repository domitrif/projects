clear, clc

%% main.m -- all lengths in inches

%% Predetermined values
constants.surfacefinish = 0.0024;      % roughly regular paint
constants.enginefile = "C:\Users\domin\Documents\MATLAB\Matlab class\DOpenRocket\Motors\Cesaroni_30795O25000-P.eng";
% Change above file as you like by replacing "motor.eng" with its file path. 
% Example .eng files are provided in the motors file, or use any .eng of
% your own. Lots can be found on thrustcurve.org.
constants.finthickness = 0.125;
constants.launchAlt = 0;
constants.fincount = 4;
constants.wallthickness = 0.1875;      % in, nose and fuselage shell
constants.density = 0.0668;            % lbm/in^3, fiberglass (abt 1.85 g/cm^3)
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
            %% Use drag f for conical later 
        case 'ogive tangent'
            noseKey = 'ogive';
            valid = true;
            %% Use drag f for ogive later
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

%% Bridge to plot_rocket 

rocket.geometry.noseType = noseKey;
rocket.geometry.noseLength = param.noselength;
rocket.geometry.bodyRadius = param.bodydiameter / 2;
rocket.geometry.bodyLength = param.noselength + param.bodylength;  % total length w/ nose
rocket.geometry.rootChord = param.rootchord;
rocket.geometry.tipChord = param.tipchord;
rocket.geometry.span = param.finspan;
rocket.fixed = constants;

%% Results (in from nose tip)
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

%% Flight sim
if isfield(rocket, 'motor')
    try
        sim = simulate_flight(rocket);
        fprintf('Apogee: %.0f ft above launch (%.1f s), max speed %.0f ft/s (Mach %.2f)\n', ...
            sim.apogee, sim.tApogee, sim.maxVelocity, sim.maxMach);
        ax2 = nexttile(tl);
        plot_altitude(sim, ax2);
    catch err
        warning('Flight simulation failed: %s', err.message);
    end
end

