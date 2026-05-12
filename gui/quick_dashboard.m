function quick_dashboard(varargin)
%QUICK_DASHBOARD 快速仿真监控面板 (轻量级, 无需 App Designer)
%   quick_dashboard()              默认300MW负荷阶跃
%   quick_dashboard('600MW')       600MW机组
%   quick_dashboard('gas_cc')      联合循环
%
%   使用传统 figure + uicontrol 实现, 兼容性更好

    if nargin == 0
        unit_type = '300MW';
    else
        unit_type = varargin{1};
    end

    params = plant_params(unit_type);
    cfg = sim_config();

    %% 创建主窗口
    fig = figure('Name', sprintf('电站仿真监控 - %s', unit_type), ...
        'Position', [80 80 1300 750], ...
        'Color', [0.95 0.95 0.97], ...
        'NumberTitle', 'off', ...
        'MenuBar', 'none');

    %% ===== 左侧: 控制面板 =====
    uicontrol(fig, 'Style', 'text', 'String', '仿真控制', ...
        'Position', [10 710 200 25], 'FontSize', 12, 'FontWeight', 'bold', ...
        'HorizontalAlignment', 'left', 'BackgroundColor', [0.95 0.95 0.97]);

    % 机组类型
    uicontrol(fig, 'Style', 'text', 'String', '机组类型:', ...
        'Position', [10 680 80 20], 'HorizontalAlignment', 'left', ...
        'BackgroundColor', [0.95 0.95 0.97]);
    h_unit = uicontrol(fig, 'Style', 'popupmenu', ...
        'String', {'300MW', '600MW', 'gas_cc'}, ...
        'Position', [100 680 110 25], 'Value', 1);

    % 场景
    uicontrol(fig, 'Style', 'text', 'String', '仿真场景:', ...
        'Position', [10 650 80 20], 'HorizontalAlignment', 'left', ...
        'BackgroundColor', [0.95 0.95 0.97]);
    h_scenario = uicontrol(fig, 'Style', 'popupmenu', ...
        'String', {'load_change', 'startup', 'shutdown', 'fault'}, ...
        'Position', [100 650 110 25], 'Value', 1);

    % 仿真时长
    uicontrol(fig, 'Style', 'text', 'String', '时长 (s):', ...
        'Position', [10 620 80 20], 'HorizontalAlignment', 'left', ...
        'BackgroundColor', [0.95 0.95 0.97]);
    h_tstop = uicontrol(fig, 'Style', 'edit', 'String', '300', ...
        'Position', [100 620 110 25]);

    % 运行按钮
    h_run = uicontrol(fig, 'Style', 'pushbutton', 'String', '▶ 运行仿真', ...
        'Position', [10 580 200 35], 'FontSize', 12, 'FontWeight', 'bold', ...
        'BackgroundColor', [0.2 0.7 0.3], 'ForegroundColor', 'w');

    % 状态
    h_status = uicontrol(fig, 'Style', 'text', 'String', '就绪', ...
        'Position', [10 555 200 20], 'FontSize', 10, ...
        'HorizontalAlignment', 'center', 'BackgroundColor', [0.95 0.95 0.97]);

    % 参数显示
    param_str = {
        sprintf('锅炉压力: %.1f MPa', params.boiler.P_steam)
        sprintf('蒸汽温度: %.0f °C', params.boiler.T_steam)
        sprintf('额定功率: %.0f MW', params.turbine.P_rated)
        sprintf('锅炉效率: %.1f%%', params.boiler.eta*100)
        sprintf('发电机效率: %.1f%%', params.generator.eta*100)
        sprintf('排汽压力: %.3f MPa', params.turbine.P_exhaust)
    };
    uicontrol(fig, 'Style', 'text', 'String', '机组参数', ...
        'Position', [10 525 200 20], 'FontWeight', 'bold', ...
        'FontSize', 10, 'HorizontalAlignment', 'left', ...
        'BackgroundColor', [0.95 0.95 0.97]);
    uicontrol(fig, 'Style', 'listbox', 'String', param_str, ...
        'Position', [10 380 200 145], 'FontSize', 9, 'Enable', 'inactive');

    % 结果文本
    h_result = uicontrol(fig, 'Style', 'listbox', ...
        'String', {'等待仿真...'}, ...
        'Position', [10 30 200 345], 'FontSize', 9, 'Enable', 'inactive');

    %% ===== 右侧: 图形区域 =====
    % 上方: 功率和转速
    ax1 = axes('Parent', fig, 'Position', [0.22 0.55 0.36 0.38]);
    title(ax1, '汽机功率'); ylabel(ax1, 'MW'); grid(ax1, 'on');

    ax2 = axes('Parent', fig, 'Position', [0.62 0.55 0.36 0.38]);
    title(ax2, '转子转速'); ylabel(ax2, 'rpm'); grid(ax2, 'on');

    % 下方: 压力和温度
    ax3 = axes('Parent', fig, 'Position', [0.22 0.08 0.36 0.38]);
    title(ax3, '蒸汽压力'); ylabel(ax3, 'MPa'); xlabel(ax3, '时间 (s)'); grid(ax3, 'on');

    ax4 = axes('Parent', fig, 'Position', [0.62 0.08 0.36 0.38]);
    title(ax4, '蒸汽温度'); ylabel(ax4, '°C'); xlabel(ax4, '时间 (s)'); grid(ax4, 'on');

    %% 回调: 运行仿真
    set(h_run, 'Callback', @(~,~) run_sim_callback(h_unit, h_scenario, h_tstop, ...
        h_status, h_result, ax1, ax2, ax3, ax4, fig));
