function ax = plot_altitude(sim, ax)
% PLOT_ALTITUDE  Altitude vs. time, w/ burnout and apogee marked.
%   ax = plot_altitude(sim, ax)
%   Input  : sim - struct from simulate_flight; ax - (optional) axes handle
%   Altitude is in feet above the launch level.

if nargin < 2 || isempty(ax)
    fig = figure('Position', [150 150 900 450], 'Visible', 'on');
    movegui(fig, 'onscreen');
    ax = axes(fig);
end
hold(ax, 'on');

plot(ax, sim.t, sim.h, 'b-', 'LineWidth', 1.8);

% Burnout point
hBurn = interp1(sim.t, sim.h, min(sim.tBurn, sim.t(end)));
plot(ax, sim.tBurn, hBurn, 'ks', 'MarkerFaceColor', [1 0.7 0.2], 'MarkerSize', 8);
text(ax, sim.tBurn, hBurn, '  Burnout', 'VerticalAlignment', 'top');

% Apogee point
plot(ax, sim.tApogee, sim.apogee, 'ro', 'MarkerFaceColor', 'r', 'MarkerSize', 8);
text(ax, sim.tApogee, sim.apogee, sprintf('  Apogee: %.0f ft', sim.apogee), ...
    'VerticalAlignment', 'bottom', 'FontWeight', 'bold');

grid(ax, 'on');
box(ax, 'on');
xlabel(ax, 'Time (s)');
ylabel(ax, 'Altitude above launch (ft)');
title(ax, sprintf('Altitude vs. time  (apogee %.0f ft at %.1f s)', sim.apogee, sim.tApogee));
xlim(ax, [0, sim.t(end) * 1.1]);
ylim(ax, [0, sim.apogee * 1.15]);
drawnow;
end
