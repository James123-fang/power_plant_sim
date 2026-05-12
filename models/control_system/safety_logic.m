function [action, state] = safety_logic(t, y, state, params, cfg)
%SAFETY_LOGIC 安全保护逻辑 (基于状态机)
%
%   监控参数:
%     - 蒸汽压力/温度 超限
%     - 转速 超限
%     - 发电机电压 超限
%     - 汽包水位 超限
%
%   保护动作:
%     'normal'     - 正常运行
%     'alarm'      - 报警
%     'runback'    - 快速减负荷 (RB)
%     'trip'       - 跳闸停机 (MFT)
%
%   输出 action:
%     struct with fields:
%       .fuel_cmd   - 燃料指令 (pu)
%       .CV_cmd     - 阀位指令 (pu)
%       .trip       - 是否跳闸
%       .alarm_code - 报警代码

    %% 初始化状态
    if isempty(state)
        state = struct();
        state.status = 'normal';
        state.alarm_count = 0;
        state.runback_timer = 0;
        state.trip_timer = 0;
        state.warnings = {};
    end

    %% 保护阈值
    P_max = params.boiler.P_steam * cfg.safety.P_steam_max;
    T_max = cfg.safety.T_steam_max;
    T_min = cfg.safety.T_steam_min;
    N_max = cfg.safety.N_max;
    N_min = cfg.safety.N_min;
    V_max = cfg.safety.V_max;
    V_min = cfg.safety.V_min;
    L_max = 0.5;   % 汽包水位上限 [m]
    L_min = -0.5;  % 汽包水位下限 [m]

    %% 检测超限
    alarms = {};

    % 蒸汽压力
    if isfield(y, 'P_steam') && y.P_steam > P_max
        alarms{end+1} = 'P_STEAM_HIGH';
    end
    if isfield(y, 'P_steam') && y.P_steam < P_max * 0.5
        alarms{end+1} = 'P_STEAM_LOW';
    end

    % 蒸汽温度
    if isfield(y, 'T_steam')
        if y.T_steam > T_max
            alarms{end+1} = 'T_STEAM_HIGH';
        elseif y.T_steam < T_min
            alarms{end+1} = 'T_STEAM_LOW';
        end
    end

    % 转速
    if isfield(y, 'N')
        if y.N > N_max
            alarms{end+1} = 'N_HIGH';
        elseif y.N < N_min
            alarms{end+1} = 'N_LOW';
        end
    end

    % 电压
    if isfield(y, 'V_t')
        if y.V_t > V_max
            alarms{end+1} = 'V_HIGH';
        elseif y.V_t < V_min
            alarms{end+1} = 'V_LOW';
        end
    end

    % 汽包水位
    if isfield(y, 'L_drum')
        if y.L_drum > L_max
            alarms{end+1} = 'DRUM_LEVEL_HIGH';
        elseif y.L_drum < L_min
            alarms{end+1} = 'DRUM_LEVEL_LOW';
        end
    end

    %% 状态机逻辑
    switch state.status
        case 'normal'
            if ~isempty(alarms)
                state.alarm_count = state.alarm_count + 1;
                if any(contains(alarms, {'N_HIGH', 'P_STEAM_HIGH'}))
                    % 严重超限 → 直接RB
                    state.status = 'runback';
                    state.runback_timer = 0;
                else
                    state.status = 'alarm';
                end
            end

        case 'alarm'
            if isempty(alarms)
                state.alarm_count = max(0, state.alarm_count - 1);
                if state.alarm_count == 0
                    state.status = 'normal';
                end
            else
                state.alarm_count = state.alarm_count + 1;
                if state.alarm_count >= 3
                    state.status = 'runback';
                    state.runback_timer = 0;
                end
            end

        case 'runback'
            state.runback_timer = state.runback_timer + 1;
            % 持续减负荷
            if state.runback_timer > 60  % 60秒后检查
                if isempty(alarms)
                    state.status = 'normal';
                    state.alarm_count = 0;
                elseif any(contains(alarms, {'N_HIGH', 'DRUM_LEVEL_LOW'}))
                    state.status = 'trip';
                    state.trip_timer = 0;
                end
            end

        case 'trip'
            state.trip_timer = state.trip_timer + 1;
            % 跳闸后保持, 需要手动复位
    end

    %% 生成输出动作
    action = struct();
    action.alarm_code = alarms;
    action.trip = strcmp(state.status, 'trip');

    switch state.status
        case 'normal'
            action.fuel_cmd = NaN;  % 不干预
            action.CV_cmd = NaN;

        case 'alarm'
            action.fuel_cmd = NaN;  % 仅报警, 不干预控制
            action.CV_cmd = NaN;

        case 'runback'
            % 快速减负荷
            rb_rate = cfg.safety.load_runback_rate;
            action.fuel_cmd = max(0.3, 0.8 - rb_rate * state.runback_timer / 60);
            action.CV_cmd = action.fuel_cmd;

        case 'trip'
            % 主燃料跳闸 (MFT)
            action.fuel_cmd = 0;
            action.CV_cmd = 0;
    end

    state.warnings = alarms;
end
