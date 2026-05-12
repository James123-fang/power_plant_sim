function params = plant_params(varargin)
%PLANT_PARAMS 电站额定工况参数配置
%   params = plant_params()           使用默认 300MW 机组参数
%   params = plant_params('600MW')    使用 600MW 机组参数
%
%   输出 params 结构体包含锅炉、汽轮机、发电机、辅机等全部参数

    if nargin == 0
        unit_type = '300MW';
    else
        unit_type = varargin{1};
    end

    %% ========== 机组基本信息 ==========
    params.unit_type = unit_type;
    params.unit_name = '火力发电机组仿真模型';

    switch lower(unit_type)
        case '300mw'
            params = params_300mw(params);
        case '600mw'
            params = params_600mw(params);
        case 'gas_cc'
            params = params_gas_cc(params);
        otherwise
            error('不支持的机组类型: %s。可选: 300MW, 600MW, gas_cc', unit_type);
    end

    %% ========== 通用物理常数 ==========
    params.const.g = 9.81;          % 重力加速度 [m/s^2]
    params.const.sigma = 5.67e-8;   % Stefan-Boltzmann 常数 [W/(m^2·K^4)]
    params.const.R = 8.314;         % 通用气体常数 [J/(mol·K)]
    params.const.R_air = 287.05;    % 空气气体常数 [J/(kg·K)]
end

%% ====================================================================
%  300MW 亚临界机组
%  ====================================================================
function params = params_300mw(params)
    % --- 锅炉参数 ---
    params.boiler.type = 'subcritical';
    params.boiler.P_steam = 17.0;       % 主蒸汽压力 [MPa]
    params.boiler.T_steam = 540;        % 主蒸汽温度 [°C]
    params.boiler.P_reheat = 3.5;       % 再热蒸汽压力 [MPa]
    params.boiler.T_reheat = 540;       % 再热蒸汽温度 [°C]
    params.boiler.m_steam = 260;        % 主蒸汽流量 [kg/s]
    params.boiler.Q_fuel = 750;         % 燃料输入热量 [MW]
    params.boiler.eta = 0.92;           % 锅炉效率
    params.boiler.T_feedwater = 270;    % 给水温度 [°C]
    params.boiler.P_drum = 18.5;        % 汽包压力 [MPa]
    params.boiler.n_reheater = 2;       % 再热级数
    params.boiler.T_air_preheat = 320;  % 空气预热器出口温度 [°C]

    % --- 汽轮机参数 ---
    params.turbine.type = 'subcritical_reheat';
    params.turbine.P_in = 16.5;         % 高压缸进汽压力 [MPa]
    params.turbine.T_in = 538;          % 高压缸进汽温度 [°C]
    params.turbine.P_exhaust = 0.005;   % 排汽压力 [MPa] (凝汽器压力)
    params.turbine.eta_hp = 0.87;       % 高压缸效率
    params.turbine.eta_ip = 0.90;       % 中压缸效率
    params.turbine.eta_lp = 0.88;       % 低压缸效率
    params.turbine.n_stages_hp = 10;    % 高压缸级数
    params.turbine.n_stages_ip = 8;     % 中压缸级数
    params.turbine.n_stages_lp = 2*5;   % 低压缸级数(双流)
    params.turbine.shaft_speed = 3000;  % 转速 [rpm]
    params.turbine.P_rated = 300;       % 额定功率 [MW]

    % --- 凝汽器参数 ---
    params.condenser.P = 0.005;         % 凝汽器压力 [MPa]
    params.condenser.T_cw_in = 20;      % 循环冷却水入口温度 [°C]
    params.condenser.T_cw_out = 32;     % 循环冷却水出口温度 [°C]
    params.condenser.A_heat = 18000;    % 换热面积 [m^2]
    params.condenser.eta = 0.95;        % 凝汽器效率

    % --- 回热系统参数 ---
    params.feedwater.n_heaters = 8;     % 回热级数 (3高加+1除氧+4低加)
    params.feedwater.T_out = 270;       % 最终给水温度 [°C]
    params.feedwater.P_deaerator = 0.7; % 除氧器压力 [MPa]

    % --- 发电机参数 ---
    params.generator.P_rated = 300;     % 额定功率 [MW]
    params.generator.V_terminal = 20;   % 端电压 [kV]
    params.generator.f_rated = 50;      % 额定频率 [Hz]
    params.generator.n_poles = 2;       % 极对数
    params.generator.eta = 0.987;       % 发电机效率
    params.generator.PF = 0.85;         % 功率因数
    params.generator.Xd = 1.8;          % d轴同步电抗 [pu]
    params.generator.Xd_prime = 0.3;    % d轴暂态电抗 [pu]
    params.generator.Xq = 1.7;          % q轴同步电抗 [pu]
    params.generator.H = 3.5;           % 惯性时间常数 [s]

    % --- 励磁系统参数 ---
    params.excitation.type = 'ST1A';
    params.excitation.Ka = 200;         % 励磁调节器增益
    params.excitation.Ta = 0.01;        % 调节器时间常数 [s]
    params.excitation.Kf = 0.03;        % 稳定回路增益
    params.excitation.Tf = 1.0;         % 稳定回路时间常数 [s]
    params.excitation.Vf_max = 6.0;     % 最大励磁电压 [pu]
    params.excitation.Vf_min = -6.0;    % 最小励磁电压 [pu]

    % --- 变压器参数 ---
    params.transformer.S_rated = 360;   % 额定容量 [MVA]
    params.transformer.V_primary = 20;  % 高压侧电压 [kV]
    params.transformer.V_secondary = 220; % 低压侧电压 [kV]
    params.transformer.X = 0.14;        % 短路电抗 [pu]
    params.transformer.eta = 0.995;     % 效率
