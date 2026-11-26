function results = cathode_sizing(varargin)
% CATHODE_SIZING  Sizing tool for the cathodes of a small argon Hall effect
% thruster (MSc IRP, Cranfield University, 2026).
%
% HOW TO USE
%   1. Change the numbers in Section 1 (INPUTS), save, then type
%        cathode_sizing
%      in the MATLAB command window (the file must be in the current folder).
%   2. Or leave the file alone and give new inputs when you call it, as
%      name-value pairs using the names from Section 1, for example
%        cathode_sizing('fil.I_em', 0.8)
%        cathode_sizing('fil.d', 0.3e-3, 'fil.L', 0.10, 'lim.heater_I', 7)
%        cathode_sizing('hc.P_d', 200, 'hc.V_d', 250)
%   3. Read the printed results. Two figures are saved as PNG files in the
%      current folder: collector_iv.png and emission_vs_heater.png.
%   To keep the numbers, call it as   r = cathode_sizing;   instead.
%
% WHAT IT CALCULATES
%   A. Filament cathodes (thoriated or pure tungsten wire): temperature,
%      heater current, voltage and power for a required emission current,
%      with heat conducted into the cold joints at both ends of the wire.
%   B. Cathode test rig: collector voltage needed to draw the emission
%      current, and the emission reached at each heater current.
%   C. Hollow cathode (LaB6 insert, argon): insert length and temperature,
%      keeper, orifice pressure and heater, for a given discharge power.
%   D. Validation of the hollow-cathode method against three published
%      cathodes (fixed literature cases, not inputs).
%
% The four spreadsheets of the thesis hold the same calculations:
%   Bare_W_Filament_Calculator.xlsx, thoriated tungsten sizing and
%   calculation.xlsx, Langmuir_Sheet.xlsx and
%   Hollow_Cathode_Design_Sizing_Tool_UPDATED.xlsx.
%


% =========================================================================
% 1. INPUTS  (change these)
% =========================================================================

% --- A. Filament cathode -------------------------------------------------
fil.I_em     = 0.60;      % emission current needed, A (= discharge current)
fil.margin   = 1.5;       % design margin on the emission current, -
fil.d        = 0.25e-3;   % wire diameter, m
fil.L        = 0.14;      % exposed wire length between the two joints, m
fil.T_joint  = 600;       % temperature of the joints (copper tubes), K

% One row per emitter to size: name, material, emittance at 2000 K and at
% 3000 K (linear in between). Material is 'W-ThO2' or 'W'.
fil.cases = {
    'Phase-2 thoriated W',   'W-ThO2', 0.26,  0.26
    'Bare W reference',      'W',      0.318, 0.346
    };

% Limits to check the result against
lim.heater_I   = 7;       % heater supply current limit, A
lim.heater_V   = 15;      % heater supply voltage limit, V
lim.pin_I      = 8;       % current rating of one feedthrough pin, A

% --- B. Cathode test rig (collector) -------------------------------------
rig.r_collector  = 0.0259;                   % collector inner radius, m
rig.V_max        = 600;                      % collector supply limit, V
rig.heater_steps = [3.00 3.25 3.50 3.75 4.00];   % heater currents, A

% --- C. Hollow cathode ---------------------------------------------------
hc.P_d          = 150;       % thruster discharge power, W
hc.V_d          = 300;       % discharge voltage, V
hc.mdot_anode   = 0.175e-6;  % anode argon flow, kg/s
hc.utilisation  = 0.8;       % mass utilisation, -
hc.margin       = 1.5;       % margin on the emission current, -
hc.seed         = 0.1;       % seed current as a fraction of emission, -
hc.D_i          = 2e-3;      % insert inner diameter, m
hc.L_i          = 10e-3;     % insert length, m
hc.T_op         = 1800;      % insert operating temperature, K
hc.dphi_dirty   = 0.15;      % work-function rise if contaminated, eV
hc.V_k          = 400;       % keeper voltage, V
hc.gap          = 2.25e-3;   % insert-keeper gap, m
hc.d_o          = 0.5e-3;    % orifice diameter, m
hc.flow_sccm    = 2.0;       % cathode flow, sccm
hc.clausing     = 0.357;     % Clausing factor of the orifice, -
hc.heater_OD    = 10e-3;     % heater outer diameter, m
hc.heater_L     = 10e-3;     % heated length, m
hc.P_heater     = 130;       % chosen heater power, W
hc.wire_d       = 0.25e-3;   % tantalum heater wire diameter, m
hc.wire_L       = 0.24;      % tantalum heater wire length, m

