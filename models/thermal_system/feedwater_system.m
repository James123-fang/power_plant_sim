function [dx, y] = feedwater_system(t, x, u, params)
%FEEDWATER_SYSTEM 给水回热系统模型
%   包含高压加热器、除氧器、低压加热器
%
%   状态变量 x:
%     x(1:3) = 高加1~3出口水温 [°C]
%     x(4)   = 除氧器水位 [m]
%     x(5)   = 除氧器压力 [MPa]
%     x(6:9) = 低加1~4出口水温 [°C]
%
%   输入 u:
%     u(1) = 给水流量 [kg/s]
%     u(2) = 凝结水温度 [°C]
%     u(3) = 汽轮机各级抽汽压力 [MPa] (向量)
%     u(4) = 汽轮机各级抽汽温度 [°C] (向量)
%     u(5) = 锅炉给水需求温度 [°C]
%
%   输出 y:
%     y(1) = 最终给水温度 [°C]
%     y(2) = 最终给水焓 [kJ/kg]
%     y(3) = 给水流量 [kg/s]
%     y(4) = 除氧器水位 [m]

    %% 参数
    n_heaters = params.feedwater.n_heaters;
    T_fw_out = params.feedwater.T_out;
    P_dea = params.feedwater.P_deaerator;

    %% 输入
    m_fw = max(1, u(1));
    T_cond = u(2);
    P_extraction = u(3:3+n_heaters-1);  % 抽汽压力
    T_extraction = u(3+n_heaters:3+2*n_heaters-1);  % 抽汽温度
    T_fw_demand = u(end);

    %% 加热器时间常数
    tau_hp = [30, 25, 20];     % 高加时间常数 [s]
    tau_lp = [20, 15, 12, 10]; % 低加时间常数 [s]

    %% 除氧器
    T_dea = sat_temp_deaerator(P_dea);

    %% 最终给水温度
    T_fw_final = x(3);  % 高加出口温度 (简化)
    h_fw_final = 4.18 * T_fw_final;  % [kJ/kg]

    %% 状态导数
    dx = zeros(9, 1);
    dx(1:3) = [(T_fw_out*0.4 - x(1))/tau_hp(1);
               (T_fw_out*0.6 - x(2))/tau_hp(2);
               (T_fw_out*0.85 - x(3))/tau_hp(3)];
    dx(4) = 0;  % 除氧器水位简化: 平衡态
    dx(5) = 0;  % 除氧器压力简化: 恒定
    dx(6:9) = [(T_dea*0.3 - x(6))/tau_lp(1);
               (T_dea*0.5 - x(7))/tau_lp(2);
               (T_dea*0.7 - x(8))/tau_lp(3);
               (T_dea*0.9 - x(9))/tau_lp(4)];

    %% 输出
    y = zeros(4, 1);
    y(1) = T_fw_final;
    y(2) = h_fw_final;
    y(3) = m_fw;
    y(4) = x(4);
end

function Tsat = sat_temp_deaerator(P)
% 除氧器压力对应的饱和温度
    if P < 0.01
        P = 0.01;
    end
    lnP = log(P * 1000);
    Tsat = 372.74 + 28.85*lnP + 2.12*lnP^2 + 0.085*lnP^3 - 273.15;
end