end

%% ====================================================================
%  600MW 超临界机组
%  ====================================================================
function params = params_600mw(params)
    % --- 锅炉参数 ---
    params.boiler.type = 'supercritical';
    params.boiler.P_steam = 25.4;       % 主蒸汽压力 [MPa]
    params.boiler.T_steam = 571;        % 主蒸汽温度 [°C]
    params.boiler.P_reheat = 4.5;       % 再热蒸汽压力 [MPa]
    params.boiler.T_reheat = 569;       % 再热蒸汽温度 [°C]
    params.boiler.m_steam = 480;        % 主蒸汽流量 [kg/s]
    params.boiler.Q_fuel = 1400;        % 燃料输入热量 [MW]
    params.boiler.eta = 0.935;          % 锅炉效率
    params.boiler.T_feedwater = 295;    % 给水温度 [°C]
    params.boiler.P_drum = NaN;         % 超临界无汽包
    params.boiler.n_reheater = 2;
    params.boiler.T_air_preheat = 340;

    % --- 汽轮机参数 ---
    params.turbine.type = 'supercritical_reheat';
    params.turbine.P_in = 24.2;
    params.turbine.T_in = 569;
    params.turbine.P_exhaust = 0.0045;
    params.turbine.eta_hp = 0.89;
    params.turbine.eta_ip = 0.92;
    params.turbine.eta_lp = 0.90;
    params.turbine.n_stages_hp = 12;
    params.turbine.n_stages_ip = 9;
    params.turbine.n_stages_lp = 2*6;
    params.turbine.shaft_speed = 3000;
    params.turbine.P_rated = 600;

    % --- 凝汽器 ---
    params.condenser.P = 0.0045;
    params.condenser.T_cw_in = 20;
    params.condenser.T_cw_out = 33;
    params.condenser.A_heat = 32000;
    params.condenser.eta = 0.95;

    % --- 回热系统 ---
    params.feedwater.n_heaters = 8;
    params.feedwater.T_out = 295;
    params.feedwater.P_deaerator = 1.0;

    % --- 发电机 ---
    params.generator.P_rated = 600;
    params.generator.V_terminal = 20;
    params.generator.f_rated = 50;
    params.generator.n_poles = 2;
    params.generator.eta = 0.989;
    params.generator.PF = 0.9;
    params.generator.Xd = 1.9;
    params.generator.Xd_prime = 0.28;
    params.generator.Xq = 1.8;
    params.generator.H = 4.0;

    % --- 励磁系统 ---
    params.excitation.type = 'ST1A';
    params.excitation.Ka = 250;
    params.excitation.Ta = 0.008;
    params.excitation.Kf = 0.03;
    params.excitation.Tf = 1.0;
    params.excitation.Vf_max = 6.5;
    params.excitation.Vf_min = -6.5;

    % --- 变压器 ---
    params.transformer.S_rated = 720;
    params.transformer.V_primary = 20;
    params.transformer.V_secondary = 500;
    params.transformer.X = 0.15;
    params.transformer.eta = 0.996;
