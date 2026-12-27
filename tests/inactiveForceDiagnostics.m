function D = inactiveForceDiagnostics(S)
%INACTIVEFORCEDIAGNOSTICS - Forces carried by the softened (inactive) branches.
%   D = inactiveForceDiagnostics(S) post-processes a solved two-material
%   design; nothing is re-optimized and the solver is not called.
%
%   Each candidate bar has a tie layer (material 1) and a strut layer
%   (material 2) with one common axial strain, eps = (elongation)/L. A layer is
%   on its SOFTENED branch when it has area and its strain has the opposite
%   sign: a tie layer in compression or a strut layer in tension. It then
%   keeps the modulus inactiveFactor*Emax instead of zero.
%   These are different things and are counted separately:
%     softened     area > 0, strain of the opposite sign (carries force)
%     ineligible   bar-material pair excluded by tieFrac/tieAngles (area 0)
%     zero area    eligible pair with zero area, e.g. filtered (force 0)
%     hidden       bar with area, not drawn because of plotShowFrac (analysed)
%
%   Layerwise and net-bar measures are different sums. The layerwise sum
%   adds |force| of both layers of a bar; Results.loadPath uses the net bar
%   force. Neither, divided by P, is a percentage of the applied load.
% SPDX-License-Identifier: GPL-3.0-or-later
E = S.Emod; X = S.X; L = S.L(:);
assert(size(E,1)==2 && E(1,2)==0 && E(2,1)==0,'inactiveForceDiagnostics:model', ...
       'Softened branches are defined for Emod = [Et 0; 0 Ec] only.');
floorE = S.parameters.inactiveFactor*max(E,[],2);
Et = max(E(:,1),floorE).'; Ec = max(E(:,2),floorE).';      % as in Engine/materials

% Small-displacement strain, from the original geometry and S.u
d = S.NODE(S.BARS(:,2),:)-S.NODE(S.BARS(:,1),:); n = d./L;
ux = S.u(1:2:end); uy = S.u(2:2:end);
i = S.BARS(:,1); j = S.BARS(:,2);
strain = (n(:,1).*(ux(j)-ux(i))+n(:,2).*(uy(j)-uy(i)))./L;
tens = strain>=0;                                          % lambda >= 1

F = X.*(tens.*Et+~tens.*Ec).*strain;                       % layer forces
soft = X>0 & [~tens, tens & strain>0];

D.label = S.label; D.inactiveFactor = S.parameters.inactiveFactor;
D.layerForce = F; D.softened = soft; D.strain = strain;
D.nSoftened   = nnz(soft);
D.nIneligible = nnz(~S.elig);
D.nZeroArea   = nnz(S.elig & X==0);
area = max(X,[],2);
D.nHiddenBars = nnz(area>0 & area<S.plotShowFrac*max(area));
D.nSoftOnlyBars = nnz(any(soft,2) & ~any(X>0 & ~soft,2));  % softened layer alone

Fs = abs(F(soft)); LL = repmat(L,1,2);
D.maxInactive = max([Fs;0]);
D.sumInactive = sum(Fs);
D.inactivePath = sum(Fs.*LL(soft));                        % sum |F_layer| L_e
D.layerPath    = sum(sum(abs(F).*LL));                     % both layers, all bars
D.inactiveFraction = D.inactivePath/D.layerPath;
D.netPath = Results.loadPath(S.Fe,L);                      % net bar forces
D.maxNetForce = max(abs(S.Fe));

% The layer forces must add up to the solver's bar forces
D.tolReconstruction = 1e-9;                                % relative to max |Fe|
D.reconstructionError = max(abs(sum(F,2)-S.Fe(:)))/D.maxNetForce;
D.reconstructionOK = D.reconstructionError<=D.tolReconstruction;
end
