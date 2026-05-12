function cfg = sim_config()
%SIM_CONFIG 仿真全局配置
%   cfg = sim_config() 返回仿真参数配置结构体

    %% ========== 求解器设置 ==========
    cfg.solver.thermal = 'ode23t';      % 热力系统求解器 (stiff, moderate accuracy)
    cfg.solver.electrical = 'ode23tb';  % 电气系统求解器 (stiff)
    cfg.solver.control = 'ode45';       % 控制系统求解器
    cfg.solver.max_step = 0.05;         % 最大步长 [s]
    cfg.solver.min_step = 1e-6;         % 最小步长 [s]
    cfg.solver.rel_tol = 1e-4;          % 相对容差
    cfg.solver.abs_tol = 1e-6;          % 绝对容差
    cfg.solver.initial_step = 0.01;     % 初始步长 [s]

    %% ========== 仿真时间设置 ==========
    cfg.time.t_start = 0;               % 起始时间 [s]
    cfg.time.t_stop = 3600;             % 默认仿真时长 [s] (1小时)
    cfg.time.dt_output = 1;             % 输出采样间隔 [s]

    %% ========== 稳态分析设置 ==========
    cfg.steady.tolerance = 1e-6;        % 稳态收敛容差
    cfg.steady.max_iter = 500;          % 最大迭代次数
    cfg.steady.relaxation = 0.7;        % 松弛因子
    cfg.steady.load_range = [0.3, 1.0]; % 负荷范围 [pu]

    %% ========== 控制系统设置 ==========
    cfg.control.sample_time = 0.05;     % 控制器采样周期 [s]
    cfg.control.dead_band = 0.002;      % 转速死区 [pu]
    cfg.control.rate_limit = 0.1;       % 负荷变化率限制 [pu/s]

    % PID 默认参数
    cfg.control.pid.Kp = 1.0;
    cfg.control.pid.Ki = 0.1;
    cfg.control.pid.Kd = 0.01;
    cfg.control.pid.N = 100;            % 微分滤波系数

    %% ========== 安全保护设置 ==========
    cfg.safety.P_steam_max = 1.1;       % 主蒸汽压力上限 [pu]
    cfg.safety.T_steam_max = 565;       % 主蒸汽温度上限 [°C]
    cfg.safety.T_steam_min = 480;       % 主蒸汽温度下限 [°C]
    cfg.safety.N_max = 1.1;             % 转速上限 [pu]
    cfg.safety.N_min = 0.95;            % 转速下限 [pu]
    cfg.safety.V_max = 1.1;             % 电压上限 [pu]
    cfg.safety.V_min = 0.9;             % 电压下限 [pu]
    cfg.safety.load_runback_rate = 0.5; % 快速减负荷速率 [pu/min]

    %% ========== 输出设置 ==========
    cfg.output.save_mat = true;         % 保存 .mat 文件
    cfg.output.save_csv = true;         % 保存 .csv 文件
    cfg.output.save_fig = true;         % 保存 .fig 图形
    cfg.output.save_png = true;         % 保存 .png 图形
    cfg.output.results_dir = fullfile(fileparts(mfilename('fullpath')), '..', 'results');

    %% ========== 显示设置 ==========
    cfg.display.plot_style = 'default';  % 绘图风格
    cfg.display.font_size = 12;
    cfg.display.line_width = 1.5;
    cfg.display.fig_size = [800, 500];   % 图形尺寸 [px]
end
