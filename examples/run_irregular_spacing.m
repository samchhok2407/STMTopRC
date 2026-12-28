function cases = run_irregular_spacing(outRoot)
%RUN_IRREGULAR_SPACING - One deep beam on square, rectangular and nonuniform grids.
%   cases = run_irregular_spacing(outRoot) solves the beam of
%   run_deepbeam_tie_full_depth on three grids and saves each result under the
%   absolute directory outRoot. Only the grid lines differ:
%     square       3.75 x 3.75 in cells
%     rectangular  3.75 x 5 in cells
%     nonuniform   x spacing 3 to 5 in, y spacing 3 to 4.5 in
%   The volume budgets are prescribed, because the automatic budget would
%   change with the grid. All node pairs are connected (gsLevel = Inf), so the
%   index-based connectivity level plays no part, and minLenCells = 0. The
%   supports and the load are nodes of every grid.
%   This is a demonstration, not a mesh-convergence study.
% SPDX-License-Identifier: GPL-3.0-or-later
addpath(fullfile(fileparts(mfilename('fullpath')),'..','src'));
p = struct('width',60,'height',15,'P',1,'Emod',[29007.5 0; 0 4351.1], ...
           'x0',[0.01 0.01],'units','kip, in','tolRel',1e-6);
p.supports = [0 0 1 1; 60 0 0 1];
p.loads    = [30 15 0 -1];
p.Vmax     = [493.338086556 493.338086556];    % in^3; budget of the 16 x 4 release case
p.gsLevel  = Inf; p.minLenCells = 0;
p.maxIter  = 20000;     % safeguard only: the nonuniform grid needs more than the
                        % default 10000 iterations to reach the same tolRel
p.plotGround = true; p.plotMaxWidth = 8; p.plotWidthGamma = 0.5;

half = [0 4 7 12 15 19 24 27 30];              % left half, mirrored about x = 30
grids = {'square',      0:3.75:60,               0:3.75:15
         'rectangular', 0:3.75:60,               0:5:15
         'nonuniform',  [half, 60-half(end-1:-1:1)], [0 3 7.5 11 15]};
cases = cell(size(grids,1),1);
for k=1:size(grids,1)
    q = p;
    q.domain = struct('outer',[0 0; 60 0; 60 15; 0 15], ...
                      'xLines',grids{k,2},'yLines',grids{k,3});
    q.nx = numel(grids{k,2})-1; q.ny = numel(grids{k,3})-1;
    q.label = ['Deep beam, ' grids{k,1} ' grid'];
    q.resultDir = fullfile(outRoot,['spacing_' grids{k,1}]);
    cases{k} = Engine(q);
end
end
