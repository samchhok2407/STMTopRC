function T = run_additional_checks(outRoot)
%RUN_ADDITIONAL_CHECKS - Additional checks of the eleven verification cases.
%   T = run_additional_checks(outRoot) uses the eleven results that
%   run_all_verification(fullfile(outRoot,'verification')) has saved, solves
%   the additional cases (W1 with the default inactiveFactor, a filter-start
%   probe of W1, and three grid spacings), and writes tables, figures and notes under the absolute
%   directory outRoot. The shipped results/ folder is only read when outRoot
%   lies outside it, as in docs/reproducibility.md. T lists every
%   check; the function errors, after writing it, if a check fails.
%
%   Files written: Additional_checks_results.csv, archive_comparison.csv,
%   member_counts.csv, width_law_by_case.csv, inactive_force_diagnostics.csv,
%   restriction_checks.csv, W1_comparison/, irregular_spacing/, figures/.
% SPDX-License-Identifier: GPL-3.0-or-later
here = fileparts(mfilename('fullpath')); root = fileparts(here);
addpath(here,fullfile(root,'src'),fullfile(root,'tests'));
outRoot = char(outRoot);
assert(~isempty(regexp(outRoot,'^([A-Za-z]:[\\/]|[\\/])','once')), ...
       'run_additional_checks:relativePath','outRoot must be an absolute path.');
verDir = fullfile(outRoot,'verification');
figDir = fullfile(outRoot,'figures');
w1Dir  = fullfile(outRoot,'W1_comparison');
spDir  = fullfile(outRoot,'irregular_spacing');
for d = {figDir,w1Dir,spDir}, if ~exist(d{1},'dir'), mkdir(d{1}); end, end
vis = get(groot,'defaultFigureVisible'); set(groot,'defaultFigureVisible','off');
guard = onCleanup(@() set(groot,'defaultFigureVisible',vis));

rows = cell(0,6);   % Topic, Case, Check, Value, Limit, Status

names = {'Zhang2018_Fig7c','Zhang2018_Fig8c','Zhang2018_Fig8d', ...
         'Ex1_deepbeam_full_depth','Ex2_deepbeam_tie_23H','Ex3_deepbeam_tie_half_H', ...
         'Ex4_deepbeam_tie_0_90','Ex5_deepbeam_tie_0_45_90', ...
         'deepbeam_one_hole','rc_beam_four_holes','deepbeam_two_holes'};
n = numel(names); S = cell(n,1); S0 = cell(n,1);
for k=1:n
    S{k}  = Results.load(fullfile(verDir,names{k}));
    S0{k} = Results.load(fullfile(root,'results',names{k}));     % archived v1.0.0
end

%% ===== RERUN AGAINST THE ARCHIVED v1.0.0 RESULTS ========================
rel = @(a,b) abs(a-b)/max(abs(b),realmin);
A = table();
for k=1:n
    a = S{k}; b = S0{k};
    A = [A; table(names(k),b.J,a.J,rel(a.J,b.J),b.Z,a.Z,rel(a.Z,b.Z), ...
        max(abs(a.matVol-b.matVol)./max(b.matVol,realmin)), ...
        max(abs(a.X(:)-b.X(:)))/max(b.X(:)),max(abs(a.Fe-b.Fe))/max(abs(b.Fe)), ...
        b.resid,a.resid,a.stateInfo.relResidual,b.nIter,a.nIter,b.nActive,a.nActive, ...
        b.nMerged,a.nMerged,a.converged,a.equilOK,'VariableNames', ...
        {'Case','J_archived','J_rerun','J_relDiff','Z_archived','Z_rerun','Z_relDiff', ...
         'Volume_relDiff','Area_relDiff','Force_relDiff','Residual_archived', ...
         'Residual_rerun','NewtonResidual_rerun','Iter_archived','Iter_rerun', ...
         'Active_archived','Active_rerun','Displayed_archived','Displayed_rerun', ...
         'Converged','EquilOK'})]; %#ok<AGROW>
