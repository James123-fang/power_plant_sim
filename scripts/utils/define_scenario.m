function sc = define_scenario(name)
%DEFINE_SCENARIO 仿真场景定义 (共享函数)
%   sc = define_scenario('load_change')
%   sc = define_scenario('startup')

    sc.name = name;
    switch lower(name)
        case 'load_change'
            sc.t_step = 60;
            sc.before = 0.8;
            sc.after = 1.0;
            sc.rate = 0.05;
        case 'startup'
            sc.t_ignite = 30;
            sc.t_warmup = 120;
            sc.t_sync = 300;
        case 'shutdown'
            sc.t_ramp = 30;
            sc.t_trip = 180;
            sc.rate = -0.05;
        case 'fault'
            sc.t_fault = 60;
            sc.dur = 5;
            sc.type = 'feedwater_loss';
        otherwise
            error('未知场景: %s。可选: load_change, startup, shutdown, fault', name);
    end
end
