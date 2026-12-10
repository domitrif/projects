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
