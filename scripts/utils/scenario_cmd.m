function load_cmd = scenario_cmd(t, sc)
%SCENARIO_CMD 根据场景生成负荷指令 (共享函数)
%   load_cmd = scenario_cmd(t, sc)

    switch lower(sc.name)
        case 'load_change'
            if t < sc.t_step
                load_cmd = sc.before;
            else
                load_cmd = sc.before + min((t - sc.t_step) * sc.rate, sc.after - sc.before);
            end
        case 'startup'
            if t < sc.t_ignite
                load_cmd = 0;
            elseif t < sc.t_ignite + sc.t_warmup
                load_cmd = (t - sc.t_ignite) / sc.t_warmup * 0.3;
            else
                load_cmd = 0.5;
            end
        case 'shutdown'
            if t < sc.t_ramp
                load_cmd = 1.0;
            elseif t < sc.t_trip
                load_cmd = max(0, 1 + (t - sc.t_ramp) * sc.rate);
            else
                load_cmd = 0;
            end
        case 'fault'
            if t >= sc.t_fault && t < sc.t_fault + sc.dur
                load_cmd = 0.8;  % 故障期间维持
            else
                load_cmd = 0.8;
            end
        otherwise
            load_cmd = 0.8;
    end
    load_cmd = max(0, min(1, load_cmd));
end
