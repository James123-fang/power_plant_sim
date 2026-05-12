function [dx, y] = generator_model(t, x, u, params)
%GENERATOR_MODEL 同步发电机 dq轴模型
%
%   状态变量 x:
%     x(1) = d轴磁链 ψ_d [pu]
%     x(2) = q轴磁链 ψ_q [pu]
%     x(3) = 转子磁链 ψ_f [pu] (励磁绕组)
%     x(4) = 转速偏差 Δω [pu]
%     x(5) = 功角 δ [rad]
%
%   输入 u:
%     u(1) = 励磁电压 V_f [pu]
%     u(2) = 机械功率 P_mech [pu]
%     u(3) = 电网电压 V_grid [pu]
%     u(4) = 电网频率 f_grid [pu]
%
%   输出 y:
%     y(1) = 端电压 V_t [pu]
%     y(2) = 电磁功率 P_e [pu]
%     y(3) = 无功功率 Q [pu]
%     y(4) = 定子电流 I_s [pu]
%     y(5) = 功角 δ [deg]

    %% 参数
    Xd = params.generator.Xd;
    Xd_prime = params.generator.Xd_prime;
    Xq = params.generator.Xq;
    H = params.generator.H;
    D = 2.0;  % 阻尼系数 [pu]
    Td0_prime = 5.0;  % d轴暂态开路时间常数 [s]
    omega_s = 2 * pi * params.generator.f_rated;  % 同步角速度

    %% 状态变量
    psi_d = x(1);
    psi_q = x(2);
    psi_f = x(3);
    dw = x(4);       % 转速偏差
    delta = x(5);     % 功角

    %% 输入
    Vf = u(1);        % 励磁电压
    P_mech = u(2);    % 机械功率
    V_grid = u(3);    % 电网电压
    f_grid = u(4);    % 电网频率

    omega = 1 + dw;   % 转速 [pu]

    %% 电压方程 (稳态简化)
    % 端电压在 dq 坐标系下的分量
    Vd = V_grid * sin(delta);
    Vq = V_grid * cos(delta);

    % 定子电流 (忽略定子暂态)
    Id = (psi_f - psi_d) / (Xd - Xd_prime);
    Iq = -psi_q / Xq;

    % 磁链方程
    psi_d = Vq;
    psi_q = -Vd;

    %% 电磁功率
    P_e = psi_d * Iq - psi_q * Id;

    %% 励磁绕组动态
    % dψ_f/dt = (Vf - (Xd - Xd_prime) * Id - psi_f) / Td0_prime
    dpsi_f = (Vf - (Xd - Xd_prime) * Id * 0.1 - psi_f) / Td0_prime;

    %% 转子运动方程
    % 2H * dω/dt = P_mech - P_e - D*Δω
    dP = P_mech - P_e - D * dw;
    ddw = dP / (2 * H);

    % 功角方程
    ddelta = omega_s * dw;

    %% 输出
    Vt = sqrt(Vd^2 + Vq^2);  % 端电压幅值
    Is = sqrt(Id^2 + Iq^2);  % 定子电流幅值
    Q = Vd * Iq - Vq * Id;   % 无功功率

    %% 状态导数
    dx = [0; 0; dpsi_f; ddw; ddelta];  % ψ_d, ψ_q 稳态不变

    %% 输出向量
    y = [Vt; P_e; Q; Is; rad2deg(delta)];
end
