%% 钢琴演奏评估系统（完整版）
clc; clear; close all;

TableOne = table("example",10,10,-1,-1,-1,-1,'VariableNames',{'fileName','refLen','testLen','score','rhythm','dynamic','pitch'});
%% dataPath
dataPath = '../../Data/Piano performance Datasets/';
folderList = dir([dataPath,'/*']);
flagFolder = zeros(size(folderList),'logical');
for ii = 3:length(folderList)
    if isfolder([folderList(ii).folder,'/',folderList(ii).name])
        flagFolder(ii) = true;
    end
end
folderList = folderList(flagFolder);
TableTmp = TableOne;
for folderii = 1:length(folderList)
    audioFiles = dir([folderList(folderii).folder,'/',folderList(folderii).name,'/*.mp3']);
    if isempty(audioFiles)
        audioFiles = dir([folderList(folderii).folder,'/',folderList(folderii).name,'/*.wav']);
    end
    refFlag = zeros(1,length(audioFiles),'logical');
    for kk = 1:length(audioFiles)
        if contains(audioFiles(kk).name,'Q100')
            refFlag(kk) = true;
        end
    end
    refAudio = audioFiles(refFlag);
    testAudio = audioFiles(~refFlag);
    for kk = 1:length(testAudio)
        refAudioName = [refAudio.folder,'/',refAudio.name];
        testAudioName = [testAudio(kk).folder,'/',testAudio(kk).name];
        [refLen,audioLen,score,rhythmScore,dynamicScore,pitchScore] = ...
            ScoreingSys(refAudioName,testAudioName);
        TableTmp(1,1) = {string(testAudio(kk).name)};
        TableTmp(1,2) = {refLen};
        TableTmp(1,3) = {audioLen};
        TableTmp(1,4) = {score};
        TableTmp(1,5) = {rhythmScore};
        TableTmp(1,6) = {dynamicScore};
        TableTmp(1,7) = {pitchScore};
        TableOne = cat(1,TableOne,TableTmp);
    end

end
writetable(TableOne,[dataPath,'/results.xlsx']);

function [refLen,audioLen,score,rhythmScore,dynamicScore,pitchScore] =  ScoreingSys(refAudio,testAudio)
%% 1. 系统初始化
Fs = 44100;
% 更新后的权重系数（包含非线性项）
expertWeights = struct(...
    'base', 89.7, ... % 基础分数
    'rhythm', 1.62, ... % 节奏线性项
    'rhythm_sq', -0.82, ... % 节奏平方项
    'dynamics',25.6, ... % 力度线性项
    'dynamics_sq',-12.3, ... % 力度平方项
    'pitch', 7.4, ... % 音准线性项
    'pitch_sq', -3.1 ... % 音准平方项
    );

%% 2. 音频加载与预处理
[origSig, ~] = loadAudio(refAudio, Fs);
[learnSig, ~] = loadAudio(testAudio, Fs);
refLen = length(origSig) /  Fs;
audioLen = length(learnSig) /  Fs;

% 起始时间对齐
[origSig, learnSig] = alignStart(origSig, learnSig, Fs);

% 液态时域滤波
origSig = liquidTimeFilter(origSig, Fs, 0.0125);
learnSig = liquidTimeFilter(learnSig, Fs, 0.0125);

%% 3. 特征提取
featureParams = struct(...
    'frameLen', 1024, ...
    'hopSize', 512, ...
    'tempogramRes', 30, ...
    'liquidFilters', 36 ...
    );

[featOrig, beatOrig] = extractLiquidFeatures(origSig, Fs, featureParams);
[featLearn, beatLearn] = extractLiquidFeatures(learnSig, Fs, featureParams);

%% 4. 对齐分析
alignment = struct();
alignment.rhythm = liquidBeatAlign(beatOrig.times, beatLearn.times, Fs);
alignment.dynamics = liquidDTW(featOrig.dynamics, featLearn.dynamics);
alignment.pitch = liquidDTW(featOrig.pitch, featLearn.pitch);

%% 5. 评估与报告
committee = struct();
committee.rhythm = liquidRhythmEval(alignment.rhythm);
committee.dynamics = liquidDynamicsEval(alignment.dynamics);
committee.pitch = liquidPitchEval(alignment.pitch);

[finalScore, details] = generateLiquidReport(committee, expertWeights);
displayResults(finalScore, details);
score =finalScore;
rhythmScore = committee.rhythm;
dynamicScore = committee.dynamics;
pitchScore = committee.pitch;
end

%% ================== 核心函数实现 ==================
function [y, Fs] = loadAudio(filePath, targetFs)
[y, Fs] = audioread(filePath);
if size(y,2) > 1, y = mean(y,2); end
if Fs ~= targetFs
    gcdFs = gcd(Fs, targetFs);
    y = resample(y, targetFs/gcdFs, Fs/gcdFs);
end
y = y/max(abs(y))*1;
y = y - mean(y);
end

function y = liquidTimeFilter(sig, Fs, tau)
dt = 1/Fs;
alpha = dt/(tau + dt);
y = zeros(size(sig));
state = 0;
for n = 1:length(sig)
    state = (1-alpha)*state + alpha*sig(n);
    y(n) = state;