% --- Options -------------------------------------------------------------
opt.validation = true;       % print the three published-cathode checks
opt.figures    = true;       % save the two PNG figures
opt.lengths    = 0.06:0.02:0.16;   % was []
% --- Inputs given when calling the tool replace the values above ---------
if mod(numel(varargin), 2) ~= 0
    error('Give inputs as name-value pairs, e.g. cathode_sizing(''fil.I_em'', 0.8)');
end
for n = 1:2:numel(varargin)
    name = varargin{n};
    value = varargin{n + 1};
    parts = strsplit(name, '.');
    if numel(parts) ~= 2
        error('Input name "%s" must look like fil.I_em or hc.P_d.', name);
    end
    switch parts{1}
        case 'fil', s0 = fil;
        case 'lim', s0 = lim;
        case 'rig', s0 = rig;
        case 'hc',  s0 = hc;
        case 'opt', s0 = opt;
        otherwise
            error('Unknown group "%s". Use fil, lim, rig, hc or opt.', parts{1});
    end
    if ~isfield(s0, parts{2})
        error('Unknown input "%s". Check the names in Section 1.', name);
    end
    s0.(parts{2}) = value;
    switch parts{1}
        case 'fil', fil = s0;
        case 'lim', lim = s0;
        case 'rig', rig = s0;
        case 'hc',  hc = s0;
        case 'opt', opt = s0;
    end
    fprintf('Input changed: %s = %s\n', name, mat2str(value));
end

% =========================================================================
% 2. CALCULATIONS  (no need to change anything below)
% =========================================================================

k = constants();

% A. Filament cathodes
fprintf('\n=============== A. FILAMENT CATHODES ===============\n');
fprintf('Emission %.2f A (margin x%.1f), wire %.2f mm x %.3f m, joints %.0f K\n', ...
    fil.I_em, fil.margin, fil.d * 1e3, fil.L, fil.T_joint);
n_cases = size(fil.cases, 1);
filaments = cell(n_cases, 1);
for c = 1:n_cases
    filaments{c} = filament_case(fil, c, lim, k);
end

% B. Test rig, using the first filament case
fprintf('\n=============== B. CATHODE TEST RIG ===============\n');
rig_out = collector(fil, rig, filaments{1}, k);

% C. Hollow cathode
fprintf('\n=============== C. HOLLOW CATHODE (ARGON) ===============\n');
hc_out = argon_design(hc, k);

% D. Validation
if opt.validation
    fprintf('\n=============== D. VALIDATION CASES ===============\n');
    case_ozturk(k);
    case_ahmed(k);
    case_montero(k);
end

if opt.figures
    plot_collector(rig_out, fil.I_em);
    plot_emission(fil, filaments, k);
    fprintf('\nFigures saved: collector_iv.png, emission_vs_heater.png\n');
end

if nargout > 0
    results.filaments = filaments;
    results.rig = rig_out;
    results.hollow_cathode = hc_out;
end
end


% =========================================================================
% Physical constants and material data
% =========================================================================
function k = constants()
k.E     = 1.602176634e-19;      % elementary charge, C
k.KB    = 1.380649e-23;         % Boltzmann constant, J/K
k.ME    = 9.1093837e-31;        % electron mass, kg
k.EPS0  = 8.8541878128e-12;     % vacuum permittivity, F/m
k.SIGMA = 5.670374e-8;          % Stefan-Boltzmann constant, W/m^2/K^4
k.RGAS  = 8.314462618;          % gas constant, J/mol/K
k.NA    = 6.02214076e23;        % Avogadro number, 1/mol
k.GAMMA = 5 / 3;                % ratio of specific heats, monatomic gas
k.SCCM  = 101325e-6 / (k.RGAS * 273.15) / 60;   % mol/s per sccm
k.T_WALL = 300;                 % surroundings for radiation, K

