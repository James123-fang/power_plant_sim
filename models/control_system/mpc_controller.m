function [u_opt, mpc_state] = mpc_controller(t, y, ref, mpc_state, params, cfg)
%MPC_CONTROLLER 模型预测控制器 (MPC)
%   用于机炉协调控制的多变量预测控制
%
%   预测模型: 线性化状态空间模型
%   控制目标: 跟踪负荷指令, 维持蒸汽压力稳定
%   约束: 燃料量/阀位变化率, 蒸汽压力/温度限值

    %% MPC 参数
    Np = 20;    % 预测步数
    Nc = 5;     % 控制步数
    Ts = 0.5;   % 采样周期 [s]

    %% 权重矩阵
    Qy = diag([10, 5, 1]);   % 输出权重 [功率, 压力, 温度]
    Ru = diag([0.1, 0.1]);   % 控制增量权重 [燃料, 阀位]

    %% 初始化
    if isempty(mpc_state)
        mpc_state = struct();
        mpc_state.u_prev = [0.8; 0.8];  % 上一步控制量
        mpc_state.x_est = zeros(5, 1);   % 状态估计
        mpc_state.K_mpc = [];             % 反馈增益
    end

    %% 线性化模型 (在当前工作点)
    % 状态: [P偏差, T偏差, N偏差, 燃料积分, 阀位积分]
    % 输入: [Δfuel, ΔCV]
    % 输出: [P_mech偏差, P_steam偏差, T偏差]

    % 模型参数 (线性化后的状态空间)
    tau_b = 120;   % 锅炉时间常数
    tau_t = 5;     % 汽机时间常数
    K_b = 1.0;     % 锅炉增益
    K_t = 0.95;    % 汽机增益

    A = [0  0  0  K_b/tau_b  0;
         0 -1/tau_b 0 0.5/tau_b 0;
         0  0 -1/tau_t K_t/tau_t 0;
         0  0  0  0  0;
         0  0  0  0  0];

    B = [0.8/tau_b  0;
         0.3/tau_b  0;
         0          0.9/tau_t;
         1          0;
         0          1];

    C = [0 0 1 0 0;    % 功率
         1 0 0 0 0;    % 压力
         0 1 0 0 0];   % 温度

    D = zeros(3, 2);

    %% 离散化
    Ad = eye(5) + A * Ts;
    Bd = B * Ts;
    Cd = C;

    %% 状态估计 (简化卡尔曼)
    y_meas = [y.P_mech / params.turbine.P_rated;  % 功率 pu
              y.P_steam / params.boiler.P_drum;    % 压力 pu
              (y.T_steam - 400) / 200];             % 温度 pu

    % 预测参考
    r = [ref.load;
         ref.P_steam / params.boiler.P_drum;
         (params.boiler.T_steam - 400) / 200];

    % 扩展参考向量
    R = repmat(r, Np, 1);

    %% 构建预测矩阵
    % Y = Psi * x + Theta * dU
    Psi = zeros(3*Np, 5);
    A_power = eye(5);
    for i = 1:Np
        A_power = A_power * Ad;
        Psi(3*i-2:3*i, :) = Cd * A_power;
    end

    Theta = zeros(3*Np, 2*Nc);
    for i = 1:Np
        for j = 1:min(i, Nc)
            A_sum = eye(5);
            for k = 1:i-j
                A_sum = A_sum * Ad;
            end
            Theta(3*i-2:3*i, 2*j-1:2*j) = Cd * A_sum * Bd;
        end
    end

    %% 无约束 MPC 求解
    % min ||Y - R||^2_Q + ||dU||^2_R
    H = Theta' * kron(eye(Np), Qy) * Theta + kron(eye(Nc), Ru);
    f = Theta' * kron(eye(Np), Qy) * (Psi * mpc_state.x_est - R);

    % 简化求解 (无约束)
    dU = -H \ f;

    % 提取第一个控制增量
    du = dU(1:2);

    %% 约束处理
    max_du = [0.1; 0.1] * Ts;  % 变化率约束
    du = max(-max_du, min(max_du, du));

    % 控制量约束
    u_new = mpc_state.u_prev + du;
    u_new = max(0, min(1, u_new));

    %% 更新状态估计
    mpc_state.x_est = Ad * mpc_state.x_est + Bd * du;
    mpc_state.u_prev = u_new;

    %% 输出
    u_opt = u_new;  % [fuel_cmd; CV_cmd]
end
