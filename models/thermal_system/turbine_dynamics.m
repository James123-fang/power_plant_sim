function dxdt = turbine_dynamics(t, x, u, params)
%TURBINE_DYNAMICS 汽轮机动态模型
%   基于级组特性的汽轮机模型
%
%   状态变量 x:
%     x(1) = 转子转速 N [pu] (标幺值, 1.0 = 3000rpm)
%     x(2) = 高压缸功率 P_hp [MW]
%     x(3) = 中压缸功率 P_ip [MW]
%     x(4) = 低压缸功率 P_lp [MW]
%
%   输入 u:
%     u(1) = 主蒸汽压力 [MPa]
%     u(2) = 主蒸汽温度 [°C]
%     u(3) = 主蒸汽流量 [kg/s]
%     u(4) = 再热蒸汽温度 [°C]
%     u(5) = 高压调节阀开度 CV [pu] (0~1)
%     u(6) = 发电机电磁功率 P_elec [MW]
%     u(7) = 凝汽器压力 [MPa]
%
%   输出 y:
%     y(1) = 机械功率 [MW]
%     y(2) = 转速 [pu]
%     y(3) = 高压缸功率 [MW]
%     y(4) = 中压缸功率 [MW]
%     y(5) = 低压缸功率 [MW]

    %% 参数
    P_rated = params.turbine.P_rated;
    eta_hp = params.turbine.eta_hp;
    eta_ip = params.turbine.eta_ip;
    eta_lp = params.turbine.eta_lp;
    P_exhaust = params.turbine.P_exhaust;
    H = params.generator.H;  % 惯性时间常数

    %% 状态变量
    N = x(1);      % 转速 [pu]
    P_hp = x(2);   % 高压缸功率
    P_ip = x(3);   % 中压缸功率
    P_lp = x(4);   % 低压缸功率

    %% 输入
    P_in = u(1);       % 主蒸汽压力 [MPa]
    T_in = u(2);       % 主蒸汽温度 [°C]
    m_steam = u(3);    % 蒸汽流量 [kg/s]
    T_rh = u(4);       % 再热蒸汽温度 [°C]
    CV = u(5);         % 调节阀开度
    P_elec = u(6);     % 电磁功率
    P_cond = u(7);     % 凝汽器压力

    %% 高压缸模型
    % 蒸汽焓降计算 (简化)
    % 高压缸: 入口→抽汽到再热器
    P_reheat = P_in * 0.2;  % 再热器压力 (约为入口的20%)
    h_in = steam_table('h', 'PT', P_in, T_in);
    h_hp_out = steam_table('h', 'PT', P_reheat, T_in * 0.85);  % 简化

    % 高压缸蒸汽流量 (受调节阀控制)
    m_hp = m_steam * CV;
    % 流量特性修正 (考虑转速)
    m_hp = m_hp * (1 - 0.05 * (N - 1));

    % 高压缸功率
    P_hp_target = m_hp * (h_in - h_hp_out) * eta_hp / 1000;  % MW
    tau_hp = 0.5;  % 高压缸时间常数 [s]
    dP_hp = (P_hp_target - P_hp) / tau_hp;

    %% 中压缸模型
    % 再热蒸汽→中压缸
    h_rh_in = steam_table('h', 'PT', P_reheat, T_rh);
    P_ip_out = P_reheat * 0.1;  % 中压缸出口压力
    h_ip_out = steam_table('h', 'PT', P_ip_out, T_rh * 0.88);

    % 中压缸流量 (受再热器容积影响)
    m_ip = m_hp * 0.95;  % 略小于高压缸 (抽汽)
    P_ip_target = m_ip * (h_rh_in - h_ip_out) * eta_ip / 1000;
    tau_ip = 1.0;  % 中压缸时间常数 (含再热器延迟)
    dP_ip = (P_ip_target - P_ip) / tau_ip;

    %% 低压缸模型
    % 凝汽器压力影响排汽焓
    h_lp_in = h_ip_out;
    h_lp_out = steam_table('h', 'Px', P_cond, 0.9);  % 排汽 (湿蒸汽)

    m_lp = m_ip * 0.93;  % 低压缸抽汽
    P_lp_target = m_lp * (h_lp_in - h_lp_out) * eta_lp / 1000;
    tau_lp = 2.0;  % 低压缸时间常数
    dP_lp = (P_lp_target - P_lp) / tau_lp;

    %% 转子运动方程
    % J * dw/dt = T_m - T_e
    % 用功率表示: 2H * dN/dt = (P_mech - P_elec) / P_rated
    P_mech = P_hp + P_ip + P_lp;  % 总机械功率

    dN = (P_mech - P_elec) / (2 * H * P_rated);
    % 阻尼项
    dN = dN - 0.02 * (N - 1);  % 摩擦阻尼
    dN = max(-0.1, min(0.1, dN));

    %% 状态导数
    dxdt = [dN; dP_hp; dP_ip; dP_lp];
end

function y = turbine_outputs(x, u, params)
%TURBINE_OUTPUTS 汽轮机输出计算
    y = zeros(5, 1);
    y(1) = x(2) + x(3) + x(4);  % 总机械功率 [MW]
    y(2) = x(1);                   % 转速 [pu]
    y(3) = x(2);                   % 高压缸功率
    y(4) = x(3);                   % 中压缸功率
    y(5) = x(4);                   % 低压缸功率
end