k.M_AR = 0.039948;              % argon molar mass, kg/mol
k.M_XE = 0.131293;              % xenon molar mass, kg/mol

% Emission constants [A_G in A/m^2/K^2, phi in eV]
k.PURE_W = [6.0e5, 4.54];       % Wolf (1995)
k.W_THO2 = [3.0e4, 2.63];       % thoriated tungsten, Wolf (1995)
k.LAB6   = [2.9e5, 2.66];       % Lafferty (1951), as used by Goebel and Katz
k.BAO_W  = 1.2e6;               % Cronin (1981), phi = 1.67 + 2.82e-4 T

% Thermal conductivity of tungsten, Ho, Powell and Liley (1972)
k.KW_T = [300 500 1000 1500 2000 2500 3000];     % K
k.KW_K = [174 146 118  107  98   94   90  ];     % W/m/K
end

function rho = rho_tungsten(T)
% Resistivity of tungsten, Cezairliyan and McClure (1971), ohm m.
rho = (-14.08 + 3.515e-2 * T) * 1e-8;
end

function kw = k_tungsten(T, k)
kw = interp1(k.KW_T, k.KW_K, min(max(T, 300), 3000));
end

function ag = emitter_constants(material, k)
switch material
    case 'W-ThO2'
        ag = k.W_THO2;
    case 'W'
        ag = k.PURE_W;
    otherwise
        error('Material must be ''W-ThO2'' or ''W''.');
end
end


% =========================================================================
% Basic relations
% =========================================================================
function J = richardson(T, A_G, phi, k)
% Richardson-Dushman current density, A/m^2.
J = A_G .* T.^2 .* exp(-k.E * phi ./ (k.KB * T));
end

function T = emission_temperature(J, A_G, phi, T, k)
% Temperature that gives current density J (Newton iteration on ln J).
for i = 1:50
    f = log(A_G * T^2) - k.E * phi / (k.KB * T) - log(J);
    dfdT = 2 / T + k.E * phi / (k.KB * T^2);
    step = f / dfdT;
    T = T - step;
    if abs(step) < 1e-9
        break
    end
end
end

function [factor, dphi] = schottky_factor(T, V, gap, k)
% Increase in emission from the field E = V/gap.
dphi = sqrt(k.E * (V / gap) / (4 * pi * k.EPS0));      % in volts
factor = exp(k.E * dphi / (k.KB * T));
end

function I = child_langmuir(V, gap, area, k)
% Space-charge-limited current for a planar gap, A.
I = (4 * k.EPS0 / 9) * sqrt(2 * k.E / k.ME) * V.^1.5 / gap^2 * area;
end

function P = choked_pressure(mdot, d_orifice, M, k)
% Insert pressure for choked flow through the orifice, Pa (gas at 1000 K).
area = pi * d_orifice^2 / 4;
flow = sqrt(k.GAMMA * M / (k.RGAS * 1000)) * ...
    (2 / (k.GAMMA + 1))^((k.GAMMA + 1) / (2 * (k.GAMMA - 1)));
P = mdot / (area * flow);
end

function P = free_molecular_pressure(mdot, d_orifice, M, clausing, k)
% Upper bound on insert pressure for free-molecular flow, Pa (1000 K).
area = pi * d_orifice^2 / 4;
P = mdot / (clausing * area) * sqrt(2 * pi * k.RGAS * 1000 / M);
end

function p = pct(calc, ref)
p = 100 * (calc - ref) / ref;
end


% =========================================================================
% A. Filament cathode
% =========================================================================
function out = filament_case(fil, c, lim, k)
name = fil.cases{c, 1};
ag = emitter_constants(fil.cases{c, 2}, k);
emis = [fil.cases{c, 3}, fil.cases{c, 4}];
A_c = pi * fil.d^2 / 4;

% Uniform wire (no end losses): the quick hand estimate
J = fil.I_em / (pi * fil.d * fil.L);
T_u = emission_temperature(J, ag(1), ag(2), 2000, k);
e_u = emittance(T_u, emis);
P_u = e_u * k.SIGMA * pi * fil.d * fil.L * T_u^4 + ...
      fil.I_em * (ag(2) + 2 * k.KB * T_u / k.E);