end
writetable(A,fullfile(outRoot,'archive_comparison.csv'));
add('Archive comparison','eleven cases','Largest relative J difference from v1.0.0',max(A.J_relDiff),'<= 1e-6',max(A.J_relDiff)<=1e-6);
add('Archive comparison','eight cases with Z','Largest relative Z difference from v1.0.0',max(A.Z_relDiff,[],'omitnan'),'<= 1e-6',max(A.Z_relDiff,[],'omitnan')<=1e-6);
add('Archive comparison','eleven cases','Largest relative volume difference from v1.0.0',max(A.Volume_relDiff),'<= 1e-6',max(A.Volume_relDiff)<=1e-6);
same = isequal(A{:,{'Iter_archived','Active_archived','Displayed_archived'}},A{:,{'Iter_rerun','Active_rerun','Displayed_rerun'}});
add('Archive comparison','eleven cases','Iteration, active and displayed counts equal v1.0.0',double(same),'= 1',same);
add('Archive comparison','eleven cases','Cases converged and in equilibrium',nnz(A.Converged & A.EquilOK),'= 11',all(A.Converged & A.EquilOK));

%% ===== TIE RESTRICTIONS =================================================
R = selftest_restrictions(S{6},S{7});
C = [];
for f = {'region','angle'}
    c = R.(f{1}).checks; lab = names{6+strcmp(f{1},'angle')};
    c = addvars(c,repmat({lab},height(c),1),'Before',1,'NewVariableNames','Case');
    C = [C; c]; %#ok<AGROW>
    for i=1:height(c), add('Tie restrictions',lab,c.Check{i},c.Value(i),c.Limit{i},c.Pass(i)); end
end
writetable(C,fullfile(outRoot,'restriction_checks.csv'));
info('Tie restrictions',names{6},'Nearest forbidden tie end above the band (in)',R.region.marginY);
info('Tie restrictions',names{7},'Nearest forbidden bar angle from 0/90 (deg)',R.angle.marginAngle);
info('Tie restrictions',names{6},'Active ties checked',R.region.nActiveTies);
info('Tie restrictions',names{7},'Active ties checked',R.angle.nActiveTies);

%% ===== W1, DEFAULT AGAINST CALIBRATED inactiveFactor ====================
%  The second run takes the EFFECTIVE inputs of the first, so the two cannot
%  differ in anything but inactiveFactor, the title and the save folder.
Wc = S{11};                                                % 1e-3, just rerun
q = Wc.parameters; q.inactiveFactor = 1e-6;
q.label = 'RC deep beam with two holes (W1), inactiveFactor = 1e-6';
q.resultDir = fullfile(w1Dir,'inactiveFactor_1e-6');
Wd = Engine(q); close(Wd.fig);
differing = {};
for f = fieldnames(q).'
    if ~isequaln(Wc.parameters.(f{1}),Wd.parameters.(f{1})), differing{end+1} = f{1}; end %#ok<AGROW>
end
ok = isequal(sort(differing),sort({'inactiveFactor','label','resultDir'})) && Wc.parameters.inactiveFactor==1e-3;
add('W1 inactiveFactor','W1','Inputs differing besides inactiveFactor, label, folder',numel(differing)-3,'= 0',ok);
add('W1 inactiveFactor','W1','Budgets and candidate bars identical',double(isequal(Wc.Vmax,Wd.Vmax) && isequal(Wc.BARS,Wd.BARS)),'= 1', ...
    isequal(Wc.Vmax,Wd.Vmax) && isequal(Wc.BARS,Wd.BARS));

% One width scale for both layouts: the largest displayed area of the two
Mc = Results.metrics(Wc); Md = Results.metrics(Wd);
amax = max([Mc.A; Md.A]);
Wc.plotMaxArea = amax; Wd.plotMaxArea = amax;
Wc.resultDir = ''; fc = Results.plot(Wc); Results.save(Wc,fc,fullfile(w1Dir,'inactiveFactor_1e-3')); close(fc);
fd = Results.plot(Wd); Results.save(Wd,fd,fullfile(w1Dir,'inactiveFactor_1e-6')); close(fd);
pairFigure({Wd,Wc},{'(a) inactiveFactor = 10^{-6} (default)','(b) inactiveFactor = 10^{-3} (calibrated)'}, ...
           fullfile(w1Dir,'W1_layout_comparison'));

