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