R_u = rho_tungsten(T_u) * fil.L / A_c;
R_cold = 5.45e-8 * fil.L / A_c;

% With conduction into the joints: the design values
s = size_filament(fil.I_em, ag, emis, fil, k);
m = size_filament(fil.I_em * fil.margin, ag, emis, fil, k);
L_eff = fil.I_em / (richardson(s.T_peak, ag(1), ag(2), k) * pi * fil.d);

fprintf('\n--- %s (%s, emittance %.3f-%.3f) ---\n', name, fil.cases{c, 2}, emis);
fprintf('                         uniform wire   with joints   with margin\n');
fprintf('Temperature (peak), K    %10.0f   %11.0f   %11.0f\n', T_u, s.T_peak, m.T_peak);
fprintf('Heater current, A        %10.2f   %11.2f   %11.2f\n', sqrt(P_u / R_u), s.I_h, m.I_h);
fprintf('Heater voltage, V        %10.2f   %11.2f   %11.2f\n', sqrt(P_u * R_u), s.V_h, m.V_h);
fprintf('Heater power, W          %10.1f   %11.1f   %11.1f\n', P_u, s.P, m.P);
fprintf('Radiated / electron cooling / into joints: %.1f / %.2f / %.1f W\n', ...
    s.P_rad, s.P_el, s.P_joint);
fprintf('Effective emitting length %.3f m of %.3f m\n', L_eff, fil.L);
fprintf('Hot / cold resistance    %.3f / %.3f ohm\n', s.V_h / s.I_h, R_cold);
fprintf('Current if switched on at constant voltage: %.0f A (use constant current)\n', ...
    s.V_h / R_cold);

% Checks
check(m.I_h <= lim.heater_I, sprintf('heater current with margin %.2f A, supply limit %.1f A', m.I_h, lim.heater_I));
check(m.V_h <= lim.heater_V, sprintf('heater voltage with margin %.2f V, supply limit %.1f V', m.V_h, lim.heater_V));
pins = ceil(s.I_h / lim.pin_I);
check(pins == 1, sprintf('%.2f A on %.0f A pins: %d pin(s) per lead needed', s.I_h, lim.pin_I, pins));

out = s;
out.name = name;
out.material = fil.cases{c, 2};
out.emittance = emis;
out.ag = ag;
out.margin_case = m;
out.T_uniform = T_u;
out.L_eff = L_eff;
out.R_cold = R_cold;
end

function check(ok, text)
if ok
    fprintf('  OK     %s\n', text);
else
    fprintf('  CHECK  %s\n', text);
end
end

function e = emittance(T, emis)
e = emis(1) + (emis(2) - emis(1)) * (T - 2000) / 1000;
end

function s = size_filament(I_target, ag, emis, fil, k)
% Heater current that gives emission I_target, by bisection.
lo = 0.1;
hi = 30;
for i = 1:60
    I = 0.5 * (lo + hi);
    s = wire_profile(I, ag, emis, fil, k);
    if s.I_em > I_target
        hi = I;
    else
        lo = I;
    end
    if hi - lo < 1e-5
        break
    end
end
end

function s = wire_profile(I, ag, emis, fil, k)
% Temperature along the wire for heater current I. Steady heat balance
% per unit length, solved by finite differences and Newton iteration:
%   d/dx(k A_c dT/dx) + I^2 rho/A_c - radiation - electron cooling = 0,
% with T = T_joint at both ends.
N = 201;
x = linspace(0, fil.L, N)';
h = x(2) - x(1);
A_c = pi * fil.d^2 / 4;
per = pi * fil.d;

q = @(T) I^2 * rho_tungsten(T) / A_c ...
    - per * k.SIGMA * emittance(T, emis) .* (T.^4 - k.T_WALL^4) ...
    - per * richardson(T, ag(1), ag(2), k) .* (ag(2) + 2 * k.KB * T / k.E);

% starting guess: local balance in the middle, cold at the joints
lo = 300;
hi = 4000;
for i = 1:60
    mid = 0.5 * (lo + hi);
    if q(mid) > 0
        lo = mid;
    else
        hi = mid;
    end