end
end

function [aligned1, aligned2] = alignStart(sig1, sig2, Fs)
% 能量检测参数
energyWindow = round(0.1*Fs); % 50ms窗口
minSilence = 5000; % 最小静音时长
% 计算能量包络
energy1 = conv(abs(sig1).^2, ones(energyWindow,1)/energyWindow, 'same');
energy2 = conv(abs(sig2).^2, ones(energyWindow,1)/energyWindow, 'same');
% 动态阈值检测
threshold1 = 0.01 * max(energy1);
threshold2 = 0.01 * max(energy2);
% 查找起始点
startIdx1 = findStartPoint(energy1, threshold1, Fs, minSilence);
startIdx2 = findStartPoint(energy2, threshold2, Fs, minSilence);
alignPoint = min(startIdx1, startIdx2);
aligned1 = sig1(alignPoint:end);
aligned2 = sig2(alignPoint:end);
% 统一长度
minLen = min(length(aligned1), length(aligned2));
aligned1 = aligned1(1:minLen);
aligned2 = aligned2(1:minLen);
end

function startIdx = findStartPoint(energy, threshold, Fs, minSilence)
minSamples = round(minSilence * Fs);
above = energy > threshold;
counter = 0;
for i = 1:length(above)
    if above(i)
        counter = counter + 1;
        if counter >= minSamples
            startIdx = max(1, i - minSamples);
            return;
        end
    else
        counter = 0;
    end
end
startIdx = 1;
end

function [feat, beats] = extractLiquidFeatures(y, Fs, params)
% 节奏特征
[odf, ~] = liquidOnsetDetect(y, Fs, 0.0125);
[beatTimes, tempogram] = liquidRhythmAnalysis(odf, Fs, params.tempogramRes, params.hopSize);
% 音高特征
pitch = liquidPitchTrack(y, Fs, params.frameLen, params.hopSize, params.liquidFilters);
% 力度特征
[~, ~, dynamics] = dynamicAnalysis(y, params.frameLen, params.hopSize);
beats = struct('times', beatTimes, 'tempogram', tempogram);
feat = struct('dynamics', dynamics, 'pitch', pitch);
end

function [odf, states] = liquidOnsetDetect(y, Fs, tau)
frameLen = 1024; hop = 512;
numFrames = floor((length(y)-frameLen)/hop);
odf = zeros(1, numFrames);
states = zeros(1, numFrames);
dt = 1/Fs;
alpha = dt/(tau + dt);
state = 0;
for n = 1:numFrames
    frame = y((1:frameLen)+(n-1)*hop);
    energy = sum(abs(diff(frame.^2)));
    state = (1-alpha)*state + alpha*energy;
    odf(n) = state;
    states(n) = state;
end
odf = odf/max(odf);
end

function [beatTimes, tempogram] = liquidRhythmAnalysis(odf, Fs, res, hop)
minBPM = 60; maxBPM = 180;
bpms = linspace(minBPM, maxBPM, res);
t = (0:length(odf)-1)*hop/Fs;
tempogram = zeros(1, res);
for k = 1:res
    freq = bpms(k)/60;
    tempogram(k) = sum(odf .* sin(2*pi*freq*t));
end
tempogram = tempogram/max(tempogram);
minPeakDist = max(1, round(0.0125*Fs/hop));
[~, locs] = findpeaks(odf, 'MinPeakDistance', minPeakDist);
beatTimes = locs * hop / Fs;
end

function pitch = liquidPitchTrack(y, Fs, frameLen, hop, numFilt)
filters = createLiquidFilters(80, 2000, numFilt, Fs, 0.0125);
numFrames = floor((length(y)-frameLen)/hop) + 1;
pitch = zeros(1, numFrames);
for n = 1:numFrames
    frame = y((1:frameLen)+(n-1)*hop) .* hamming(frameLen);
    spec = abs(fft(frame, 2048));
    spec = spec(1:1024);
    resp = zeros(1, numFilt);
    for k = 1:numFilt
        resp(k) = processFilter(filters{k}, spec,Fs);
    end
    [~, idx] = max(resp);
    pitch(n) = filters{idx}.cf;
end
pitch(pitch<80) = 0;
end

function filters = createLiquidFilters(minF, maxF, num, Fs, tau)
cfs = logspace(log10(minF), log10(maxF), num);
filters = cell(1, num);
for k = 1:num
    filters{k} = struct(...
        'cf', cfs(k), ...
        'state', 0, ...
        'alpha', 1/(tau*Fs + 1) ...
        );
end
end

function resp = processFilter(filt, spec,Fs)
freq = linspace(0, Fs/2, 1024*4);
[~, idx] = min(abs(freq - filt.cf));
energy = spec(idx);
filt.state = (1-filt.alpha)*filt.state + filt.alpha*energy;
resp = filt.state;
end

