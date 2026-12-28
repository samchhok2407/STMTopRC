function R = checkTieRestriction(S,spec)
%CHECKTIERESTRICTION - Check a solved two-material design against a prescribed
%tie restriction, without relying on the solver's own eligibility mask.
%   R = checkTieRestriction(S,spec) returns R.passed, R.checks (table of
%   check, value, limit, pass) and the reconstructed eligibility R.eligible.
%
%   spec.yMax       highest permitted tie end [length]; Inf = no region limit
%   spec.angles     permitted tie angles in degrees; [] = any. An angle a also
%                   permits 180-a, and angles are taken modulo 180
%   spec.Zbaseline  full-precision release value of Z/(P*H)
%
%   Tolerances (also documented in docs/reproducibility.md)
%     tie region     1e-9 length units on y, the solver's own tolerance
%     tie angle      1e-6 degrees, the solver's own tolerance
%     forbidden area exactly zero, no tolerance
%     Z/(P*H)        1e-6 relative to the baseline
%     equilibrium    1e-8 relative residual (tolNR), forces assembled here
%     volume budget  1e-8 relative
%   Active ties are ALL bars with nonzero tie area; plotShowFrac is not used.
% SPDX-License-Identifier: GPL-3.0-or-later
tolY = 1e-9; tolAngle = 1e-6; tolZ = 1e-6; tolEq = 1e-8; tolV = 1e-8;
assert(size(S.X,2)==2,'checkTieRestriction:oneMaterial', ...
       'Tie restrictions exist only in the two-material formulation.');

% --- Eligibility from the endpoint coordinates only ----------------------
a = S.NODE(S.BARS(:,1),:); b = S.NODE(S.BARS(:,2),:);
d = b-a; L = hypot(d(:,1),d(:,2)); nb = size(d,1);
over = max(a(:,2),b(:,2))-spec.yMax;            % > 0: an end above the band
inBand = a(:,2)<=spec.yMax+tolY & b(:,2)<=spec.yMax+tolY;
dev = zeros(nb,1);                               % deviation from nearest angle
if ~isempty(spec.angles)
    dev(:) = Inf;
    for t = [spec.angles(:).', 180-spec.angles(:).']
        % angle between undirected lines, from cross and dot products
        c = abs(d(:,1)*sind(t)-d(:,2)*cosd(t)); s = abs(d(:,1)*cosd(t)+d(:,2)*sind(t));
        dev = min(dev,atan2d(c,s));
    end
end
eligible = inBand & dev<=tolAngle;

tie = S.X(:,1); active = tie>0;
R = struct('eligible',eligible,'nCandidates',nb,'nForbidden',nnz(~eligible), ...
           'nActiveTies',nnz(active),'nEligibleTies',nnz(active & eligible));
% Distance of the nearest forbidden bar from its limit: far above the
% tolerance means the classification does not depend on the tolerance chosen
R.marginY = min([over(~inBand); Inf]);
R.marginAngle = min([dev(dev>tolAngle); Inf]);

% --- Equilibrium and budgets, recomputed from the saved result -----------
f = S.Fe(:).*d./L; nN = size(S.NODE,1);          % pull of each bar on node a
bal = zeros(nN,2);
for k=1:2
    bal(:,k) = accumarray(S.BARS(:,1),f(:,k),[nN 1])-accumarray(S.BARS(:,2),f(:,k),[nN 1]);
end
bal = reshape(bal.',[],1)+S.Fext; free = setdiff(1:2*nN,S.fixedDof);
R.residual = norm(bal(free))/max(norm(S.Fext(free)),S.P);
vol = accumarray(S.parameters.volGroups(:),(L.'*S.X).');
R.volumeExcess = max((vol-S.Vmax)./S.Vmax);
R.stopRatio = S.hist.dX(end)/max(S.parameters.tolOpt,S.parameters.tolRel*max(S.X(:)));
R.Z = Results.loadPath(S.Fe,L)/(S.P*S.height);
R.Zbaseline = spec.Zbaseline;
R.relDiffZ = abs(S.Z-spec.Zbaseline)/abs(spec.Zbaseline);

checks = {
 'Restriction excludes some candidate bars',  R.nForbidden,                  '> 0',   R.nForbidden>0
 'Design has active ties',                    R.nActiveTies,                 '> 0',   R.nActiveTies>0
 'Active ties violating the restriction',     nnz(active & ~eligible),       '= 0',   ~any(active & ~eligible)
 'Largest forbidden tie-area entry',          max([abs(tie(~eligible));0]),  '= 0',   all(tie(~eligible)==0)
 'Solver mask differs from reconstruction',   nnz(S.elig(:,1)~=eligible),    '= 0',   isequal(S.elig(:,1),eligible)
 'Strut material restricted on some bar',     nnz(~S.elig(:,2)),             '= 0',   all(S.elig(:,2))
 'Z/(PH) relative to release baseline',       R.relDiffZ,                    '<= 1e-6', R.relDiffZ<=tolZ
 'Z/(PH) recomputed from forces, abs. diff.', abs(R.Z-S.Z),                  '<= 1e-10', abs(R.Z-S.Z)<=1e-10
 'Final area change / stopping tolerance',    R.stopRatio,                   '< 1, converged', S.converged && R.stopRatio<1
 'Equilibrium residual, forces reassembled',  R.residual,                    '<= 1e-8', S.equilOK && R.residual<=tolEq
 'Largest relative volume-budget excess',     R.volumeExcess,                '<= 1e-8', R.volumeExcess<=tolV};
R.checks = cell2table(checks,'VariableNames',{'Check','Value','Limit','Pass'});
R.passed = all(R.checks.Pass);
end
