classdef PowerPlantGUI < handle
%POWERPLANTGUI 火力/燃气发电站仿真系统 GUI
%
%   使用方法:
%     app = PowerPlantGUI();   启动界面
%
%   功能:
%     - 机组类型选择与参数配置
%     - 仿真场景设置与运行
%     - 实时曲线显示 (8通道)
%     - 控制模式切换
%     - 数据导出

    properties (Access = public)
        UIFigure           matlab.ui.Figure
        Layout             matlab.ui.container.GridLayout

        % 左侧面板 - 参数配置
        LeftPanel          matlab.ui.container.Panel
        UnitTypeDropDown   matlab.ui.control.DropDown
        ScenarioDropDown   matlab.ui.control.DropDown
        CtrlModeDropDown   matlab.ui.control.DropDown
        TStopField         matlab.ui.control.NumericEditField
        LoadStartField     matlab.ui.control.NumericEditField
        LoadEndField       matlab.ui.control.NumericEditField
        ParamTable         matlab.ui.control.Table

        % 中间区域 - 图形
        CenterPanel        matlab.ui.container.Panel
        TabGroup           matlab.ui.container.TabGroup
        TabOverview        matlab.ui.container.Tab
        TabBoiler          matlab.ui.container.Tab
        TabTurbine         matlab.ui.container.Tab
        TabControl         matlab.ui.container.Tab
        AxesOverview1      matlab.ui.control.UIAxes
        AxesOverview2      matlab.ui.control.UIAxes
        AxesBoiler1        matlab.ui.control.UIAxes
        AxesBoiler2        matlab.ui.control.UIAxes
        AxesTurbine1       matlab.ui.control.UIAxes
        AxesTurbine2       matlab.ui.control.UIAxes
        AxesCtrl1          matlab.ui.control.UIAxes
        AxesCtrl2          matlab.ui.control.UIAxes

        % 右侧面板 - 控制与状态
        RightPanel         matlab.ui.container.Panel
        RunButton          matlab.ui.control.Button
        StopButton         matlab.ui.control.Button
        ExportButton       matlab.ui.control.Button
        StatusLamp         matlab.ui.control.Lamp
        StatusLabel        matlab.ui.control.Label
        ProgressBar        matlab.ui.control.LinearGauge
        ResultText         matlab.ui.control.TextArea

        % 底部状态栏
        BottomPanel        matlab.ui.container.Panel
        TimeLabel          matlab.ui.control.Label
        PowerLabel         matlab.ui.control.Label
        EfficiencyLabel    matlab.ui.control.Label

        % 内部数据
        params             struct
        cfg                struct
        results            struct
        isRunning          logical = false
        timerObj           timer
    end

    methods (Access = public)
        function app = PowerPlantGUI()
            createComponents(app);
            app.params = plant_params('300MW');
            app.cfg = sim_config();
            updateParamTable(app);
        end

        function delete(app)
            if isvalid(app.UIFigure)
                delete(app.UIFigure);
            end
            if ~isempty(app.timerObj) && isvalid(app.timerObj)
                stop(app.timerObj);
                delete(app.timerObj);
            end
        end
    end

    methods (Access = private)
        %% ========== 界面构建 ==========
        function createComponents(app)
            % 主窗口
            app.UIFigure = uifigure('Name', '火力/燃气发电站仿真系统 v1.0', ...
                'Position', [50 50 1400 850], ...
                'Color', [0.94 0.94 0.96]);

            % 主布局: 左250 | 中 | 右250
            app.Layout = uigridlayout(app.UIFigure, [3, 3]);
            app.Layout.RowHeight = {'1x', 40};
            app.Layout.ColumnWidth = {260, '1x', 260};

            createLeftPanel(app);
            createCenterPanel(app);
            createRightPanel(app);
            createBottomPanel(app);
        end

        %% ----- 左侧: 参数配置 -----
        function createLeftPanel(app)
            app.LeftPanel = uipanel(app.Layout, 'Title', '参数配置', ...
                'FontSize', 12, 'FontWeight', 'bold');
            app.LeftPanel.Layout.Row = 1;
            app.LeftPanel.Layout.Column = 1;

            gl = uigridlayout(app.LeftPanel, [8, 2]);
            gl.RowHeight = {30, 30, 30, 30, 30, 30, 30, '1x'};
            gl.ColumnWidth = {'1x', '1x'};

            % 机组类型
            uilabel(gl, 'Text', '机组类型:', 'FontWeight', 'bold');
            app.UnitTypeDropDown = uidropdown(gl, ...
                'Items', {'300MW', '600MW', 'gas_cc'}, ...
                'Value', '300MW', ...
                'ValueChangedFcn', @(~,~) onUnitTypeChange(app));

            % 仿真场景
            uilabel(gl, 'Text', '仿真场景:', 'FontWeight', 'bold');
            app.ScenarioDropDown = uidropdown(gl, ...
                'Items', {'load_change', 'startup', 'shutdown', 'fault'}, ...
                'Value', 'load_change');

            % 控制模式
            uilabel(gl, 'Text', '控制模式:', 'FontWeight', 'bold');
            app.CtrlModeDropDown = uidropdown(gl, ...
                'Items', {'coordinated', 'boiler_follow', 'turbine_follow', 'mpc'}, ...
                'Value', 'coordinated');

            % 仿真时长
            uilabel(gl, 'Text', '仿真时长 (s):', 'FontWeight', 'bold');
            app.TStopField = uieditfield(gl, 'numeric', 'Value', 600, ...
                'Limits', [10 3600]);

            % 负荷范围
            uilabel(gl, 'Text', '起始负荷 (pu):', 'FontWeight', 'bold');
            app.LoadStartField = uieditfield(gl, 'numeric', 'Value', 0.8, ...
                'Limits', [0 1]);

            uilabel(gl, 'Text', '目标负荷 (pu):', 'FontWeight', 'bold');
            app.LoadEndField = uieditfield(gl, 'numeric', 'Value', 1.0, ...
                'Limits', [0 1]);

            % 参数表
            uilabel(gl, 'Text', '主要参数:');
            uilabel(gl, 'Text', '');
            app.ParamTable = uitable(gl, ...
                'ColumnName', {'参数', '值'}, ...
                'ColumnWidth', {120, 100});
            app.ParamTable.Layout.Row = 8;
            app.ParamTable.Layout.Column = [1 2];
        end

        %% ----- 中间: 图形区域 -----
        function createCenterPanel(app)
            app.CenterPanel = uipanel(app.Layout, 'Title', '仿真结果', ...
                'FontSize', 12, 'FontWeight', 'bold');
            app.CenterPanel.Layout.Row = 1;
            app.CenterPanel.Layout.Column = 2;

            app.TabGroup = uitabgroup(app.CenterPanel);

            % 总览
            app.TabOverview = uitab(app.TabGroup, 'Title', '总览');
            g1 = uigridlayout(app.TabOverview, [2, 1]);
            app.AxesOverview1 = uiaxes(g1);
            title(app.AxesOverview1, '功率与负荷');
            app.AxesOverview2 = uiaxes(g1);
            title(app.AxesOverview2, '转速与频率');

            % 锅炉
            app.TabBoiler = uitab(app.TabGroup, 'Title', '锅炉');
            g2 = uigridlayout(app.TabBoiler, [2, 1]);
            app.AxesBoiler1 = uiaxes(g2);
            title(app.AxesBoiler1, '蒸汽压力与温度');
            app.AxesBoiler2 = uiaxes(g2);
            title(app.AxesBoiler2, '汽包水位与流量');

            % 汽机
            app.TabTurbine = uitab(app.TabGroup, 'Title', '汽轮机');
            g3 = uigridlayout(app.TabTurbine, [2, 1]);
            app.AxesTurbine1 = uiaxes(g3);
            title(app.AxesTurbine1, '各级缸功率');
            app.AxesTurbine2 = uiaxes(g3);
            title(app.AxesTurbine2, '凝汽器参数');

            % 控制
            app.TabControl = uitab(app.TabGroup, 'Title', '控制');
            g4 = uigridlayout(app.TabControl, [2, 1]);
            app.AxesCtrl1 = uiaxes(g4);
            title(app.AxesCtrl1, '控制指令');
            app.AxesCtrl2 = uiaxes(g4);
            title(app.AxesCtrl2, '偏差信号');
        end

        %% ----- 右侧: 控制与状态 -----
        function createRightPanel(app)
            app.RightPanel = uipanel(app.Layout, 'Title', '仿真控制', ...
                'FontSize', 12, 'FontWeight', 'bold');
            app.RightPanel.Layout.Row = 1;
            app.RightPanel.Layout.Column = 3;

            gl = uigridlayout(app.RightPanel, [9, 1]);
            gl.RowHeight = {40, 40, 40, 30, 30, 30, '1x', 80, 40};

            % 运行按钮
            app.RunButton = uibutton(gl, 'Text', '▶ 运行仿真', ...
                'FontSize', 14, 'FontWeight', 'bold', ...
                'BackgroundColor', [0.2 0.7 0.3], ...
                'FontColor', [1 1 1], ...
                'ButtonPushedFcn', @(~,~) onRunSimulation(app));

            % 停止按钮
            app.StopButton = uibutton(gl, 'Text', '■ 停止', ...
                'FontSize', 12, ...
                'BackgroundColor', [0.8 0.2 0.2], ...
                'FontColor', [1 1 1], ...
                'Enable', 'off', ...
                'ButtonPushedFcn', @(~,~) onStopSimulation(app));

            % 导出按钮
            app.ExportButton = uibutton(gl, 'Text', '📁 导出数据', ...
                'FontSize', 12, ...
                'ButtonPushedFcn', @(~,~) onExportData(app));

            % 状态指示
            app.StatusLamp = uilamp(gl, 'Color', [0.5 0.5 0.5]);
            app.StatusLabel = uilabel(gl, 'Text', '就绪', ...
                'HorizontalAlignment', 'center', 'FontSize', 11);

            % 进度条
            uilabel(gl, 'Text', '仿真进度:', 'FontSize', 10);
            app.ProgressBar = uigauge(gl, 'linear', 'Limits', [0 100], 'Value', 0);

            % 结果文本
            app.ResultText = uitextarea(gl, 'Editable', 'off', ...
                'Value', {'等待仿真运行...'});

            % 版本信息
            uilabel(gl, 'Text', 'v1.0 | MATLAB R2024a', ...
                'FontSize', 9, 'FontColor', [0.5 0.5 0.5], ...
                'HorizontalAlignment', 'center');
        end

        %% ----- 底部: 状态栏 -----
        function createBottomPanel(app)
            app.BottomPanel = uipanel(app.Layout, ...
                'FontSize', 10, 'BackgroundColor', [0.2 0.2 0.25]);
            app.BottomPanel.Layout.Row = 2;
            app.BottomPanel.Layout.Column = [1, 3];

            gl = uigridlayout(app.BottomPanel, [1, 6]);
            gl.ColumnWidth = {120, 150, 150, 150, '1x', 100};

            app.TimeLabel = uilabel(gl, 'Text', '时间: 0 s', ...
                'FontColor', [0.9 0.9 0.9]);
            app.PowerLabel = uilabel(gl, 'Text', '功率: -- MW', ...
                'FontColor', [0.9 0.9 0.9]);
            app.EfficiencyLabel = uilabel(gl, 'Text', '效率: -- %', ...
                'FontColor', [0.9 0.9 0.9]);
            uilabel(gl, 'Text', '', 'FontColor', [0.9 0.9 0.9]);
            uilabel(gl, 'Text', '火力/燃气发电站仿真系统', ...
                'FontColor', [0.6 0.6 0.7], 'HorizontalAlignment', 'right');
            uilabel(gl, 'Text', '', 'FontColor', [0.9 0.9 0.9]);
        end

        %% ========== 回调函数 ==========
        function onUnitTypeChange(app)
            unit_type = app.UnitTypeDropDown.Value;
            app.params = plant_params(unit_type);
            updateParamTable(app);
            updateStatus(app, sprintf('已切换到 %s 机组', unit_type), [0.2 0.6 1]);
        end

        function onRunSimulation(app)
            if app.isRunning
                return;
            end
            app.isRunning = true;
            app.RunButton.Enable = 'off';
            app.StopButton.Enable = 'on';
            app.StatusLamp.Color = [0.2 0.8 0.2];
            app.StatusLabel.Text = '仿真运行中...';
            app.ProgressBar.Value = 0;
            drawnow;

            try
                % 读取参数
                unit_type = app.UnitTypeDropDown.Value;
                scenario = app.ScenarioDropDown.Value;
                ctrl_mode = app.CtrlModeDropDown.Value;
                t_stop = app.TStopField.Value;

                updateStatus(app, sprintf('正在运行 %s / %s / %s...', unit_type, scenario, ctrl_mode), [0.2 0.8 0.2]);

                % 运行仿真
                app.ProgressBar.Value = 10; drawnow;

                if strcmp(ctrl_mode, 'coordinated') || strcmp(ctrl_mode, 'mpc')
                    results = run_full_sim('unit_type', unit_type, ...
                        'scenario', scenario, 'ctrl_mode', ctrl_mode, ...
                        't_stop', t_stop);
                else
                    results = run_thermal_sim('unit_type', unit_type, ...
                        'scenario', scenario, 't_stop', t_stop);
                end

                app.ProgressBar.Value = 80; drawnow;
                app.results = results;

                % 绘图
                plotResults(app);
                app.ProgressBar.Value = 95; drawnow;

                % 更新状态栏
                if isfield(results, 'turbine') && isfield(results.turbine, 'Pmech')
                    P_final = results.turbine.Pmech(end);
                    app.PowerLabel.Text = sprintf('功率: %.1f MW', P_final);
                end
                app.TimeLabel.Text = sprintf('时间: %.0f s', results.t(end));

                % 更新结果文本
                updateResultText(app);

                app.ProgressBar.Value = 100;
                updateStatus(app, '仿真完成', [0.2 0.7 0.3]);

            catch ME
                updateStatus(app, ['错误: ', ME.message], [0.9 0.2 0.2]);
                app.ResultText.Value = {'仿真失败:', ME.message};
            end

            app.isRunning = false;
            app.RunButton.Enable = 'on';
            app.StopButton.Enable = 'off';
        end

        function onStopSimulation(app)
            app.isRunning = false;
            updateStatus(app, '已停止', [0.9 0.6 0.1]);
            app.RunButton.Enable = 'on';
            app.StopButton.Enable = 'off';
        end

        function onExportData(app)
            if isempty(app.results)
                uialert(app.UIFigure, '没有可导出的数据，请先运行仿真', '提示');
                return;
            end

            % 选择保存路径
            [file, path] = uiputfile({'*.mat','MAT文件 (*.mat)'; '*.csv','CSV文件 (*.csv)'}, ...
                '导出仿真结果', 'sim_results.mat');

            if file == 0
                return;
            end

            full_path = fullfile(path, file);
            results = app.results;  %#ok<NASGU>

            if endsWith(file, '.mat')
                save(full_path, 'results');
            else
                % CSV 导出
                T = table(results.t, ...
                    'VariableNames', {'Time'});
                if isfield(results, 'boiler')
                    T.P_steam = results.boiler.P(:);
                    T.T_steam = results.boiler.Tsh(:);
                end
                if isfield(results, 'turbine')
                    T.P_mech = results.turbine.Pmech(:);
                    T.N = results.turbine.N(:);
                end
                writetable(T, full_path);
            end

            updateStatus(app, sprintf('已导出: %s', full_path), [0.2 0.6 1]);
        end

        %% ========== 绘图函数 ==========
        function plotResults(app)
            r = app.results;
            if isempty(r)
                return;
            end

            % 总览 Tab
            cla(app.AxesOverview1);
            if isfield(r, 'turbine') && isfield(r.turbine, 'Pmech')
                plot(app.AxesOverview1, r.t, r.turbine.Pmech, 'b-', 'LineWidth', 1.5);
                hold(app.AxesOverview1, 'on');
                if isfield(r, 'u') && size(r.u, 2) >= 1
                    plot(app.AxesOverview1, r.t, r.u(:,1)*r.params.turbine.P_rated, 'r--', 'LineWidth', 1);
                    legend(app.AxesOverview1, '实际功率', '负荷指令');
                end
                ylabel(app.AxesOverview1, '功率 (MW)');
                grid(app.AxesOverview1, 'on');
            end

            cla(app.AxesOverview2);
            if isfield(r, 'turbine') && isfield(r.turbine, 'N')
                plot(app.AxesOverview2, r.t, r.turbine.N*3000, 'g-', 'LineWidth', 1.5);
                ylabel(app.AxesOverview2, '转速 (rpm)');
                xlabel(app.AxesOverview2, '时间 (s)');
                grid(app.AxesOverview2, 'on');
            end

            % 锅炉 Tab
            cla(app.AxesBoiler1);
            if isfield(r, 'boiler')
                yyaxis(app.AxesBoiler1, 'left');
                plot(app.AxesBoiler1, r.t, r.boiler.P, 'r-', 'LineWidth', 1.5);
                ylabel(app.AxesBoiler1, '压力 (MPa)');
                yyaxis(app.AxesBoiler1, 'right');
                plot(app.AxesBoiler1, r.t, r.boiler.Tsh, 'b-', 'LineWidth', 1.5);
                ylabel(app.AxesBoiler1, '温度 (°C)');
                legend(app.AxesBoiler1, '蒸汽压力', '蒸汽温度');
                grid(app.AxesBoiler1, 'on');
            end

            cla(app.AxesBoiler2);
            if isfield(r, 'boiler')
                plot(app.AxesBoiler2, r.t, r.boiler.L, 'b-', 'LineWidth', 1.5);
                ylabel(app.AxesBoiler2, '水位 (m)');
                xlabel(app.AxesBoiler2, '时间 (s)');
                grid(app.AxesBoiler2, 'on');
            end

            % 汽机 Tab
            cla(app.AxesTurbine1);
            if isfield(r, 'turbine')
                plot(app.AxesTurbine1, r.t, r.turbine.Php, 'r-', ...
                     r.t, r.turbine.Pip, 'g-', ...
                     r.t, r.turbine.Plp, 'b-', 'LineWidth', 1.2);
                legend(app.AxesTurbine1, 'HP', 'IP', 'LP');
                ylabel(app.AxesTurbine1, '功率 (MW)');
                grid(app.AxesTurbine1, 'on');
            end

            cla(app.AxesTurbine2);
            if isfield(r, 'condenser')
                yyaxis(app.AxesTurbine2, 'left');
                plot(app.AxesTurbine2, r.t, r.condenser.P*1000, 'b-', 'LineWidth', 1.5);
                ylabel(app.AxesTurbine2, '压力 (kPa)');
                yyaxis(app.AxesTurbine2, 'right');
                plot(app.AxesTurbine2, r.t, r.condenser.T, 'r-', 'LineWidth', 1.5);
                ylabel(app.AxesTurbine2, '温度 (°C)');
                xlabel(app.AxesTurbine2, '时间 (s)');
                grid(app.AxesTurbine2, 'on');
            end

            % 控制 Tab
            cla(app.AxesCtrl1);
            if isfield(r, 'u') && size(r.u, 2) >= 2
                plot(app.AxesCtrl1, r.t, r.u(:,1), 'r-', ...
                     r.t, r.u(:,5), 'b-', 'LineWidth', 1.5);
                legend(app.AxesCtrl1, '燃料指令', '阀位指令');
                ylabel(app.AxesCtrl1, 'pu');
                grid(app.AxesCtrl1, 'on');
            end

            cla(app.AxesCtrl2);
            if isfield(r, 'turbine') && isfield(r.turbine, 'Pmech')
                % 功率偏差
                if isfield(r, 'u') && size(r.u, 2) >= 1
                    P_ref = r.u(:,1) * r.params.turbine.P_rated;
                    P_err = r.turbine.Pmech - P_ref;
                    plot(app.AxesCtrl2, r.t, P_err, 'r-', 'LineWidth', 1.5);
                    ylabel(app.AxesCtrl2, '功率偏差 (MW)');
                    xlabel(app.AxesCtrl2, '时间 (s)');
                    grid(app.AxesCtrl2, 'on');
                end
            end
        end

        %% ========== 辅助函数 ==========
        function updateParamTable(app)
            p = app.params;
            data = {
                '机组类型', p.unit_type;
                '锅炉类型', p.boiler.type;
                '主蒸汽压力', sprintf('%.1f MPa', p.boiler.P_steam);
                '主蒸汽温度', sprintf('%.0f °C', p.boiler.T_steam);
                '蒸汽流量', sprintf('%.0f kg/s', p.boiler.m_steam);
                '锅炉效率', sprintf('%.1f%%', p.boiler.eta*100);
                '额定功率', sprintf('%.0f MW', p.turbine.P_rated);
                '排汽压力', sprintf('%.3f MPa', p.turbine.P_exhaust);
                '发电机效率', sprintf('%.1f%%', p.generator.eta*100);
                '端电压', sprintf('%.0f kV', p.generator.V_terminal);
            };
            app.ParamTable.Data = data;
        end

        function updateStatus(app, msg, color)
            app.StatusLamp.Color = color;
            app.StatusLabel.Text = msg;
            drawnow;
        end

        function updateResultText(app)
            r = app.results;
            lines = {'=== 仿真结果摘要 ===', ''};

            if isfield(r, 'scenario')
                lines{end+1} = sprintf('场景: %s', r.scenario);
            end
            if isfield(r, 'ctrl_mode')
                lines{end+1} = sprintf('控制: %s', r.ctrl_mode);
            end
            lines{end+1} = sprintf('时长: %.0f s', r.t(end));
            lines{end+1} = '';

            if isfield(r, 'turbine') && isfield(r.turbine, 'Pmech')
                lines{end+1} = sprintf('最终功率: %.1f MW', r.turbine.Pmech(end));
                lines{end+1} = sprintf('最大功率: %.1f MW', max(r.turbine.Pmech));
                lines{end+1} = sprintf('最小功率: %.1f MW', min(r.turbine.Pmech));
            end
            if isfield(r, 'boiler')
                lines{end+1} = sprintf('最终汽温: %.0f °C', r.boiler.Tsh(end));
                lines{end+1} = sprintf('最终汽压: %.1f MPa', r.boiler.P(end));
            end
            if isfield(r, 'turbine') && isfield(r.turbine, 'N')
                lines{end+1} = sprintf('转速范围: %.0f~%.0f rpm', ...
                    min(r.turbine.N)*3000, max(r.turbine.N)*3000);
            end

            app.ResultText.Value = lines';
        end
    end
end