end
T = fil.T_joint + (lo - fil.T_joint) * tanh(min(x, fil.L - x) / 0.005);

for it = 1:100
    kw = k_tungsten(T, k);
    kf = 0.5 * (kw(1:end-1) + kw(2:end));            % at cell faces
    Ti = T(2:end-1);
    F = A_c * (kf(2:end) .* (T(3:end) - Ti) - kf(1:end-1) .* (Ti - T(1:end-2))) / h^2 + q(Ti);
    dq = (q(Ti + 0.01) - q(Ti - 0.01)) / 0.02;
    main = -A_c * (kf(2:end) + kf(1:end-1)) / h^2 + dq;
    off = A_c * kf(2:end-1) / h^2;
    n = N - 2;
    Jac = spdiags([[off; 0], main, [0; off]], [-1 0 1], n, n);
    dT = -(Jac \ F);
    dT = max(min(dT, 200), -200);
    T(2:end-1) = max(Ti + dT, 250);
    if max(abs(dT)) < 1e-6
        break
    end
end

J = richardson(T, ag(1), ag(2), k);
s.I_h = I;
s.x = x;
s.T = T;
s.T_peak = max(T);
s.I_em = trapz(x, J * per);
s.V_h = I * trapz(x, rho_tungsten(T) / A_c);
s.P = I * s.V_h;
s.P_rad = trapz(x, per * k.SIGMA * emittance(T, emis) .* (T.^4 - k.T_WALL^4));
s.P_el = trapz(x, per * J .* (ag(2) + 2 * k.KB * T / k.E));
s.P_joint = s.P - s.P_rad - s.P_el;
end


% =========================================================================
% B. Collector of the cathode test rig
% =========================================================================
function out = collector(fil, rig, f, k)
% Coaxial diode with beta^2 = 1:  I = G V^1.5
G = 8 * pi * k.EPS0 / 9 * sqrt(2 * k.E / k.ME) * f.L_eff / rig.r_collector;
V_need = (fil.I_em / G)^(2 / 3);

fprintf('Emitter: %s, effective length %.3f m, collector radius %.1f mm\n', ...
    f.name, f.L_eff, rig.r_collector * 1e3);
fprintf('Perveance G              %10.4g A/V^1.5\n', G);
fprintf('Collector voltage for %.2f A  %6.0f V\n', fil.I_em, V_need);
check(V_need <= rig.V_max, sprintf('%.0f V needed, collector supply %.0f V', V_need, rig.V_max));
fprintf('Heater current for %.2f A     %6.2f A\n', fil.I_em, f.I_h);

n = numel(rig.heater_steps);
plateaus = zeros(n, 3);
fprintf('Heater A   peak T, K   emission (plateau), A   reached from, V\n');
for i = 1:n
    p = wire_profile(rig.heater_steps(i), f.ag, f.emittance, fil, k);
    plateaus(i, :) = [rig.heater_steps(i), p.T_peak, p.I_em];
    fprintf('  %.2f     %7.0f       %10.3f              %6.0f\n', ...
        rig.heater_steps(i), p.T_peak, p.I_em, (p.I_em / G)^(2 / 3));
end

out.G = G;
out.V_need = V_need;
out.plateaus = plateaus;
out.V_max = rig.V_max;
end


% =========================================================================
% C. Hollow cathode: argon design
% =========================================================================
function out = argon_design(hc, k)
I_d = hc.P_d / hc.V_d;
I_b_max = hc.mdot_anode * k.NA * k.E / k.M_AR;
I_b = hc.utilisation * I_b_max;
I_em = I_d;                                 % emission equals discharge current
I_design = hc.margin * I_em;
I_seed = hc.seed * I_em;

A = pi * hc.D_i * hc.L_i;
J = richardson(hc.T_op, k.LAB6(1), k.LAB6(2), k);
L_min = I_design / J / (pi * hc.D_i);
T_nom = emission_temperature(I_design / A, k.LAB6(1), k.LAB6(2), 1700, k);
T_dirty = emission_temperature(I_design / A, k.LAB6(1), k.LAB6(2) + hc.dphi_dirty, 1700, k);
T_seed = emission_temperature(I_seed / A, k.LAB6(1), k.LAB6(2), 1500, k);
T_seed_dirty = emission_temperature(I_seed / A, k.LAB6(1), k.LAB6(2) + hc.dphi_dirty, 1500, k);
I_dirty = richardson(hc.T_op, k.LAB6(1), k.LAB6(2) + hc.dphi_dirty, k) * A;

