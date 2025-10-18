% 数据定义（同上）
fileName = {'Hansel and Gretel Q50'; 'Hansel and Gretel Q80'; 'Hansel and Gretel Q90';
           'Minute in G Q50'; 'Minute in G Q80'; 'Minute in G Q90';
           'Vivace Q50'; 'Vivace Q80'; 'Vivace Q90'};

score = [46.52; 79.76; 89.83; 49.99; 80.43; 90.45; 50.43; 80.29; 90.43];
rhythm = [1.41; 0.38; 0.43; 1.54; 0.77; 0.64; 0.60; 0.38; 0.94];
dynamic = [0.96; 0.93; 0.92; 0.95; 0.97; 0.97; 0.95; 0.98; 0.97];
pitch = [0.55; 0.51; 0.53; 0.64; 0.57; 0.58; 0.54; 0.47; 0.46];

% 创建分组柱状图
figure('Position', [100, 100, 1400, 600]./2);

% Score 子图
subplot(2, 2, 1);
x = 1:3:7;
bar_data = [score(1:3)'; score(4:6)'; score(7:9)'];
b = bar(x, bar_data', 'grouped');
set(gca, 'XTickLabel', {'Hansel and Gretel', 'Minute in G', 'Vivace'});
ylabel('Score');
title('Score by Piece and Quality');
legend('Q50', 'Q80', 'Q90');

% Rhythm 子图
subplot(2, 2, 2);
bar_data = [rhythm(1:3)'; rhythm(4:6)'; rhythm(7:9)'];
b = bar(x, bar_data', 'grouped');
set(gca, 'XTickLabel', {'Hansel and Gretel', 'Minute in G', 'Vivace'});
ylabel('Rhythm');
title('Rhythm by Piece and Quality');

% Dynamic 子图
subplot(2, 2, 3);
bar_data = [dynamic(1:3)'; dynamic(4:6)'; dynamic(7:9)'];
b = bar(x, bar_data', 'grouped');
set(gca, 'XTickLabel', {'Hansel and Gretel', 'Minute in G', 'Vivace'});
ylabel('Dynamic');
title('Dynamic by Piece and Quality');

% Pitch 子图
subplot(2, 2, 4);
bar_data = [pitch(1:3)'; pitch(4:6)'; pitch(7:9)'];
b = bar(x, bar_data', 'grouped');
set(gca, 'XTickLabel', {'Hansel and Gretel', 'Minute in G', 'Vivace'});
ylabel('Pitch');
title('Pitch by Piece and Quality');

% sgtitle('Audio Quality Metrics Analysis');