W = table();
for c = {Wd,Wc}
    s = c{1};
    W = [W; table(s.parameters.inactiveFactor,s.J,s.Z,s.matVol(1),s.matVol(2),s.Vmax(1),s.Vmax(2), ...
        s.resid,s.converged,s.nIter,s.nIter>=s.Nfilter,s.nActive,s.nShown,s.nMerged,'VariableNames', ...
        {'inactiveFactor','J_kNmm','Z_over_PH','TieVolume_mm3','StrutVolume_mm3','TieBudget_mm3', ...
         'StrutBudget_mm3','Residual','Converged','Iterations','FilterReached','ActiveBars','ShownBars','DisplayedMembers'})]; %#ok<AGROW>
    runChecks('W1 inactiveFactor',sprintf('W1, inactiveFactor %.0e',s.parameters.inactiveFactor),s);
end
writetable(W,fullfile(w1Dir,'W1_summary.csv'));
info('W1 inactiveFactor','W1','J difference, (default - calibrated)/calibrated',(Wd.J-Wc.J)/Wc.J);

% Displayed members, matched by end coordinates and tie/strut kind
D = memberChanges(Wd,Md,Wc,Mc);
writetable(D,fullfile(w1Dir,'W1_member_changes.csv'));
disp(D);
for st = {'only in default','only in calibrated','in both'}
    info('W1 inactiveFactor','W1',['Displayed members ' st{1}],nnz(strcmp(D.Status,st{1})));
end

%  The default run stops before the discrete filter starts (Nfilter = 350); the
%  calibrated run does not. Starting the filter earlier in both shows whether
%  the layout follows inactiveFactor alone. This is not a ranking of layouts.
V = table();
for fac = [1e-6 1e-3]
    for start = [200 350]
        q = Wc.parameters; q.inactiveFactor = fac; q.Nfilter = start;
        q.doPlot = false; q.resultDir = '';
        [~,s] = evalc('Engine(q)');
        V = [V; table(fac,start,s.J,s.Z,s.nIter,s.converged,s.nActive,s.nMerged, ...
            max(abs(s.Fe-Wc.Fe))<0.01,max(abs(s.Fe-Wd.Fe))<0.01,'VariableNames', ...
            {'inactiveFactor','Nfilter','J_kNmm','Z_over_PH','Iterations','Converged','ActiveBars', ...
             'DisplayedMembers','SameForcesAsCalibrated','SameForcesAsDefault'})]; %#ok<AGROW>
    end
end
writetable(V,fullfile(w1Dir,'W1_filter_start_probe.csv')); disp(V);

%% ===== GRID SPACING =====================================================
G = run_irregular_spacing(spDir);
Q = table();
for k=1:numel(G)
    s = G{k}; if isgraphics(s.fig), close(s.fig); end
    xl = s.domain.xLines; yl = s.domain.yLines;
    [okBars,nDup] = barsValid(s);
    lab = s.label;
    add('Grid spacing',lab,'Invalid candidate bars (length, duplicate, through a node, outside)',nDup,'= 0',okBars);
    xy = [s.supports(:,1:2); s.loads(:,1:2)];
    move = max(sqrt(sum((s.NODE([s.suppNodes; s.loadNodes],:)-xy).^2,2)));
    add('Grid spacing',lab,'Largest support/load snapping distance (in)',move,'= 0',move==0);
    runChecks('Grid spacing',lab,s);
    Q = [Q; table({lab},numel(xl)-1,numel(yl)-1,min(diff(xl)),max(diff(xl)),min(diff(yl)),max(diff(yl)), ...
        size(s.NODE,1),s.nBars,s.Vmax(1),s.J,s.Z,s.nActive,s.nMerged,s.nIter,s.resid,s.converged, ...
        'VariableNames',{'Case','CellsX','CellsY','dxMin_in','dxMax_in','dyMin_in','dyMax_in','Nodes', ...
        'CandidateBars','BudgetPerMaterial_in3','J_kipin','Z_over_PH','ActiveBars','DisplayedMembers', ...
        'Iterations','Residual','Converged'})]; %#ok<AGROW>
