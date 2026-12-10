function [cpX, info] = calc_cp(rocket)
g    = rocket.geometry;
N    = rocket.fixed.fincount;
R    = g.bodyRadius;
d    = 2 * R;
xAft = g.bodyLength;

%% Nosecone: CNalpha = 2 for every shape; only the CP location changes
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
