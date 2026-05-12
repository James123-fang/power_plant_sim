%MAIN 火力/燃气发电站仿真系统 主入口
%
%   使用方法:
%     main                显示主菜单
%     main('steady')      额定工况稳态计算
%     main('dynamic')     热力系统动态仿真
%     main('full')        全厂集成仿真 (热力+电气+控制)
%     main('control')     控制策略设计
%     main('efficiency')  效率MAP图与变工况
%     main('gui')         启动 App Designer 图形界面
%     main('dashboard')   启动快速监控面板
%     main('demo')        综合演示

function main(varargin)
    root_dir = fileparts(mfilename('fullpath'));
    addpath(genpath(root_dir));

    fprintf('============================================\n');
    fprintf('   火力/燃气发电站仿真系统 v1.0\n');
    fprintf('   MATLAB R2024a + Simulink\n');
    fprintf('============================================\n\n');

    if nargin > 0
        mode = varargin{1};
    else
        mode = show_menu();
    end

    switch lower(mode)
        case {'steady', '1'}
            design_point('300MW');
        case {'dynamic', '2'}
            run_thermal_sim('scenario','load_change','t_stop',600);
        case {'full', '3'}
            run_full_sim('ctrl_mode','coordinated','scenario','load_change','t_stop',300);
        case {'control', '4'}
            run_control_design();
        case {'efficiency', '5'}
            efficiency_map('unit_type','300MW');
        case {'gui', '6'}
            launch_gui();
        case {'dashboard', '7'}
            quick_dashboard();
        case {'demo', '8'}
            run_demo();
        case 'quit'
            return;
        otherwise
            fprintf('未知选项: %s\n', mode);
    end
end

function mode = show_menu()
    fprintf('请选择运行模式:\n');
    fprintf('  1. steady     - 额定工况计算\n');
    fprintf('  2. dynamic    - 热力系统动态仿真\n');
    fprintf('  3. full       - 全厂集成仿真\n');
    fprintf('  4. control    - 控制策略设计\n');
    fprintf('  5. efficiency - 效率MAP图\n');
    fprintf('  6. gui        - 图形界面 (App Designer)\n');
    fprintf('  7. dashboard  - 快速监控面板\n');
    fprintf('  8. demo       - 综合演示\n\n');
    mode = input('输入选项 (1-8): ', 's');
    if isempty(mode), mode = '8'; end
end

function run_control_design()
    fprintf('\n>>> 控制策略设计...\n\n');
    s = tf('s');
    G_boiler = 1 / (120*s + 1);
    G_turbine = 0.95 / (5*s + 1);
    G_plant = G_boiler * G_turbine;
    Kp = 2.0; Ki = 0.05; Kd = 5.0;
    C_pid = Kp + Ki/s + Kd*s/(0.01*s + 1);
    G_closed = feedback(C_pid * G_plant, 1);

    figure('Name','控制系统阶跃响应');
    step(G_closed, 200);
    title('协调控制系统阶跃响应'); grid on;
    fprintf('  PID: Kp=%.2f, Ki=%.3f, Kd=%.2f\n', Kp, Ki, Kd);
end

function run_demo()
    fprintf('\n>>> 综合演示\n\n');
    fprintf('--- 水蒸汽性质 ---\n');
    for P = [5, 10, 17, 25]
        h = steam_table('h', 'PT', P, 540);
        fprintf('  P=%2d MPa, T=540°C: h=%.1f kJ/kg\n', P, h);
    end
    fprintf('\n--- 烟气性质 ---\n');
    for T = [400, 600, 800, 1000]
        Cp = gas_properties('cp', 'flue_gas', T);
        fprintf('  T=%4d°C: Cp=%.3f kJ/(kg·K)\n', T, Cp);
    end
    fprintf('\n--- 额定工况 ---\n');
    design_point('300MW');
    fprintf('\n--- 变工况效率 ---\n');
    efficiency_map('unit_type','300MW','do_plot',false);
    fprintf('演示完成！\n');
end
