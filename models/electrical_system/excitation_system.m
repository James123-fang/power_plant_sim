function [dx, Vf] = excitation_system(t, x, u, params)
%EXCITATION_SYSTEM 励磁系统模型 (IEEE Type ST1A)
%
%   状态变量 x:
%     x(1) = 调节器输出 V_a [pu]
%     x(2) = 稳定回路输出 V_f2 [pu]
%
%   输入 u:
%     u(1) = 参考电压 V_ref [pu]
%     u(2) = 端电压 V_t [pu]
%     u(3) = 无功功率 Q [pu]
%
%   输出:
%     Vf = 励磁电压 [pu]

    %% 参数
    Ka = params.excitation.Ka;      % 调节器增益
    Ta = params.excitation.Ta;      % 调节器时间常数 [s]
    Kf = params.excitation.Kf;      % 稳定回路增益
    Tf = params.excitation.Tf;      % 稳定回路时间常数 [s]
    Vf_max = params.excitation.Vf_max;
    Vf_min = params.excitation.Vf_min;
    Ke = 1.0;   % 励磁机常数
    Te = 0.1;   % 励磁机时间常数 [s]

    %% 状态变量
    Va = x(1);   % 调节器输出
    Vf2 = x(2);  % 稳定回路输出

    %% 输入
    V_ref = u(1);
    Vt = u(2);
    Q = u(3);

    %% 电压偏差
    % 补偿无功功率下垂 (调差系数)
    droop = 0.04;  % 4% 调差系数
    V_err = V_ref - Vt + droop * Q;

    %% 调节器 (一阶惯性)
    dVa = (Ka * V_err - Va) / Ta;
    Va = max(Vf_min/Ka, min(Vf_max/Ka, Va));

    %% 稳定回路 (超前-滞后)
    dVf2 = (Kf * dVa - Vf2) / Tf;

    %% 励磁电压合成
    Vf = Va + Vf2;

    % 限幅
    Vf = max(Vf_min, min(Vf_max, Vf));

    %% 状态导数
    dx = [dVa; dVf2];
end
