function [x, r] = nose_profile(noseType, L, R, n)
% NOSE_PROFILE  Radius vs. axial position for a nosecone.
%   [x, r] = nose_profile(noseType, L, R, n)
%   Inputs : noseType - 'cone' | 'ogive' |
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
    otherwise
        error('nose_profile:unknownType', 'Unknown nosecone type: %s', noseType);
end

r = real(r);   % guards against tiny negative values under sqrt at the tip
end
