function R = selftest_restrictions(Sregion,Sangle)
%SELFTEST_RESTRICTIONS - Regression of one tie-region and one tie-angle case.
%   selftest_restrictions runs run_deepbeam_tie_half_H and
%   run_deepbeam_tie_0_90 in a temporary folder and checks both.
%   selftest_restrictions(Sregion,Sangle) checks results already computed;
%   run_all_verification uses this form, so no case is solved twice.
%   Errors if a check fails. R.region and R.angle hold the reports of
%   checkTieRestriction, which also states the tolerances.
% SPDX-License-Identifier: GPL-3.0-or-later
here = fileparts(mfilename('fullpath'));
addpath(here,fullfile(here,'..','src'),fullfile(here,'..','examples'));
if nargin<2
    folder = tempname; mkdir(folder);
    guard = onCleanup(@() rmdir(folder,'s'));   % the folder created just above
    vis = get(groot,'defaultFigureVisible'); set(groot,'defaultFigureVisible','off');
    visGuard = onCleanup(@() set(groot,'defaultFigureVisible',vis));
    Sregion = run_deepbeam_tie_half_H(folder); close(Sregion.fig);
    Sangle  = run_deepbeam_tie_0_90(folder);   close(Sangle.fig);
end

% The prescribed limits are written out here, not read from the result.
% Baselines: Z/(PH) of release v1.0.0, results/verification.csv. A mismatch
% must be explained; do not replace the value to make the test pass.
region = struct('yMax',7.5,'angles',[],'Zbaseline',7.85119047621204);      % H/2, H = 15
angle  = struct('yMax',Inf,'angles',[0 90],'Zbaseline',8.59999999997644);

checkerControls(Sregion,region,Sangle,angle);
R.region = report(Sregion,region);
R.angle  = report(Sangle,angle);
assert(R.region.passed && R.angle.passed,'selftest:tieRestriction', ...
       'A tie-restriction check failed; see the tables above.');
fprintf('Tie-restriction regression PASSED: one region case and one angle case.\n');
end

function R = report(S,spec)
R = checkTieRestriction(S,spec);
fprintf('  %s: %d of %d candidate bars forbidden to ties, %d active ties\n', ...
        S.label,R.nForbidden,R.nCandidates,R.nActiveTies);
disp(R.checks);
end

function checkerControls(Sr,r,Sa,a)
% The checker itself must detect violations, including ones too small to draw
q = checkTieRestriction(Sr,r);
bad = Sr; bad.X(find(~q.eligible,1),1) = 1e-12;          % far below plotShowFrac
mustFail(bad,r,'Largest forbidden tie-area entry');
mustFail(bad,r,'Active ties violating the restriction');
q = checkTieRestriction(Sa,a);
bad = Sa; bad.X(find(~q.eligible,1),1) = 1e-12;
mustFail(bad,a,'Active ties violating the restriction');
bad = Sa; bad.Z = Sa.Z*(1+1e-5);
mustFail(bad,a,'Z/(PH) relative to release baseline');
% Supplementary orientations: 45 deg must also permit 135 deg, and only those
s = Sa; g = a; g.angles = 45;
q = checkTieRestriction(s,g);
d = s.NODE(s.BARS(:,2),:)-s.NODE(s.BARS(:,1),:);
assert(isequal(q.eligible,abs(abs(d(:,1))-abs(d(:,2)))<1e-9) ...
       && any(q.eligible & d(:,1).*d(:,2)<0) && any(q.eligible & d(:,1).*d(:,2)>0), ...
       'Supplementary tie angles are not classified as documented.');
end

function mustFail(S,spec,name)
T = checkTieRestriction(S,spec).checks;
assert(~T.Pass(strcmp(T.Check,name)),'The checker missed a violation: %s.',name);
end