end
writetable(Q,fullfile(spDir,'spacing_summary.csv')); disp(Q);
info('Grid spacing','square grid','J relative to archived Ex1 (same grid, symmetry averaging off here)',rel(G{1}.J,S0{4}.J));
ga = 0; for k=1:numel(G), ga = max([ga; Results.metrics(G{k}).A]); end
for k=1:numel(G), G{k}.plotMaxArea = ga; end
pairFigure(G,{'(a) Square grid','(b) Rectangular grid','(c) Nonuniform grid'},fullfile(spDir,'spacing_layout_comparison'));

%% ===== SOFTENED-BRANCH FORCES ===========================================
I = table();
list = {Wd,'W1, inactiveFactor 1e-06'; Wc,'W1, inactiveFactor 1e-03'};
for k=4:10, list(end+1,:) = {S{k},names{k}}; end %#ok<AGROW>   % 1e-6 in all of these
list(end+1,:) = {S{2},names{2}}; list(end+1,:) = {S{3},names{3}};
for k=1:size(list,1)
    s = list{k,1}; d = inactiveForceDiagnostics(s);
    fu = strtok(s.units,','); lu = strtrim(extractAfter(s.units,','));
    if ismember(fu,{'m','mm','in'}), [fu,lu] = deal(lu,fu); end
    I = [I; table(list(k,2),d.inactiveFactor,{fu},{lu},d.nSoftened,d.nSoftOnlyBars,d.nIneligible,d.nZeroArea,d.nHiddenBars, ...
        d.maxInactive,d.sumInactive,d.inactivePath,d.layerPath,d.inactiveFraction,d.netPath, ...
        d.maxNetForce,d.reconstructionError,'VariableNames',{'Case','inactiveFactor','ForceUnit','LengthUnit', ...
        'SoftenedLayers','BarsWithSoftenedLayerOnly','IneligiblePairs','ZeroAreaEligiblePairs','BarsHiddenInPlot', ...
        'MaxAbsInactiveForce','SumAbsInactiveForce','InactiveLoadPath','LayerwiseLoadPath', ...
        'InactiveFractionOfLayerwise','NetBarLoadPath','MaxAbsNetBarForce','ReconstructionError'})]; %#ok<AGROW>
    add('Softened-branch forces',list{k,2},'Layer forces reproduce S.Fe, relative to max |Fe|',d.reconstructionError,'<= 1e-9',d.reconstructionOK);
    if k<=2 || any(k==[5 6])       % the W1 pair and the region/angle cases
        info('Softened-branch forces',list{k,2},'Largest softened-layer force (force unit of the case)',d.maxInactive);
        info('Softened-branch forces',list{k,2},'Softened share of the layerwise load path',d.inactiveFraction);
    end
end
writetable(I,fullfile(outRoot,'inactive_force_diagnostics.csv')); disp(I);

%% ===== RESIDUALS AND MEMBER COUNTS ======================================
[r,k] = max(A.Residual_rerun);
add('Residuals',names{k},'Largest final residual of the eleven cases',r,'< 1e-8',r<1e-8);
gap = max(abs(A.Residual_rerun-A.NewtonResidual_rerun));
add('Residuals','eleven cases','Final residual minus last Newton residual',gap,'= 0 (same quantity)',gap==0);
N = table();
for k=1:n
    s = S{k}; m = Results.metrics(s); m0 = Results.metrics(s,0,true);
    X = s.X; if size(X,2)==1, X = [X.*(s.Fe>0), X.*(s.Fe<=0)]; end
    N = [N; table(names(k),s.nBars,s.nActive,nnz(X(:,1)),nnz(X(:,2)),nnz(all(X>0,2)),s.nShown,s.nMerged, ...
        nnz(m.mat==1),nnz(m.mat==2),m0.nMerged,'VariableNames',{'Case','CandidateBars','ActiveBars', ...
        'BarsWithTieArea','BarsWithStrutArea','BarsWithBoth','ShownBeforeMerging','DisplayedAfterMerging', ...
        'DisplayedTies','DisplayedStruts','MergedWithoutAreaThreshold'})]; %#ok<AGROW>