[~, dphi] = schottky_factor(T_seed, hc.V_k, hc.gap, k);
I_cl = child_langmuir(hc.V_k, hc.gap, A, k);

mdot = hc.flow_sccm * k.SCCM * k.M_AR;
P_cont = choked_pressure(mdot, hc.d_o, k.M_AR, k);
P_fm = free_molecular_pressure(mdot, hc.d_o, k.M_AR, hc.clausing, k);
Kn = k.KB * 1000 / (sqrt(2) * pi * (3.6e-10)^2 * P_cont) / hc.d_o;

% heater: tantalum wire wound on a BN sleeve
eps_ta = 0.1991 + 4.687e-5 * hc.T_op;       % Cezairliyan (1971)
P_rad = eps_ta * k.SIGMA * pi * hc.heater_OD * hc.heater_L * hc.T_op^4;
P_ss = 1.5 * P_rad;                         % 50 % added for conduction
P_heritage = 79 * (hc.T_op / 1773)^4;       % Kokal (2021), scaled by T^4
A_w = pi * hc.wire_d^2 / 4;
R_hot = 7.72e-7 * hc.wire_L / A_w;          % rho_Ta at 1950 K
R_cold = 1.4e-7 * hc.wire_L / A_w;
I_h = sqrt(hc.P_heater / R_hot);
V_h = sqrt(hc.P_heater * R_hot);
turns = hc.wire_L / (pi * (hc.heater_OD + hc.wire_d));

fprintf('Discharge current          %10.2f A\n', I_d);
fprintf('Beam current (max / %.0f %%)  %.3f / %.3f A\n', 100 * hc.utilisation, I_b_max, I_b);
fprintf('Design / seed current      %.2f / %.2f A\n', I_design, I_seed);
fprintf('J at %.0f K                %10.4g A/m2\n', hc.T_op, J);
fprintf('Minimum insert length      %10.2f mm  (%.0f mm chosen)\n', L_min * 1e3, hc.L_i * 1e3);
fprintf('T for design current       %.0f K clean, %.0f K contaminated\n', T_nom, T_dirty);
fprintf('T for seed current         %.0f K clean, %.0f K contaminated\n', T_seed, T_seed_dirty);
fprintf('Emission at %.0f K         %.2f A clean, %.2f A contaminated\n', hc.T_op, J * A, I_dirty);
fprintf('Schottky lowering at %.0f V %8.4f eV\n', hc.V_k, dphi);
fprintf('Child-Langmuir at %.0f V    %8.3f A\n', hc.V_k, I_cl);
fprintf('Cathode flow               %10.3e kg/s\n', mdot);
fprintf('Insert pressure            %.0f to %.0f Pa (%.1f to %.1f Torr), Kn = %.2f\n', ...
    P_cont, P_fm, P_cont / 133.322, P_fm / 133.322, Kn);
fprintf('Heater: radiation %.1f W, steady state %.1f W, heritage %.1f W\n', P_rad, P_ss, P_heritage);
fprintf('Chosen heater power        %10.0f W  (x%.2f analytical, x%.2f heritage)\n', ...
    hc.P_heater, hc.P_heater / P_ss, hc.P_heater / P_heritage);
fprintf('Supply with start-up rise  %10.0f W\n', hc.P_heater * 305 / 220);
fprintf('Heater R hot / cold        %.2f / %.3f ohm\n', R_hot, R_cold);
fprintf('Heater current / voltage   %.2f A / %.2f V, %.1f turns\n', I_h, V_h, turns);
check(L_min <= hc.L_i, sprintf('insert length %.1f mm, minimum %.1f mm', hc.L_i * 1e3, L_min * 1e3));
check(I_cl >= I_seed, sprintf('keeper can draw %.3f A, seed needs %.3f A', I_cl, I_seed));

