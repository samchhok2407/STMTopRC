classdef Results
%RESULTS - Everything that happens to a design after Engine has solved it.
%
%   M   = Results.metrics(S)            which members get DRAWN, and the counts
%   fig = Results.plot(S)               draw the layout
%         Results.save(S,fig,outDir)    PNG + FIG + MAT + summary.txt
%   S   = Results.load(name)            read one saved run back
%         Results.rescale(cases,...)    redraw a study on ONE line-width scale
%         Results.widthLegend(fig,S)    add an area legend for the line widths
%
% Nothing here changes a design.
% SPDX-License-Identifier: GPL-3.0-or-later

methods(Static)

function Z=loadPath(Fe,L)
% Physical load path sum_e |F_e| L_e; positive forces denote tension.
% No display threshold or collinear merging enters this evaluation.
if ~isvector(Fe) || ~isvector(L) || numel(Fe)~=numel(L) ...
        || any(~isfinite(Fe(:))) || any(~isfinite(L(:))) || any(L(:)<=0)
    error('Results:invalidLoadPath','Forces and positive lengths must be finite vectors of equal size.');
end
Z = sum(abs(Fe(:)).*L(:));
end

%% ========================================================================
function M=metrics(S,showFrac,doMerge)
% Select the members that get DRAWN and measure their load-path connectivity.
% Returns the member list E, their areas A, kinds mat and forces F, plus the counts
if nargin<2 || isempty(showFrac), showFrac = S.plotShowFrac; end
if nargin<3 || isempty(doMerge),  doMerge  = S.plotMergeCollinear; end
if isempty(showFrac), showFrac = 0.02; end

area = max(S.X,[],2); amax = max(area);
if amax<=0, amax = 1; end

% showFrac == 0 means 'draw everything that exists', not 'draw zero-area bars'
if showFrac==0, vis = area>0; else, vis = area>=showFrac*amax; end

E = S.BARS(vis,:); nN = size(S.NODE,1);

% Merging must spare supports AND loaded nodes: a line landing on a loaded
% node is a real joint, not a pass-through
protectedNode = false(nN,1);
protectedNode(S.suppNodes) = true;
protectedNode(S.loadNodes) = true;
isSupport = false(nN,1); isSupport(S.suppNodes) = true;

[~,matOf] = max(S.X,[],2);
% With ONE material column every bar is 'material 1', so color by force sign
if size(S.X,2)==1
    matOf = 1 + (S.Fe(:)<0);        % 1 = tie (tension), 2 = strut
end
A = area(vis); mat = matOf(vis); F = S.Fe(:); F = F(vis);

deg = accumarray([E(:,1); E(:,2)],1,[nN 1]);   % degrees BEFORE merging
if doMerge, [E,A,mat,F] = Results.mergeCollinear(S.NODE,E,A,mat,protectedNode,F); end

M.E = E;  M.A = A;  M.mat = mat;  M.F = F;   % F: member force, + tension
M.amax = amax;
M.nShown  = nnz(vis);
M.nMerged = size(E,1);

% --- degree-one nodes in the DRAWING -------------------------------------
isLoad = false(nN,1); isLoad(S.loadNodes) = true;
d1  = find(deg==1 & ~isSupport);
bad = false(numel(d1),1);
for j=1:numel(d1)
    n = d1(j);
    if ~isLoad(n), bad(j) = true; continue, end   % nothing external holds it
    e = find(E(:,1)==n | E(:,2)==n,1);
    if isempty(e), continue, end                  % no drawn member: cannot judge
    o = E(e,1); if o==n, o = E(e,2); end
    dv = S.NODE(o,:) - S.NODE(n,:);
    f  = [S.Fext(2*n-1), S.Fext(2*n)];
    if norm(f)<=0, bad(j) = true; continue, end   % listed as loaded, carries none
    % Parallel means zero cross product: the load acts along the member
    bad(j) = abs(dv(1)*f(2)-dv(2)*f(1)) > 1e-9*norm(dv)*norm(f);