end
writetable(N,fullfile(outRoot,'member_counts.csv')); disp(N);
for k=1:3
    info('Member counts',names{k},'Active geometric bars',N.ActiveBars(k));
    info('Member counts',names{k},'Shown bars before merging',N.ShownBeforeMerging(k));
    info('Member counts',names{k},'Displayed members after merging',N.DisplayedAfterMerging(k));
end

%% ===== LAYOUTS WITH A WIDTH LEGEND ======================================
%  Every case keeps the scale of its verification figure: the five deep beams
%  share one, the others use their own largest area.
B = table();
for k=1:n
    s = S{k};
    fig = Results.plot(s); Results.widthLegend(fig,s);
    exportgraphics(fig,fullfile(figDir,[names{k} '_legend.png']),'Resolution',300); close(fig);
    m = Results.metrics(s); sig = abs(m.F)./m.A; fullA = s.plotMaxArea; if isempty(fullA), fullA = m.amax; end
    lim = @(t) [min(sig(m.mat==t)) max(sig(m.mat==t))];
    t1 = lim(1); t2 = lim(2);
    B = [B; table(names(k),{s.units},fullA,s.plotMaxWidth,s.plotWidthGamma,t1(1),t1(2),t2(1),t2(2), ...
        'VariableNames',{'Case','Units','AreaAtFullWidth','AddedWidth_pt','Exponent', ...
        'TieForcePerArea_min','TieForcePerArea_max','StrutForcePerArea_min','StrutForcePerArea_max'})]; %#ok<AGROW>
end
writetable(B,fullfile(outRoot,'width_law_by_case.csv')); disp(B);
sc = B.AreaAtFullWidth(4:8);
add('Width legend','five deep beams','Spread of the common area scale',max(sc)-min(sc),'= 0',all(sc==sc(1)));
add('Width legend','W1 pair','Spread of the common area scale',Wc.plotMaxArea-Wd.plotMaxArea,'= 0',Wc.plotMaxArea==Wd.plotMaxArea);