function [rmsE, dynRange, dyn] = dynamicAnalysis(y, flen, hop)
numFrames = floor((length(y)-flen)/hop) + 1;
rmsE = zeros(1, numFrames);
for n = 1:numFrames
    frame = y((1:flen)+(n-1)*hop);
    rmsE(n) = sqrt(mean(frame.^2));
end
dynRange = max(rmsE) - min(rmsE);
dyn = rmsE/max(rmsE);
end

%% ================== 对齐算法 ==================
function align = liquidBeatAlign(ref, perf, Fs)
tau = 0.0125;
n = length(ref); m = length(perf);
cost = inf(n+1, m+1);
cost(1,1) = 0;
for i = 1:n
    for j = 1:m
        td = abs(ref(i)-perf(j));
        cost(i+1,j+1) = 1-exp(-td/tau) + min([cost(i,j), cost(i+1,j), cost(i,j+1)]);
    end
end
[i,j] = deal(n,m);
sync = [];
while i>0 && j>0
    sync = [sync; ref(i) perf(j)];
    [~, idx] = min([cost(i,j), cost(i+1,j), cost(i,j+1)]);
    if idx==1
        i=i-1; j=j-1;
    elseif idx==2
        i=i-1;
    else
        j=j-1;
    end
end
sync = flipud(sync);
td = sync(:,2)-sync(:,1);
conf = exp(-abs(td)/tau);
align = struct('syncPoints', sync, 'matchConfidence', conf);
end

function align = liquidDTW(s1, s2)
n = length(s1); m = length(s2);
dtw = inf(n+1, m+1);
dtw(1,1) = 0;
for i = 1:n
    for j = 1:m
        cost = abs(s1(i)-s2(j));
        dtw(i+1,j+1) = cost + min([dtw(i,j), dtw(i+1,j), dtw(i,j+1)]);
    end
end
[i,j] = deal(n,m);
path = [];
while i>0 || j>0
    path = [path; i j];
    if i==0
        j=j-1;
    elseif j==0
        i=i-1;
    else
        [~, idx] = min([dtw(i,j), dtw(i+1,j), dtw(i,j+1)]);
        if idx==1
            i=i-1;
            j=j-1;
        else
            j=j-1;
        end
    end
end
path = path(all(path>0,2), :);
path = flipud(path);
align = struct('alignedSeq1', s1(path(:,1)), 'alignedSeq2', s2(path(:,2)));
end

%% ================== 评估模块 ==================
function s = liquidRhythmEval(align)
td = align.syncPoints(:,2) - align.syncPoints(:,1);
consist = 1 / (1 + std(td));
conf = mean(align.matchConfidence);
s = 5*conf + 5*consist;
end

function s = liquidDynamicsEval(align)
r = align.alignedSeq1;
p = align.alignedSeq2;
% 计算相关系数
corr = sum(r.*p)/(norm(r)*norm(p));
corr = max(min(corr,1),0);
% 修正动态范围计算（替换原range函数）
if isempty(r) || isempty(p)
    dynRange = 0;
else
    range_p = max(p) - min(p);
    range_r = max(r) - min(r);
    if range_r == 0
        dynRange = 0;
    else
        dynRange = range_p / range_r;
    end

end
% 处理异常值
if isnan(dynRange) || isinf(dynRange)
    dynRange = 0;
end
s = 0.2*corr + 0.8*dynRange;
end

function s = liquidPitchEval(align)
r = align.alignedSeq1;
p = align.alignedSeq2;
valid = r>0 & p>0;
if sum(valid)<2
    s=0;
    return;
end
err = abs(p(valid)-r(valid))./r(valid);
s = 1 - tanh(mean(err)*2);
s = max(s,0);
end

function [finalScore, details] = generateLiquidReport(com, weights)
% 非线性加权计算公式
rhythm_term = com.rhythm * weights.rhythm + (com.rhythm)^2 * weights.rhythm_sq;
dynamics_term = com.dynamics * weights.dynamics + (com.dynamics)^2 * weights.dynamics_sq;
pitch_term = com.pitch * weights.pitch + (com.pitch)^2 * weights.pitch_sq;

% 保持细节输出为原始值百分比（兼容旧版报表）
details = struct(...
    'rhythm', com.rhythm * 100, ...
    'dynamics', com.dynamics * 100, ...
    'pitch', com.pitch * 100 ...
    );

X1=details.rhythm;
X2=details.dynamics;
X3=details.pitch;
X=[X1,X2,X3];
X_poly = [1./X, X, X.^2, X.^3];
b=[-24045.3302108033
    0
    0
    -44.1744933110083
    367.285016322305
    -288.326556437004
    0.436820371893266
    -5.15725819120770
    4.58655377798195
    -0.00145950684544800
    0.0224919778528319
    -0.0228315739493802];
Score = X_poly * b;
finalScore =Score;

end

function displayResults(score, det)
fprintf('===== 评估结果 =====\n');
fprintf('综合评分: %.2f/100\n', score);
fprintf('节奏: %.1f (LNN时序对齐)\n', det.rhythm);
fprintf('力度: %.1f (动态DTW)\n', det.dynamics);
fprintf('音准: %.1f (液态滤波)\n', det.pitch);
fprintf('====================\n');
end