end
M.nDangle = nnz(bad);

% Reachability is asked of the MERGED list, because that is the drawing
[M.nIsolated,M.nLoadIsolated] = Results.supportReach(E,nN,S.suppNodes,S.loadNodes);
end

%% ========================================================================
function fig=plot(S,ax)
% Draw the optimized STM from the member list of Results.metrics.
% Results.plot(S,ax) draws into an existing axes
if nargin>=2 && ~isempty(ax) && isgraphics(ax)
    fig = ancestor(ax,'figure');
    set(fig,'Name',['STM -- ' S.label]);
    cla(ax,'reset'); set(ax,'Color','none','XColor','none','YColor','none');
else
    % Slender members get a wider window, so 11 pt labels still have room
    wFig = min(1400, max(640, round(300*S.width/S.height)));
    fig = figure('Color','w','Name',['STM -- ' S.label],'Position',[60 90 wFig 480]);
    ax  = axes(fig);
end
hold(ax,'on'); axis(ax,'equal'); axis(ax,'off');
fnt = {'FontName','Times New Roman','FontSize',S.plotFontSize,'Color','k'};   % all figure text
pad = max(S.width,S.height);    % framing scales with the model

% Backdrop: optional ground structure (one NaN-separated line), domain
% boundary and tie band
thin = 0.3; dark = [0.35 0.35 0.35];
if S.plotGround
    nb = size(S.BARS,1);
    gx = [S.NODE(S.BARS(:,1),1), S.NODE(S.BARS(:,2),1), nan(nb,1)].';
    gy = [S.NODE(S.BARS(:,1),2), S.NODE(S.BARS(:,2),2), nan(nb,1)].';
    plot(ax,gx(:),gy(:),'-','Color',[0.90 0.90 0.90],'LineWidth',thin);