out.I_d = I_d;
out.I_design = I_design;
out.L_min = L_min;
out.T_design = [T_nom, T_dirty];
out.P_insert = [P_cont, P_fm];
out.heater = [I_h, V_h, hc.P_heater];
end


% =========================================================================
% D. Validation against published cathodes (fixed cases)
% =========================================================================
function case_ozturk(k)
% Ozturk et al. (2013), Bogazici LaB6 cathode.
D_i = 2e-3; L_i = 10e-3; T = 1923; I_pub = 3.0;
A = pi * D_i * L_i;
I = richardson(T, k.LAB6(1), 2.67, k) * A;
phi_fit = k.KB * T / k.E * log(k.LAB6(1) * T^2 * A / I_pub);
L_min = I_pub / richardson(T, k.LAB6(1), 2.67, k) / (pi * D_i);
emis = 107 / (k.SIGMA * pi * 8e-3 * 15e-3 * 2024^4);
fprintf('\n--- Case P1: Ozturk 2013 ---\n');
fprintf('Emission at 1923 K         %10.2f A   (published 3 A)\n', I);
fprintf('phi that gives 3 A         %10.3f eV\n', phi_fit);
fprintf('Minimum insert length      %10.2f mm  (built 10 mm)\n', L_min * 1e3);
fprintf('Implied heater emissivity  %10.3f\n', emis);
end

function case_ahmed(k)
% Ahmed et al. (2024), Surrey BaO-W cathode.
D_i = 2e-3; L_i = 14e-3; d_o = 1e-3; T = 1373;
phi = 1.67 + 2.82e-4 * T;
J = k.BAO_W * T^2 * exp(-k.E * phi / (k.KB * T));
L_req = 2.5 / 5.5e4 / (pi * D_i);
P1 = choked_pressure(0.1e-6, d_o, k.M_XE, k);
P5 = choked_pressure(0.5e-6, d_o, k.M_XE, k);
I_seed = child_langmuir(250, 2e-3, pi * D_i * L_i, k);
fprintf('\n--- Case P2: Ahmed 2024 ---\n');
fprintf('J at 1373 K                %10.2f A/cm2  (published 5-6)\n', J / 1e4);
fprintf('Required insert length     %10.2f mm  (built 14 mm)\n', L_req * 1e3);
fprintf('Pressure at 0.1 mg/s       %10.1f Pa  (%+.1f %% vs 43 Pa)\n', P1, pct(P1, 43));
fprintf('Pressure at 0.5 mg/s       %10.1f Pa  (%+.1f %% vs 215 Pa)\n', P5, pct(P5, 215));
fprintf('Child-Langmuir at 250 V    %10.3f A\n', I_seed);
end

function case_montero(k)
% Montero Barriga et al. (2024), UC3M sub-ampere LaB6 cathode.
D_i = 1.3e-3; L_i = 10e-3; gap = 2.25e-3; T_ign = 1575; V_k = 300;
A = pi * D_i * L_i;
I_th = richardson(T_ign, k.LAB6(1), k.LAB6(2), k) * A;
I_seed = I_th * schottky_factor(T_ign, V_k, gap, k);
I_cl = child_langmuir(V_k, gap, A, k);
A_min = 0.1 * A / I_seed;
I_1773 = richardson(1773, k.LAB6(1), k.LAB6(2), k) * A;
rho = 4.8e-8 * (1 + 4.8297e-3 * 1585 + 1.663e-6 * 1585^2);
L_w = pi * (13.4e-3 + 0.5e-3) * 9;
R = rho * L_w / (pi * 0.25e-3^2);
I_h = sqrt(220 / R);
V_h = sqrt(220 * R);
fprintf('\n--- Case P3: Montero Barriga 2024 ---\n');
fprintf('Emission area              %10.2f mm2  (published 40.84)\n', A * 1e6);
fprintf('Seed current, 300 V        %10.4f A  (%+.1f %%)\n', I_seed, pct(I_seed, 0.1));
fprintf('Child-Langmuir, 300 V      %10.4f A  (%+.1f %%)\n', I_cl, pct(I_cl, 0.1));
fprintf('Minimum area for 0.1 A     %10.2f mm2\n', A_min * 1e6);
fprintf('Emission at 1773 K         %10.3f A  (rated 1 A)\n', I_1773);
fprintf('Heater R / I / V           %.3f ohm / %.2f A / %.2f V  (%+.1f %%, published 1.23 / 13.36 / 16.47)\n', ...
    R, I_h, V_h, pct(R, 1.23));