end

function run_sim_callback(h_unit, h_scenario, h_tstop, h_status, h_result, ax1, ax2, ax3, ax4, fig)
    % 获取参数
    units = {'300MW', '600MW', 'gas_cc'};
    scenarios = {'load_change', 'startup', 'shutdown', 'fault'};
    unit_type = units{get(h_unit, 'Value')};
    scenario = scenarios{get(h_scenario, 'Value')};
    t_stop = str2double(get(h_tstop, 'String'));

    set(h_status, 'String', '仿真运行中...', 'BackgroundColor', [0.8 1 0.8]);
    set(h_result, 'String', {sprintf('运行: %s / %s', unit_type, scenario), '请稍候...'});
    drawnow;

    try
        tic;
        results = run_thermal_sim('unit_type', unit_type, 'scenario', scenario, 't_stop', t_stop);
        elapsed = toc;

        % 绘图
        axes(ax1); cla; %#ok<LAXES>
        plot(results.t, results.turbine.Pmech, 'b-', 'LineWidth', 1.5);
        title('汽机功率'); ylabel('MW'); grid on;

        axes(ax2); cla; %#ok<LAXES>
        plot(results.t, results.turbine.N*3000, 'g-', 'LineWidth', 1.5);
        title('转子转速'); ylabel('rpm'); grid on;

        axes(ax3); cla; %#ok<LAXES>
        plot(results.t, results.boiler.P, 'r-', 'LineWidth', 1.5);
        title('蒸汽压力'); ylabel('MPa'); xlabel('时间 (s)'); grid on;

        axes(ax4); cla; %#ok<LAXES>
        plot(results.t, results.boiler.Tsh, 'r-', 'LineWidth', 1.5);
        title('蒸汽温度'); ylabel('°C'); xlabel('时间 (s)'); grid on;

        % 结果
        lines = {
            '=== 仿真完成 ==='
            sprintf('场景: %s', scenario)
            sprintf('时长: %.0f s', results.t(end))
            sprintf('耗时: %.2f s', elapsed)
            ''
            sprintf('最终功率: %.1f MW', results.turbine.Pmech(end))
            sprintf('最终汽压: %.2f MPa', results.boiler.P(end))
            sprintf('最终汽温: %.0f °C', results.boiler.Tsh(end))
            sprintf('转速范围: %.0f~%.0f rpm', ...
                min(results.turbine.N)*3000, max(results.turbine.N)*3000)
        };
        set(h_result, 'String', lines);
        set(h_status, 'String', sprintf('完成 (%.1f s)', elapsed), 'BackgroundColor', [0.7 1 0.7]);

    catch ME
        set(h_status, 'String', '错误!', 'BackgroundColor', [1 0.7 0.7]);
        set(h_result, 'String', {'仿真失败:', ME.message});
    end
end