%% ===== RESULT TABLE =====================================================
T = cell2table(rows,'VariableNames',{'Topic','Case','Check','Value','Limit','Status'});
writetable(T,fullfile(outRoot,'Additional_checks_results.csv'));
disp(T);
bad = strcmp(T.Status,'FAILED');
if any(bad), error('run_additional_checks:failed','%d additional check(s) failed.',nnz(bad)); end
fprintf('ADDITIONAL CHECKS: %d passed, 0 failed, %d recorded values\n', ...
        nnz(strcmp(T.Status,'passed')),nnz(strcmp(T.Status,'recorded')));

    function add(topic,name,check,value,limit,pass)
        tag_ = {'FAILED','passed'}; rows(end+1,:) = {topic,name,check,double(value),limit,tag_{1+logical(pass)}};
    end
    function info(topic,name,check,value)
        rows(end+1,:) = {topic,name,check,double(value),'','recorded'};
    end
    function runChecks(topic,name,s)
        add(topic,name,'Converged',s.converged,'= 1',s.converged);
        add(topic,name,'Equilibrium residual',s.resid,'<= 1e-8',s.equilOK && s.resid<=1e-8);
        vol_ = accumarray(s.parameters.volGroups(:),(s.L.'*s.X).'); exc_ = max((vol_-s.Vmax)./s.Vmax);
        add(topic,name,'Largest relative volume-budget excess',exc_,'<= 1e-8',exc_<=1e-8);
        off_ = s.nDangle+s.nIsolated+s.nLoadIsolated;
        add(topic,name,'Disconnected nodes in the drawn layout',off_,'= 0',off_==0);
    end
end

function D = memberChanges(Sa,Ma,Sb,Mb)
% Displayed members of designs a (default) and b (calibrated), matched by end
% coordinates and kind. Merged members are compared as they are drawn
[ka,ta] = keys(Sa,Ma); [kb,tb] = keys(Sb,Mb);
all = unique([ka; kb]); D = table();
kind = {'tie','strut'};
for i=1:numel(all)
    a = find(strcmp(ka,all{i}),1); b = find(strcmp(kb,all{i}),1);
    Fa = NaN; Fb = NaN; Aa = NaN; Ab = NaN;
    if ~isempty(a), t = ta(a,:); Fa = Ma.F(a); Aa = Ma.A(a); end
    if ~isempty(b), t = tb(b,:); Fb = Mb.F(b); Ab = Mb.A(b); end
    if isempty(b), st = 'only in default'; elseif isempty(a), st = 'only in calibrated'; else, st = 'in both'; end
    D = [D; table({st},kind(t(5)),t(1),t(2),t(3),t(4),Fa,Fb,Fb-Fa,Aa,Ab,'VariableNames', ...
        {'Status','Kind','x1_mm','y1_mm','x2_mm','y2_mm','Force_default_kN','Force_calibrated_kN', ...
         'ForceChange_kN','Area_default_mm2','Area_calibrated_mm2'})]; %#ok<AGROW>
end
D = sortrows(D,{'Status','Kind','y1_mm','x1_mm'});
end

function [k,t] = keys(S,M)
P = round([S.NODE(M.E(:,1),:), S.NODE(M.E(:,2),:)],6);
flip = P(:,1)>P(:,3) | (P(:,1)==P(:,3) & P(:,2)>P(:,4));   % left/lower end first
P(flip,:) = P(flip,[3 4 1 2]);
t = [P, M.mat(:)]; k = cellstr(num2str(t,'%.6f '));
end

function [ok,nBad] = barsValid(S)
% Candidate bars rebuilt from the node coordinates alone
a = S.NODE(S.BARS(:,1),:); d = S.NODE(S.BARS(:,2),:)-a; L = hypot(d(:,1),d(:,2));
bad = L<=0 | abs(L-S.L)>1e-12*S.width;
bad = bad | any(S.NODE(S.BARS(:,1),:)<0 | S.NODE(S.BARS(:,1),:)>[S.width S.height],2);
[~,first] = unique(sort(S.BARS,2),'rows'); dup = true(size(L)); dup(first) = false;
bad = bad | dup;
for n=1:size(S.NODE,1)
    v = S.NODE(n,:)-a; t = sum(v.*d,2)./L.^2;
    off = abs(d(:,1).*v(:,2)-d(:,2).*v(:,1))./L;
    bad = bad | (off<1e-9*S.width & t>1e-9 & t<1-1e-9);
end
nLines = numel(S.domain.xLines)*numel(S.domain.yLines);
nBad = nnz(bad); ok = nBad==0 && size(S.NODE,1)==nLines;
end

function pairFigure(cases,titles,file)
% Layouts stacked with equal axes size and limits, and ONE width legend.
% All cases must carry the same plotMaxArea, plotMaxWidth and plotWidthGamma
n = numel(cases); s = cases{1};
wide = s.width/s.height>2;                    % slender beams stack in one column
if wide, nc = 1; w = 620; h = 205; else, nc = n; w = 470; h = 370; end
nr = ceil(n/nc);
fig = figure('Color','w','Units','points','Position',[20 20 nc*w nr*h]);
lims = zeros(n,4); ax = gobjects(n,1);
for k=1:n
    r = ceil(k/nc); c = k-(r-1)*nc;
    ax(k) = axes(fig,'Units','points','Position',[(c-1)*w+12 (nr-r)*h+8 w-24 h-30]);
    c = cases{k}; c.plotFontSize = 11;
    Results.plot(c,ax(k));
    lims(k,:) = [xlim(ax(k)) ylim(ax(k))];
    title(ax(k),titles{k},'FontName','Times New Roman','FontSize',12,'FontWeight','normal','Color','k','Visible','on');
end
for k=1:n
    xlim(ax(k),[min(lims(:,1)) max(lims(:,2))]); ylim(ax(k),[min(lims(:,3)) max(lims(:,4))]);
end
Results.widthLegend(fig,s);
exportgraphics(fig,[file '.png'],'Resolution',600);
savefig(fig,[file '.fig']); close(fig);
end
