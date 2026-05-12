function results = run_thermal_sim(varargin)
%RUN_THERMAL_SIM 运行热力系统时域仿真
%   results = run_thermal_sim()                    默认负荷阶跃
%   results = run_thermal_sim('scenario','startup') 启动过程
%   results = run_thermal_sim('scenario','fault')   故障仿真

    p = inputParser;
    addParameter(p, 'unit_type', '300MW');
    addParameter(p, 'scenario', 'load_change');
    addParameter(p, 't_stop', 600);
    parse(p, varargin{:});
    opts = p.Results;

    params = plant_params(opts.unit_type);
    scenario = define_scenario(opts.scenario);

    %% 初始状态
    x0 = [1.0; 0; params.boiler.T_steam; params.boiler.T_reheat; 800; ...
          1.0; 0; 0; 0; ...
          params.condenser.P; 35; ...
          zeros(9,1)];
    x0(12:14) = params.boiler.T_feedwater * [0.4; 0.6; 0.85];
    x0(15) = params.feedwater.P_deaerator;
    x0(16:19) = [60; 90; 120; 150];

    %% 求解
    fprintf('=== 热力系统仿真 ===\n');
    fprintf('  机组: %s  场景: %s  时长: %.0fs\n', opts.unit_type, opts.scenario, opts.t_stop);
    tic;
    [t, x] = ode15s(@(t,x) thermal_ode(t, x, params, scenario), ...
                     [0 opts.t_stop], x0, odeset('MaxStep',2,'RelTol',1e-3,'AbsTol',1e-4));
    fprintf('  完成: %d 步, %.2f 秒\n', length(t), toc);

    %% 汇总
    results = struct('t',t, 'x',x, 'params',params, 'scenario',opts.scenario, ...
        'boiler', struct('P',x(:,1)*params.boiler.P_drum, 'L',x(:,2), ...
                         'Tsh',x(:,3), 'Trh',x(:,4), 'Tfg',x(:,5)), ...
        'turbine', struct('N',x(:,6), 'Php',x(:,7), 'Pip',x(:,8), ...
                          'Plp',x(:,9), 'Pmech',x(:,7)+x(:,8)+x(:,9)), ...
        'condenser', struct('P',x(:,10), 'T',x(:,11)), ...
        'feedwater', struct('Tfw',x(:,14)));

    plot_thermal_results(results);
end

function dxdt = thermal_ode(t, x, P, sc)
    xb = x(1:5); xt = x(6:9); xc = x(10:11); xf = x(12:20);
    L = scenario_cmd(t, sc);
    u = pack_inputs(L, xb, P);
    db = boiler_dynamics(t, xb, u.boiler, P);
    dt_ = turbine_dynamics(t, xt, u.turbine, P);
    [dc, ~] = condenser_model(t, xc, u.condenser, P);
    [df, ~] = feedwater_system(t, xf, u.feedwater, P);
    dxdt = [db; dt_; dc; df];
    dxdt = max(-100, min(100, dxdt));
end

function plot_thermal_results(r)
    figure('Name',['热力仿真-',r.scenario],'Position',[50 50 1200 700]);
    subplot(2,3,1); plot(r.t,r.boiler.P,'r','LineWidth',1.5);
    xlabel('t(s)'); ylabel('MPa'); title('主蒸汽压力'); grid on;
    subplot(2,3,2); plot(r.t,r.boiler.Tsh,'r','LineWidth',1.5);
    xlabel('t(s)'); ylabel('\circC'); title('过热汽温'); grid on;
    subplot(2,3,3); plot(r.t,r.boiler.L,'b','LineWidth',1.5);
    xlabel('t(s)'); ylabel('m'); title('汽包水位'); grid on;
    subplot(2,3,4); plot(r.t,r.turbine.Pmech,'b','LineWidth',1.5);
    xlabel('t(s)'); ylabel('MW'); title('汽机功率'); grid on;
    subplot(2,3,5); plot(r.t,r.turbine.N*3000,'g','LineWidth',1.5);
    xlabel('t(s)'); ylabel('rpm'); title('转速'); grid on;
    subplot(2,3,6); plot(r.t,r.condenser.P*1000,'b','LineWidth',1.5);
    xlabel('t(s)'); ylabel('kPa'); title('凝汽器压力'); grid on;
    sgtitle(['热力系统: ',r.scenario],'FontSize',14);
end
