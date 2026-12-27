%EXAMPLE_TIE_RESTRICTION - Set a tie restriction, read the result, draw it.
%   Runs in a few seconds and saves nothing. Run it from any folder.
% SPDX-License-Identifier: GPL-3.0-or-later
addpath(fullfile(fileparts(mfilename('fullpath')),'..','src'));

% 1. A deep beam; the units are kip and in
p = struct('width',60,'height',15,'nx',16,'ny',4,'P',1, ...
           'Emod',[29007.5 0; 0 4351.1],'x0',[0.01 0.01], ...
           'units','kip, in','tolRel',1e-6,'doPlot',false);

% 2. The restriction: ties only at or below H/2, horizontal, vertical or 45 deg
p.tieFrac   = 0.5;            % both ends of a tie at y <= tieFrac*height
p.tieAngles = [0 45 90];      % degrees; 45 also permits 135. [] = any angle
S = Engine(p);

% 3. The load path and the layout data
fprintf('Z/(PH) = %.4f\n',S.Z);
ties = find(S.X(:,1)>0);                    % S.X: bars x [tie area, strut area]
from = S.NODE(S.BARS(ties,1),:);            % S.BARS: the two node numbers of a bar
to   = S.NODE(S.BARS(ties,2),:);            % S.NODE: node coordinates [x y]
disp(table(from,to,S.X(ties,1),S.Fe(ties), ...
     'VariableNames',{'From','To','TieArea','Force'}));   % + tension

% 4. Draw the layout, with a legend for the line widths
fig = Results.plot(S);
Results.widthLegend(fig,S);