end
if S.plotBoundary
    loops = {[0 0; S.width 0; S.width S.height; 0 S.height]};
    if ~isempty(S.domain), loops = [{S.domain.outer}, S.domain.holes(:).']; end
    for c = loops
        xy = c{1}([1:end 1],:);
        plot(ax,xy(:,1),xy(:,2),'-','Color',dark,'LineWidth',thin);
    end
end
if S.tieFrac<1-1e-9              % upper limit of the tie region
    plot(ax,[0 S.width],S.tieFrac*S.height*[1 1],':','Color',dark,'LineWidth',thin);
end

% Members: blue tie / red strut by default, width carries area
M = Results.metrics(S);
[gmax,wMax,gam] = Results.plotScale(S,M.amax);
col = [0 0 1; 0.85 0 0];
if ~isempty(S.barColor), col = repmat(S.barColor(:).',2,1); end
for e=1:size(M.E,1)
    plot(ax,S.NODE(M.E(e,:),1),S.NODE(M.E(e,:),2),'-','Color',col(M.mat(e),:), ...
         'LineWidth',Results.barWidth(M.A(e),gmax,wMax,gam));
end
% Every node, the same way in every case: an unfilled dark-gray circle
plot(ax,S.NODE(:,1),S.NODE(:,2),'o','MarkerEdgeColor',dark, ...
     'MarkerFaceColor','none','MarkerSize',4,'LineWidth',thin);

% Optional member labels at the center of each member: force (+ tension) or
% area. On a horizontal member the text sits just above the line instead
if ~strcmp(S.plotLabel,'none')
    if strcmp(S.plotLabel,'force'), val = M.F; else, val = M.A; end
    for e=1:size(M.E,1)
        xy = mean(S.NODE(M.E(e,:),:),1); vA = 'middle';
        if abs(diff(S.NODE(M.E(e,:),2))) < 1e-9*pad
            xy(2) = xy(2) + 0.003*pad; vA = 'bottom';
        end
        text(ax,xy(1),xy(2),strrep(sprintf('%.4g',val(e)),'-',char(8722)),fnt{:}, ...
             'HorizontalAlignment','center','VerticalAlignment',vA);
    end
end

% Optional external forces: applied loads and support reactions, each a thin
% arrow pointing at its node and labeled with its magnitude
lim = [-0.05*pad, S.width+0.05*pad, -0.05*pad, S.height+0.05*pad];
if S.plotLoads
    len = max(0.035*pad, 0.1*min(S.width,S.height));    % one length for all arrows
    R = Results.reactions(S);
    Fmax = max(abs(S.Fext)); if Fmax<=0, Fmax = 1; end
    Rmax = max(abs(R));      if Rmax<=0, Rmax = 1; end
    for k=find(abs(S.Fext) > 1e-3*Fmax).'          % applied loads: label beside the tail
        xy = Results.forceArrow(ax,S,k,S.Fext(k),len,false,fnt);
        lim = [min(lim(1),xy(1)-0.06*pad), max(lim(2),xy(1)+0.06*pad), ...
               min(lim(3),xy(2)-0.04*pad), max(lim(4),xy(2)+0.04*pad)];
    end
    for k=find(abs(R) > 1e-3*Rmax).'               % reactions: label beyond the tail
        xy = Results.forceArrow(ax,S,k,R(k),len,true,fnt);
        lim = [min(lim(1),xy(1)-0.04*pad), max(lim(2),xy(1)+0.04*pad), ...
               min(lim(3),xy(2)-0.06*pad), max(lim(4),xy(2)+0.06*pad)];
    end
end
xlim(ax,lim(1:2)); ylim(ax,lim(3:4));
end

%% ========================================================================
function ax=widthLegend(fig,S)
% Add a strip below the layout(s) drawn by Results.plot(S) that relates line
% width to cross-sectional AREA, with the mapping Results.plot uses. Opt-in:
% Results.plot never calls it. The width is not a force and not a physical
% concrete strut width. A figure holding several layouts needs one legend only
% if they share plotMaxArea, plotMaxWidth and plotWidthGamma.
area = max(S.X,[],2);
[gmax,wMax,gam] = Results.plotScale(S,max(area));
unit = 'length^2';                       % areas are in squared length units
parts = strtrim(strsplit(S.units,','));
if numel(parts)>=2 && ~isempty(parts{2})
    lenUnit = parts(~ismember(parts,{'N','kN','MN','kip','lb','lbf'}));
    if ~isempty(lenUnit), unit = [lenUnit{1} '^2']; end
end
h = 52;                                  % strip height, points
fig.Units = 'points'; pos = fig.Position;
old = findobj(fig,'Type','axes','-depth',1);
set(old,'Units','points');               % keep the drawings at their size
low = pos(4);                            % lowest edge of the drawn boxes
for a = old(:).'                         % 'axis equal' centers the box in the axes
    q = a.Position; dy = diff(a.YLim);
    low = min(low,q(2)+(q(4)-dy*min(q(3)/diff(a.XLim),q(4)/dy))/2);
end
grow = max(0,h-low);                     % use the empty space below them first
fig.Position = [pos(1:3) pos(4)+grow];
for a = old(:).', a.Position(2) = a.Position(2)+grow; end
ax = axes(fig,'Units','points','Position',[0 low+grow-h pos(3) h], ...
          'XLim',[0 pos(3)],'YLim',[0 h],'Visible','off');
hold(ax,'on');
fnt = {'FontName','Times New Roman','FontSize',10,'Color','k'};
if gam==1, law = 'A/A_{max}'; else, law = sprintf('(A/A_{max})^{%.3g}',gam); end
text(ax,pos(3)/2,h-9,sprintf(['Line width = cross-sectional area A (%s), not force: ' ...
     '0.5 + %.3g %s pt, A_{max} = %.4g %s'],unit,wMax,law,gmax,unit), ...
     fnt{:},'HorizontalAlignment','center');
A = [0.1 0.25 0.5]*gmax;                 % round samples, then the full scale
A = [round(A,2,'significant'), gmax];
step = min(110,pos(3)/numel(A)); x0 = pos(3)/2-step*numel(A)/2;
for k=1:numel(A)
    x = x0+(k-1)*step;
    plot(ax,x+[4 44],[16 16],'-','Color',[0.35 0.35 0.35], ...
         'LineWidth',Results.barWidth(A(k),gmax,wMax,gam));
    text(ax,x+50,16,sprintf('%.4g',A(k)),fnt{:});
end
end

%% ========================================================================
function outDir=save(S,fig,outDir)
% Save the figure (PNG + editable .fig), the result struct and a text summary.
% OUTDIR is a bare name under results/, or a path; the resolved path is returned
outDir = Results.resultPath(outDir);
if ~exist(outDir,'dir'), mkdir(outDir); end

if ~isempty(fig) && isgraphics(fig)
    exportgraphics(fig,fullfile(outDir,'layout.png'),'Resolution',1000);
    savefig(fig,fullfile(outDir,'layout.fig'));
end

S.fig = [];             % drop the handle: saving it serializes the whole figure
S.resultDir = '';       % no local path in the file; Results.load sets it on read
if isfield(S,'parameters') && isfield(S.parameters,'resultDir') && ~isempty(S.parameters.resultDir)
    [~,S.parameters.resultDir] = fileparts(regexprep(char(S.parameters.resultDir),'[\\/]+$',''));
end                     % the input folder is kept as its name only, as for a bare name
save(fullfile(outDir,'result.mat'),'S');

if S.equilOK, eqstr = 'OK'; else, eqstr = 'CHECK!'; end
fid = fopen(fullfile(outDir,'summary.txt'),'w');
if fid<0, error('Results:writeFailed','Cannot open summary.txt in %s.',outDir); end
fileGuard = onCleanup(@() fclose(fid));
fprintf(fid,'%s\n',S.label);
fprintf(fid,'----------------------------------------\n');
if ~isempty(S.source), fprintf(fid,'source          : %s\n',S.source); end
if ~isempty(S.units),  fprintf(fid,'units           : %s\n',S.units);  end
fprintf(fid,'mesh            : %d x %d\n',S.nx,S.ny);
if ~isempty(S.domain)
    fprintf(fid,'domain          : %d-corner outline, %d opening(s), %d nodes\n', ...
            size(S.domain.outer,1),numel(S.domain.holes),size(S.NODE,1));
end
if S.minLenCells>0, fprintf(fid,'min member len  : %.6g cells\n',S.minLenCells); end
fprintf(fid,'Vmax            : %s\n',num2str(S.Vmax(:).','%.6g  '));
if ~isnan(S.Z), fprintf(fid,'load path Z/(PH): %.4f\n',S.Z); end
fprintf(fid,'objective J=-Pi : %.6f\n',S.J);
fprintf(fid,'active members  : %d\n',S.nActive);
fprintf(fid,'displayed members: %d\n',S.nMerged);
if S.nLoadIsolated==0 && S.nDangle==0 && S.nIsolated==0
    fprintf(fid,'drawn load path : OK\n');
else
    fprintf(fid,['drawn load path : BROKEN (%d loaded node(s) off path, ' ...
                 '%d dangling, %d isolated)\n'],S.nLoadIsolated,S.nDangle,S.nIsolated);
end
if size(S.X,2)==1
    fprintf(fid,'material volume : %.12g\n',S.matVol(1));
    fprintf(fid,'material Vfrac  : 1 (single bilinear material)\n');
else
    for mm=1:size(S.X,2)
        fprintf(fid,'material %d volume: %.12g\n',mm,S.matVol(mm));
        fprintf(fid,'material %d Vfrac : %.12g\n',mm,S.matVfrac(mm));
    end
end
fprintf(fid,'filter alphaF   : %.3g\n',S.alphaF);
fprintf(fid,'iterations      : %d\n',S.nIter);
fprintf(fid,'converged       : %s\n',string(S.converged));
if isfield(S,'elapsedSeconds'), fprintf(fid,'run time (s)    : %.1f\n',S.elapsedSeconds); end
fprintf(fid,'equil. residual : %.2e\n',S.resid);
fprintf(fid,'equilibrium     : %s\n',eqstr);
clear fileGuard

fprintf('  saved results to: %s\n',outDir);
end

%% ========================================================================
function S=load(caseDir)
% Read one saved run back. CASEDIR is a path, or a bare name under results/
f = fullfile(char(caseDir),'result.mat');
if ~exist(f,'file')   % not a path: look for it under this package's results/
    f = fullfile(Results.pkgRoot(),'results',char(caseDir),'result.mat');
end
if ~exist(f,'file')
    error('Results:noResult', ...
          'No saved result for "%s".\n  Run the case that produces it first.',char(caseDir))
end
D = builtin('load',f,'S'); S = D.S;

% The folder it was read from, so Results.rescale writes back to it
S.resultDir = fileparts(f);
end

%% ========================================================================
function amax=rescale(cases,varargin)
% Redraw finished runs on one line-width scale, set by the largest displayed
% bar of the set, and overwrite their saved figures. Only line widths change.
% CASES are result directories or result structs
opt = struct('maxArea',[],'maxWidth',5,'gamma',1,'quiet',false);
if mod(numel(varargin),2)~=0
    error('Results:optionPairs','Options must be supplied as name/value pairs.');
end
for a=1:2:numel(varargin)-1      % apply 'name',value pairs; reject unknown names
    if ~isfield(opt,varargin{a})
        error('Results:unknownOption','Unknown option "%s".',varargin{a})
    end
    opt.(varargin{a}) = varargin{a+1};
end

if ischar(cases) || isstring(cases), cases = cellstr(cases); end
if isstruct(cases), cases = {cases}; end
cases = cases(~cellfun('isempty',cases));
if isempty(cases), amax = []; return, end

R = Results.loadCases(cases); n = numel(R);
for k=1:n
    if ~isfield(R{k},'resultDir') || isempty(R{k}.resultDir)
        error('Results:notSaved',['Case %d ("%s") was run with no resultDir, so it\n' ...
              '  has no saved figure to rewrite.  Give the case directory by name, or\n' ...
              '  set resultDir on the run.'],k,R{k}.label)
    end
end

% The scale is the largest bar actually DRAWN, through each design's own
% display threshold -- never one the threshold hid
amax = opt.maxArea;
if isempty(amax)
    amax = 0;
    for k=1:n
        Mk = Results.metrics(R{k});
        if ~isempty(Mk.A), amax = max(amax,max(Mk.A)); end
    end
end
if amax<=0
    error('Results:noArea', ...
          'Nothing to scale by: no displayed member in these %d case(s) has area.',n)
end

for k=1:n
    S = R{k};
    S.plotMaxArea = amax; S.plotMaxWidth = opt.maxWidth; S.plotWidthGamma = opt.gamma;
    fig = Results.plot(S);
    Results.save(S,fig,S.resultDir);
    close(fig);
end

if ~opt.quiet
    if opt.gamma==1, mapStr = 'width proportional to area';
    else,            mapStr = sprintf('width on area^%.3g',opt.gamma);
    end
    fprintf(['  ONE line-width scale over %d case(s): full width = %.6g area units,\n' ...
             '  %s.  Thickness now compares across these figures;\n' ...
             '  WHICH members are drawn is unchanged.\n'],n,amax,mapStr);
end
end

end % public methods


methods(Static, Access=private)

function r=pkgRoot()
% The package root, from this file's own location: src/Results.m -> package
r = fileparts(fileparts(mfilename('fullpath')));
end

function d=resultPath(d)
% An absolute path is taken as given; anything else is a name (or subpath)
% under this package's results/ folder
d = char(d);
if ~isempty(regexp(d,'^([A-Za-z]:[\\/]|[\\/])','once')), return, end
d = fullfile(Results.pkgRoot(),'results',d);
end

function R=loadCases(cases)
% Case directories in, results out. Already-loaded results pass straight through
if isstruct(cases{1}), R = cases(:); return, end
n = numel(cases); R = cell(n,1); miss = {};
for k=1:n
    try
        R{k} = Results.load(cases{k});
    catch
        miss{end+1} = char(cases{k}); %#ok<AGROW>
    end
end
if ~isempty(miss)
    error('Results:missing',['%d of %d case(s) have not been run yet:\n    %s\n' ...
          '  Each case is solved once by its own script; this one only redraws.'], ...
          numel(miss),n,strjoin(miss,sprintf('\n    ')))
end
end

function [E,A,M,F]=mergeCollinear(NODE,E,A,M,protectedNode,F)
% Collapse pass-through nodes into single members: a node touched by exactly two
% collinear members of the SAME kind is not a joint, so the two are drawn as one.
% The member force F rides along (an unloaded pass-through node carries one force)
tol = 1e-6; changed = true;
while changed
    changed = false;
    for n=1:size(NODE,1)
        if protectedNode(n), continue, end
        rows = find(E(:,1)==n | E(:,2)==n);
        if numel(rows)~=2, continue, end        % a joint, not a pass-through
        e1 = rows(1); e2 = rows(2);
        if M(e1)~=M(e2), continue, end          % tie meeting strut = real joint

        a = E(e1,1); if a==n, a = E(e1,2); end
        b = E(e2,1); if b==n, b = E(e2,2); end
        if a==b, continue, end

        d1 = NODE(n,:)-NODE(a,:); d2 = NODE(b,:)-NODE(n,:);
        L1 = norm(d1); L2 = norm(d2);
        if L1<eps || L2<eps, continue, end
        % Parallel (zero cross product) AND same sense => a,n,b collinear
        if abs(d1(1)*d2(2)-d1(2)*d2(1)) > tol*L1*L2, continue, end
        if (d1*d2.')<=0, continue, end

        [Anew,iBig] = max([A(e1),A(e2)]);
        Fpair = [F(e1),F(e2)]; Fnew = Fpair(iBig);
        dup  = find((E(:,1)==a & E(:,2)==b) | (E(:,1)==b & E(:,2)==a),1);
        keep = true(size(E,1),1); keep([e1 e2]) = false;
        if isempty(dup)
            E = [E(keep,:); a, b]; A = [A(keep); Anew]; M = [M(keep); M(e1)];
            F = [F(keep); Fnew];
        else
            A(dup) = max(A(dup),Anew);          % absorb into the existing bar
            F(dup) = F(dup) + Fnew;             % parallel bars share the force
            E = E(keep,:); A = A(keep); M = M(keep); F = F(keep);
        end
        changed = true; break                   % indices shifted; restart
    end
end
end

function [nIso,nLoadIso]=supportReach(E,nN,suppNodes,loadNodes)
% Flood out from the supports along the displayed members, and report what is
% never reached: isolated drawn nodes, and loaded nodes off the load path
used = false(nN,1);
seen = false(nN,1); seen(suppNodes) = true;
if ~isempty(E)
    used([E(:,1); E(:,2)]) = true;
    adj = sparse([E(:,1); E(:,2)],[E(:,2); E(:,1)],true,nN,nN);
    stack = suppNodes(:);
    while ~isempty(stack)
        n = stack(end); stack(end) = [];
        nb = find(adj(:,n) & ~seen);
        seen(nb) = true;
        stack = [stack; nb]; %#ok<AGROW>
    end
end
isLoad = false(nN,1); isLoad(loadNodes) = true;
nIso     = nnz(used & ~seen);
nLoadIso = nnz(isLoad & ~seen);
end

function R=reactions(S)
% Support reactions from nodal equilibrium: R = -(Fext + bar forces on the
% node) at the restrained DOFs. A tension bar pulls its end node toward the other
nN = size(S.NODE,1);
d = S.NODE(S.BARS(:,2),:) - S.NODE(S.BARS(:,1),:);
f = S.Fe(:).*(d./sqrt(sum(d.^2,2)));
Fbar = zeros(2*nN,1);
Fbar(1:2:end) = accumarray(S.BARS(:,1),f(:,1),[nN 1]) - accumarray(S.BARS(:,2),f(:,1),[nN 1]);
Fbar(2:2:end) = accumarray(S.BARS(:,1),f(:,2),[nN 1]) - accumarray(S.BARS(:,2),f(:,2),[nN 1]);
R = zeros(2*nN,1);
R(S.fixedDof) = -(S.Fext(S.fixedDof) + Fbar(S.fixedDof));
end

function xyText=forceArrow(ax,S,k,val,len,beyond,fnt)
% Thin arrow of length len along DOF k, pointing in the direction of val with
% its head at the node, and the magnitude as its label. The label sits beyond
% the tail (beyond = true) or beside it, on the side away from midspan.
% Returns the label anchor so the caller can frame it
v = [0 0]; v(2-mod(k,2)) = sign(val);
head = S.NODE(ceil(k/2),:); tail = head - len*v;
plot(ax,[tail(1) head(1)],[tail(2) head(2)],'k-','LineWidth',0.75);
h = 0.22*len; w = [-v(2) v(1)];                      % open V-shaped head
hv = [head - h*v + 0.45*h*w; head; head - h*v - 0.45*h*w];
plot(ax,hv(:,1),hv(:,2),'k-','LineWidth',0.75);
lbl = sprintf('%.4g',abs(val)); gap = 0.012*max(S.width,S.height);
if beyond
    xyText = tail - gap*v;
    hA = {'right','center','left'}; vA = {'top','middle','bottom'};
    text(ax,xyText(1),xyText(2),lbl,fnt{:},'HorizontalAlignment',hA{2-v(1)}, ...
         'VerticalAlignment',vA{2-v(2)});
else
    side = 1; if head(1) <= S.width/2, side = -1; end
    if v(1)~=0, side = 1; end                         % horizontal load: label above
    xyText = tail + 0.35*len*v + side*gap*abs([v(2) v(1)]);
    if v(1)~=0
        text(ax,xyText(1),xyText(2),lbl,fnt{:},'HorizontalAlignment','center', ...
             'VerticalAlignment','bottom');
    else
        hA = {'right','left'};
        text(ax,xyText(1),xyText(2),lbl,fnt{:},'HorizontalAlignment',hA{(side+3)/2}, ...
             'VerticalAlignment','middle');
    end
end
end

function w=barWidth(A,gmax,wMax,gam)
% Line width (pt) of area A: 0.5 pt offset plus the scaled area fraction
w = 0.5+wMax*min(A/gmax,1).^gam;
end

function [amax,wMax,gam]=plotScale(S,ownMax)
% Area drawn at full line width, the width added at it, and the exponent
% (plotMaxArea shares one scale across runs; see Results.rescale)
amax = ownMax;
if ~isempty(S.plotMaxArea), amax = S.plotMaxArea; end
if isempty(amax) || amax<=0, amax = 1; end
wMax = 5;
if ~isempty(S.plotMaxWidth), wMax = S.plotMaxWidth; end
gam = 1;
if ~isempty(S.plotWidthGamma) && S.plotWidthGamma>0, gam = S.plotWidthGamma; end
end

end % private methods
end