end

%% ====================================================================
%  燃气-蒸汽联合循环 (300MW等级)
%  ====================================================================
function params = params_gas_cc(params)
    % --- 燃气轮机参数 ---
    params.gas_turbine.P_rated = 200;       % 燃机额定功率 [MW]
    params.gas_turbine.eta = 0.38;          % 燃机效率
    params.gas_turbine.P_ratio = 18;        % 压比
    params.gas_turbine.T_inlet = 1300;      % 透平入口温度 [°C]
    params.gas_turbine.T_exhaust = 580;     % 排烟温度 [°C]
    params.gas_turbine.m_air = 600;         % 空气流量 [kg/s]
    params.gas_turbine.eta_compressor = 0.88;
    params.gas_turbine.eta_turbine = 0.90;
    params.gas_turbine.pressure_ratio = 18;

    % --- 余热锅炉参数 ---
    params.hrsg.T_gas_in = 580;             % 烟气入口温度 [°C]
    params.hrsg.T_gas_out = 90;             % 烟气出口温度 [°C]
    params.hrsg.P_steam = 12.5;             % 主蒸汽压力 [MPa]
    params.hrsg.T_steam = 540;              % 主蒸汽温度 [°C]
    params.hrsg.m_steam = 80;               % 蒸汽流量 [kg/s]
    params.hrsg.P_reheat = 3.0;             % 再热压力 [MPa]
    params.hrsg.T_reheat = 540;             % 再热温度 [°C]
    params.hrsg.n_pressure = 2;             % 压力级数 (双压/三压)

    % --- 联合循环汽轮机 ---
    params.turbine.type = 'cc_steam';
    params.turbine.P_in = 12.0;
    params.turbine.T_in = 538;
    params.turbine.P_exhaust = 0.006;
    params.turbine.eta_hp = 0.88;
    params.turbine.eta_ip = 0.91;
    params.turbine.eta_lp = 0.89;
    params.turbine.n_stages_hp = 8;
    params.turbine.n_stages_ip = 6;
    params.turbine.n_stages_lp = 2*4;
    params.turbine.shaft_speed = 3000;
    params.turbine.P_rated = 100;

    % --- 凝汽器 ---
    params.condenser.P = 0.006;
    params.condenser.T_cw_in = 20;
    params.condenser.T_cw_out = 30;
    params.condenser.A_heat = 12000;
    params.condenser.eta = 0.95;

    % --- 联合循环总参数 ---
    params.cc.P_total = 300;                % 联合循环总功率 [MW]
    params.cc.eta_net = 0.58;               % 联合循环净效率
    params.cc.heat_rate = 6200;             % 热耗率 [kJ/kWh]

    % --- 发电机 ---
    params.generator.P_rated = 300;
    params.generator.V_terminal = 20;
    params.generator.f_rated = 50;
    params.generator.n_poles = 2;
    params.generator.eta = 0.988;
    params.generator.PF = 0.85;
    params.generator.Xd = 1.8;
    params.generator.Xd_prime = 0.3;
    params.generator.Xq = 1.7;
    params.generator.H = 3.5;

    % --- 励磁系统 ---
    params.excitation.type = 'ST1A';
    params.excitation.Ka = 200;
    params.excitation.Ta = 0.01;
    params.excitation.Kf = 0.03;
    params.excitation.Tf = 1.0;
    params.excitation.Vf_max = 6.0;
    params.excitation.Vf_min = -6.0;

    % --- 变压器 ---
    params.transformer.S_rated = 360;
    params.transformer.V_primary = 20;
    params.transformer.V_secondary = 220;
    params.transformer.X = 0.14;
    params.transformer.eta = 0.995;
end
