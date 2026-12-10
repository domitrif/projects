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
