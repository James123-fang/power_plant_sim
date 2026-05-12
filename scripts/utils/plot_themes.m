function plot_themes(varargin)
%PLOT_THEMES 统一绘图样式配置
%
%   plot_themes()            应用默认仿真主题
%   plot_themes('dark')      深色主题
%   plot_themes('report')    报告用主题 (白色背景)
%   plot_themes('ppt')       演示用主题 (大字体)

    if nargin == 0
        theme = 'default';
    else
        theme = varargin{1};
    end

    switch lower(theme)
        case 'default'
            set_default_theme();
        case 'dark'
            set_dark_theme();
        case 'report'
            set_report_theme();
        case 'ppt'
            set_ppt_theme();
        otherwise
            warning('未知主题: %s, 使用默认主题', theme);
            set_default_theme();
    end
end

function set_default_theme()
    set(groot, 'DefaultAxesFontSize', 12);
    set(groot, 'DefaultAxesFontName', 'Microsoft YaHei');
    set(groot, 'DefaultAxesLineWidth', 1.2);
    set(groot, 'DefaultLineLineWidth', 1.5);
    set(groot, 'DefaultAxesGridLineStyle', ':');
    set(groot, 'DefaultAxesBox', 'on');
    set(groot, 'DefaultAxesGridAlpha', 0.3);
    set(groot, 'DefaultFigureColor', 'w');
    set(groot, 'DefaultAxesColorOrder', ...
        [0 0.447 0.741; 0.850 0.325 0.098; 0.929 0.694 0.125; ...
         0.494 0.184 0.556; 0.466 0.674 0.188; 0.301 0.745 0.933; ...
         0.635 0.078 0.184]);
    set(groot, 'DefaultFigurePosition', [100 100 800 500]);
    grid on;
end

function set_dark_theme()
    set_default_theme();
    bg_color = [0.15 0.15 0.18];
    ax_color = [0.2 0.2 0.23];
    text_color = [0.9 0.9 0.9];
    grid_color = [0.3 0.3 0.35];

    set(groot, 'DefaultFigureColor', bg_color);
    set(groot, 'DefaultAxesColor', ax_color);
    set(groot, 'DefaultAxesXColor', text_color);
    set(groot, 'DefaultAxesYColor', text_color);
    set(groot, 'DefaultAxesZColor', text_color);
    set(groot, 'DefaultTextColor', text_color);
    set(groot, 'DefaultAxesGridColor', grid_color);
    set(groot, 'DefaultAxesColorOrder', ...
        [0.3 0.7 1; 1 0.5 0.2; 1 0.85 0.3; ...
         0.7 0.4 0.9; 0.5 0.9 0.4; 0.4 0.85 1; ...
         0.9 0.3 0.3]);
end

function set_report_theme()
    set_default_theme();
    set(groot, 'DefaultAxesFontSize', 10);
    set(groot, 'DefaultLineLineWidth', 1.2);
    set(groot, 'DefaultFigurePosition', [100 100 600 400]);
end

function set_ppt_theme()
    set_default_theme();
    set(groot, 'DefaultAxesFontSize', 16);
    set(groot, 'DefaultLineLineWidth', 2.5);
    set(groot, 'DefaultFigurePosition', [100 100 1000 650]);
end
