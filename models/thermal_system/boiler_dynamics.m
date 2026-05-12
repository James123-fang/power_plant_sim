function dxdt = boiler_dynamics(t, x, u, params)
%BOILER_DYNAMICS 锅炉动态模型
%   基于集总参数法的简化锅炉模型
%
%   状态变量 x:
%     x(1) = 汽包压力 P_drum [MPa]
%     x(2) = 汽包水位 L_drum [m]
%     x(3) = 过热蒸汽温度 T_sh [°C]
%     x(4) = 再热蒸汽温度 T_rh [°C]
%     x(5) = 炉膛烟气温度 T_fg [°C]
%
%   输入 u:
%     u(1) = 燃料量指令 m_fuel [pu] (0~1)
%     u(2) = 送风量指令 m_air [pu] (0~1)
%     u(3) = 给水流量 m_fw [kg/s]
%     u(4) = 减温喷水流量 m_spray [kg/s]
%
%   输出 y:
%     y(1) = 主蒸汽压力 [MPa]
%     y(2) = 主蒸汽温度 [°C]
%     y(3) = 主蒸汽流量 [kg/s]
%     y(4) = 再热蒸汽温度 [°C]
%     y(5) = 汽包水位 [m]

    %% 参数提取
    P_drum = params.boiler.P_drum;
    m_steam_nom = params.boiler.m_steam;
    Q_fuel_nom = params.boiler.Q_fuel;
    T_sh_nom = params.boiler.T_steam;
    T_rh_nom = params.boiler.T_reheat;

    %% 状态变量
    P = x(1);   % 汽包压力
    L = x(2);   % 汽包水位
    T_sh = x(3); % 过热蒸汽温度
    T_rh = x(4); % 再热蒸汽温度
    T_fg = x(5); % 炉膛烟气温度

    %% 输入
    m_fuel = max(0, min(1, u(1)));  % 燃料量 [pu]
    m_air = max(0, min(1, u(2)));   % 送风量 [pu]
    m_fw = max(0, u(3));            % 给水流量 [kg/s]
    m_spray = max(0, u(4));         % 喷水流量 [kg/s]

    %% 炉膛燃烧放热
    % 燃烧效率与过量空气系数相关
    excess_air = m_air / max(m_fuel, 0.1) - 1;
    excess_air = max(0.05, min(0.5, excess_air));
    eta_comb = 0.98 - 0.5 * (excess_air - 0.2)^2;  % 最佳过量空气 ~20%
    Q_comb = Q_fuel_nom * m_fuel * eta_comb;  % 燃烧放热 [MW]

    %% 炉膛烟气温度动态
    % 烟气热容
    Cp_fg = 1.2;  % kJ/(kg·K)
    m_fg = 800 * m_air;  % 烟气质量 [kg] (简化)
    tau_fg = 15;  % 炉膛时间常数 [s]

    % 烟气向水冷壁传热
    Q_wall = 0.6 * Q_comb;  % 60%传给水冷壁
    Q_fg_loss = 0.05 * Q_comb;  % 5%散热损失

    dT_fg = (Q_comb - Q_wall - Q_fg_loss) / (m_fg * Cp_fg) * 1000;
    dT_fg = dT_fg - (T_fg - 300) / tau_fg;  % 烟气散热

    %% 汽包压力动态
    % 能量平衡: 蒸发吸热 - 蒸汽带走能量 = 储能变化
    h_fw = 1050;          % 给水焓 [kJ/kg] (简化)
    h_steam = 2800;       % 饱和蒸汽焓 [kJ/kg]
    hfg = 1800;           % 汽化潜热 [kJ/kg]

    % 蒸发量 (与压力和吸热量相关)
    Q_evap = Q_wall * 0.85;  % 85%用于蒸发
    m_evap = Q_evap * 1000 / hfg;  % 蒸发量 [kg/s]

    % 汽包储能变化
    V_drum = 50;          % 汽包容积 [m^3]
    rho_steam = P * 1000 / (461.5 * (T_sh + 273.15));  % 蒸汽密度

    dP = (m_evap - m_steam_nom * P / P_drum) / (V_drum * rho_steam) * 0.1;

    %% 汽包水位动态
    % 质量平衡: 给水 - 蒸发 = 水位变化
    rho_water = 900;  % 饱和水密度 [kg/m^3]
    A_drum = 20;      % 汽包截面积 [m^2]

    dL = (m_fw - m_evap) / (rho_water * A_drum);

    %% 过热蒸汽温度动态
    % 烟气→过热器→蒸汽 的传热
    m_sh = 200;  % 过热器金属热容 [kg] (等效)
    Cp_sh = 0.5; % 金属热容 [kJ/(kg·K)]

    % 过热器传热
    Q_sh = 0.15 * Q_comb * (T_fg - T_sh) / max(T_fg - 200, 50);
    Q_sh = max(0, Q_sh);

    % 减温喷水效果
    T_spray = 200;  % 喷水温度 [°C]
    h_sh = 2800 + 2.0 * (T_sh - 350);  % 过热蒸汽焓
    h_spray = 850;  % 喷水焓

    dT_sh = Q_sh / (m_sh * Cp_sh);
    % 喷水降温效果
    if m_spray > 0
        dT_sh = dT_sh - m_spray * (h_sh - h_spray) / (m_steam_nom * 2.0) * 0.1;
    end
    % 温度趋于额定值的自然阻尼
    dT_sh = dT_sh - (T_sh - T_sh_nom) / 200;

    %% 再热蒸汽温度动态
    m_rh = 150;
    Cp_rh = 0.5;
    Q_rh = 0.08 * Q_comb * (T_fg - T_rh) / max(T_fg - 200, 50);
    Q_rh = max(0, Q_rh);

    dT_rh = Q_rh / (m_rh * Cp_rh) - (T_rh - T_rh_nom) / 300;

    %% 输出限幅
    dP = max(-0.5, min(0.5, dP));
    dL = max(-0.1, min(0.1, dL));
    dT_sh = max(-5, min(5, dT_sh));
    dT_rh = max(-5, min(5, dT_rh));
    dT_fg = max(-20, min(20, dT_fg));

    %% 状态导数
    dxdt = [dP; dL; dT_sh; dT_rh; dT_fg];
end
