function [dx, y] = condenser_model(t, x, u, params)
%CONDENSER_MODEL 凝汽器动态模型
%
%   状态变量 x:
%     x(1) = 凝汽器压力 P_cond [MPa]
%     x(2) = 凝结水温度 T_cond [°C]
%
%   输入 u:
%     u(1) = 排汽流量 m_exhaust [kg/s]
%     u(2) = 排汽焓 h_exhaust [kJ/kg]
%     u(3) = 循环冷却水入口温度 T_cw_in [°C]
%     u(4) = 循环冷却水流量 m_cw [kg/s]
%
%   输出 y:
%     y(1) = 凝汽器压力 [MPa]
%     y(2) = 凝结水温度 [°C]
%     y(3) = 凝结水焓 [kJ/kg]
%     y(4) = 循环冷却水出口温度 [°C]

    %% 参数
    A_cond = params.condenser.A_heat;   % 换热面积 [m^2]
    T_cw_in_nom = params.condenser.T_cw_in;
    U_cond = 3500;  % 总传热系数 [W/(m^2·K)]

    %% 状态变量
    P_cond = x(1);
    T_cond = x(2);

    %% 输入
    m_exhaust = max(0, u(1));
    h_exhaust = u(2);
    T_cw_in = u(3);
    m_cw = max(1, u(4));

    %% 饱和温度 (由压力反算)
    T_sat_cond = sat_temp_from_P(P_cond);

    %% 传热计算
    % 蒸汽凝结放热
    h_cond = enthalpy_sat_liquid(P_cond);  % 凝结水焓
    Q_cond = m_exhaust * (h_exhaust - h_cond);  % 放热量 [kW]

    % 冷却水吸热
    Cp_cw = 4.18;  % 冷却水热容 [kJ/(kg·K)]
    T_cw_out = T_cw_in + Q_cond / (m_cw * Cp_cw);

    % 对数平均温差
    dT1 = T_sat_cond - T_cw_out;
    dT2 = T_sat_cond - T_cw_in;
    if abs(dT1 - dT2) < 0.1
        LMTD = (dT1 + dT2) / 2;
    else
        LMTD = (dT1 - dT2) / log(max(dT1, 0.1) / max(dT2, 0.1));
    end
    LMTD = max(LMTD, 1);

    %% 凝汽器压力动态
    % 压力取决于凝结速率和抽气速率
    % 简化: 压力随热负荷和冷却水温度变化
    V_cond = 500;  % 凝汽器容积 [m^3]
    rho_steam = P_cond * 1e6 / (461.5 * (T_sat_cond + 273.15));

    % 蒸汽流入 - 凝结流出 = 储存变化
    m_steam_in = m_exhaust;
    m_cond_out = Q_cond / max((h_exhaust - h_cond), 100);  % 凝结速率

    % 抽气器维持真空
    m_vacuum = 0.1;  % 抽气量 [kg/s]

    dP_cond = (m_steam_in - m_cond_out - m_vacuum) / (V_cond * rho_steam) * 0.001;
    dP_cond = max(-0.001, min(0.001, dP_cond));

    %% 凝结水温度动态
    tau_cond = 10;  % 时间常数 [s]
    dT_cond = (T_sat_cond - T_cond) / tau_cond;

    %% 状态导数
    dx = [dP_cond; dT_cond];

    %% 输出
    y = zeros(4, 1);
    y(1) = P_cond;
    y(2) = T_cond;
    y(3) = h_cond;
    y(4) = T_cw_out;
end

function Tsat = sat_temp_from_P(P)
% 饱和温度近似 [°C]
    if P < 0.001
        P = 0.001;
    end
    lnP = log(P * 1000);  % kPa
    Tsat = 372.74 + 28.85*lnP + 2.12*lnP^2 + 0.085*lnP^3 - 273.15;
end

function hf = enthalpy_sat_liquid(P)
% 饱和水焓 [kJ/kg]
    Tsat = sat_temp_from_P(P);
    if Tsat < 100
        hf = 4.18 * Tsat;
    else
        hf = 418.7 + 3.2 * (Tsat - 100);
    end
end
