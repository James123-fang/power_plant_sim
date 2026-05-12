function [u_boiler, u_turbine, state] = coord_controller(t, y, ref, state, params, cfg)
%COORD_CONTROLLER 机炉协调控制器
%   支持两种模式:
%     'boiler_follow'  - 锅炉跟随模式 (汽机调负荷, 锅炉调压力)
%     'turbine_follow' - 汽机跟随模式 (锅炉调负荷, 汽机调压力)
%     'coordinated'    - 协调模式 (同时调节)
%
%   输入 y (测量值):
%     y.P_steam   - 主蒸汽压力 [MPa]
%     y.T_steam   - 主蒸汽温度 [°C]
%     y.P_mech    - 机械功率 [MW]
%     y.N         - 转速 [pu]
%     y.P_drum    - 汽包压力 [MPa]
%
%   输入 ref (指令):
%     ref.load    - 负荷指令 [pu]
%     ref.P_steam - 压力设定 [MPa]
%
%   输出:
%     u_boiler  = [fuel, air, feedwater, spray]
%     u_turbine = [CV] (调节阀开度)

    %% PID 参数 (从配置读取)
    Kp = cfg.control.pid.Kp;
    Ki = cfg.control.pid.Ki;
    Kd = cfg.control.pid.Kd;
    dt = cfg.control.sample_time;

    %% 初始化状态
    if isempty(state)
        state = struct();
        state.integral_P = 0;
        state.integral_N = 0;
        state.prev_P_err = 0;
        state.prev_Ps_err = 0;
        state.fuel_cmd = 0.8;
        state.CV_cmd = 0.8;
    end

    %% 负荷指令处理
    load_cmd = ref.load;
    P_rated = params.turbine.P_rated;
    P_demand = load_cmd * P_rated;  % MW

    %% 测量值
    P_actual = y.P_mech;  % MW
    N_actual = y.N;       % pu
    P_steam = y.P_steam;  % MPa

    %% 功率偏差
    P_err = (P_demand - P_actual) / P_rated;

    %% 压力偏差
    P_steam_ref = ref.P_steam;
    P_err_steam = (P_steam_ref - P_steam) / P_steam_ref;

    %% 控制模式 (固定为协调模式)
    switch lower('coordinated')
        case 'boiler_follow'
            % 汽机直接跟踪负荷, 锅炉调压力
            state.CV_cmd = load_cmd;
            state.integral_P = state.integral_P + P_err_steam * dt;
            dP_err = (P_err_steam - state.prev_P_err) / dt;
            fuel_adj = Kp * P_err_steam + Ki * state.integral_P + Kd * dP_err;
            state.fuel_cmd = max(0, min(1, load_cmd + fuel_adj));
            state.prev_P_err = P_err_steam;

        case 'turbine_follow'
            % 锅炉直接跟踪负荷, 汽机调压力
            state.fuel_cmd = load_cmd;
            state.integral_N = state.integral_N + P_err_steam * dt;
            dP_err = (P_err_steam - state.prev_P_err) / dt;
            CV_adj = -Kp * P_err_steam - Ki * state.integral_N - Kd * dP_err;
            state.CV_cmd = max(0, min(1, load_cmd + CV_adj));
            state.prev_P_err = P_err_steam;

        case 'coordinated'
            % 协调控制: 同时调节锅炉和汽机
            % 前馈 + 反馈

            % 前馈: 负荷指令直接作用
            fuel_ff = load_cmd;
            CV_ff = load_cmd;

            % 反馈1: 功率偏差→汽机
            state.integral_N = state.integral_N + P_err * dt;
            dP_err = (P_err - state.prev_P_err) / dt;
            CV_fb = 0.8 * P_err + 0.05 * state.integral_N + 0.1 * dP_err;
            state.prev_P_err = P_err;

            % 反馈2: 压力偏差→锅炉
            state.integral_P = state.integral_P + P_err_steam * dt;
            dPs_err = (P_err_steam - state.prev_Ps_err) / dt;
            fuel_fb = 1.2 * P_err_steam + 0.08 * state.integral_P + 0.5 * dPs_err;
            state.prev_Ps_err = P_err_steam;

            % 合成
            state.fuel_cmd = max(0, min(1, fuel_ff + fuel_fb));
            state.CV_cmd = max(0, min(1, CV_ff + CV_fb));
    end

    %% 送风量 (跟随燃料量, 保持最佳空燃比)
    air_cmd = state.fuel_cmd * 1.1;  % 10% 过量空气

    %% 给水流量 (跟随蒸汽流量)
    fw_cmd = state.fuel_cmd * params.boiler.m_steam;

    %% 减温喷水 (温度偏高时增加)
    T_err = (y.T_steam - params.boiler.T_steam) / params.boiler.T_steam;
    spray_cmd = max(0, T_err * 10);  % 简化

    %% 输出
    u_boiler = [state.fuel_cmd; air_cmd; fw_cmd; spray_cmd];
    u_turbine = state.CV_cmd;
end
