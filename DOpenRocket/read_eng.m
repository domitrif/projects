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
cleaner = onCleanup(@() fclose(fid)); %#ok<NASGU>

header = {};
data   = zeros(0, 2);
while true
    line = fgetl(fid);
    if ~ischar(line), break; end
    line = strtrim(line);
    if isempty(line) || line(1) == ';', continue; end   % comments and blanks
    tok = strsplit(line);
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