fprintf('Measured ignition (Case 3): heater 267-305 W against 220 W predicted, factor %.2f-%.2f\n', ...
    267 / 220, 305 / 220);
end


% =========================================================================
% Figures (serif font, thin black lines, no titles)
% =========================================================================
function style_axes(ax)
set(ax, 'FontName', 'Times New Roman', 'FontSize', 9, 'LineWidth', 0.8, ...
    'TickDir', 'in', 'Box', 'on', 'XColor', 'k', 'YColor', 'k');
end

function plot_collector(r, I_em)
V = linspace(0, r.V_max, 1201);
I_sc = r.G * V.^1.5;
fig = figure('Units', 'inches', 'Position', [1 1 4.8 3.4], 'Color', 'w', ...
    'PaperPositionMode', 'auto', 'Visible', 'off');
ax = axes('Parent', fig);
hold(ax, 'on');
h = plot(ax, V, I_sc, 'k-', 'LineWidth', 1.0);
names = {'Space-charge limit'};
styles = {'--', '-.', ':', '--', '-.'};
shades = {'k', 'k', 'k', [0.45 0.45 0.45], [0.45 0.45 0.45]};
for i = 1:size(r.plateaus, 1)
    j = mod(i - 1, numel(styles)) + 1;
    h(end + 1) = plot(ax, V, min(I_sc, r.plateaus(i, 3)), 'LineStyle', styles{j}, ...
        'Color', shades{j}, 'LineWidth', 1.0);
    names{end + 1} = sprintf('%.2f A heater (%.0f K)', r.plateaus(i, 1), r.plateaus(i, 2));
end
plot(ax, [0 r.V_max], [I_em I_em], 'Color', [0.6 0.6 0.6], 'LineWidth', 0.8);
xlim(ax, [0 r.V_max]);
ylim(ax, [0 1.25 * max(I_em, max(r.plateaus(:, 3)))]);
xlabel(ax, 'Collector voltage, V_c (V)');
ylabel(ax, 'Collector current, I_c (A)');
legend(ax, h, names, 'Location', 'northwest');
legend(ax, 'boxoff');
style_axes(ax);
print(fig, 'collector_iv.png', '-dpng', '-r300');
close(fig);
end

function plot_emission(fil, filaments, k)
fig = figure('Units', 'inches', 'Position', [1 1 4.8 3.4], 'Color', 'w', ...
    'PaperPositionMode', 'auto', 'Visible', 'off');
ax = axes('Parent', fig);
hold(ax, 'on');
styles = {'-', '--', '-.', ':'};
h = [];
names = {};
I_max = 0;
I_min = Inf;
for c = 1:numel(filaments)
    f = filaments{c};
    I_h = linspace(0.6 * f.I_h, 1.15 * f.margin_case.I_h, 30);
    I_e = zeros(size(I_h));
    for i = 1:numel(I_h)
        p = wire_profile(I_h(i), f.ag, f.emittance, fil, k);
        I_e(i) = p.I_em;
    end
    h(end + 1) = plot(ax, I_h, I_e, 'Color', 'k', ...
        'LineStyle', styles{mod(c - 1, 4) + 1}, 'LineWidth', 1.0);
    names{end + 1} = f.name;
    I_max = max(I_max, I_h(end));
    I_min = min(I_min, I_h(1));
end
set(ax, 'YScale', 'log');
plot(ax, [I_min I_max], [fil.I_em fil.I_em], 'Color', [0.6 0.6 0.6], 'LineWidth', 0.8);
xlim(ax, [I_min I_max]);
ylim(ax, [1e-3 10]);
xlabel(ax, 'Heater current, I_h (A)');
ylabel(ax, 'Emission current, I_{em} (A)');
legend(ax, h, names, 'Location', 'northwest');
legend(ax, 'boxoff');
style_axes(ax);
print(fig, 'emission_vs_heater.png', '-dpng', '-r300');
close(fig);
end
