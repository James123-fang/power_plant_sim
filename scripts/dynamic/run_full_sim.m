function results = run_full_sim(varargin)
%RUN_FULL_SIM 全厂集成仿真 (热力+电气+控制)
%   results = run_full_sim()                       默认
%   results = run_full_sim('ctrl_mode','mpc')      MPC控制
%   results = run_full_sim('scenario','load_change')

    p = inputParser;
    addParameter(p, 'unit_type', '300MW');
    addParameter(p, 'scenario', 'load_change');
    addParameter(p, 'ctrl_mode', 'coordinated');
    addParameter(p, 't_stop', 600);
    parse(p, varargin{:});
    opts = p.Results;

    params = plant_params(opts.unit_type);
    cfg = sim_config();
    scenario = define_scenario(opts.scenario);

    %% 初始状态
    x0 = [1.0; 0; params.boiler.T_steam; params.boiler.T_reheat; 800; ...
          1.0; 0; 0; 0; ...
          params.condenser.P; 35; ...
          zeros(9,1); ...
          0; 0; 1.0; 0; 0; ...
          1.0; 0];
    x0(12:14) = params.boiler.T_feedwater * [0.4; 0.6; 0.85];
    x0(15) = params.feedwater.P_deaerator;
    x0(16:19) = [60; 90; 120; 150];

    %% 控制状态
    ctrl_state = [];
    safety_state = [];
    mpc_state = [];

    %% 主循环 (固定步长 RK4)
    dt = 0.5;
    t = 0;
    x = x0;
    Nsteps = round(opts.t_stop / dt);

    log.t = zeros(1, Nsteps);
    log.x = zeros(length(x0), Nsteps);
    log.u = zeros(5, Nsteps);

    fprintf('=== 全厂集成仿真 ===\n');
    fprintf('  机组: %s  控制: %s  场景: %s\n', opts.unit_type, opts.ctrl_mode, opts.scenario);
    tic;

    for k = 1:Nsteps
        y = measure(x, params);
        load_cmd = scenario_cmd(t, scenario);

        ref.load = load_cmd;
        ref.P_steam = params.boiler.P_steam;
        [action, safety_state] = safety_logic(t, y, safety_state, params, cfg);

        if action.trip
            u_boiler = [0; 0; y.m_steam * 0.1; 0];
            u_turbine = 0;
        elseif ~isnan(action.fuel_cmd)
            u_boiler = [action.fuel_cmd; action.fuel_cmd*1.1; action.fuel_cmd*params.boiler.m_steam; 0];
            u_turbine = action.CV_cmd;
        else
            switch lower(opts.ctrl_mode)
                case 'coordinated'
                    [u_boiler, u_turbine, ctrl_state] = coord_controller(t, y, ref, ctrl_state, params, cfg);
                case 'mpc'
                    [u_opt, mpc_state] = mpc_controller(t, y, ref, mpc_state, params, cfg);
                    u_boiler = [u_opt(1); u_opt(1)*1.1; u_opt(1)*params.boiler.m_steam; 0];
                    u_turbine = u_opt(2);
                otherwise
                    u_boiler = [load_cmd; load_cmd*1.1; load_cmd*params.boiler.m_steam; 0];
                    u_turbine = load_cmd;
            end
        end

        u = build_u(u_boiler, u_turbine, y, params);

        % RK4 积分一步 (比 ode23t 快, 输入已是分段常数)
        k1 = full_ode(t, x, u, params);
        k2 = full_ode(t+dt/2, x+dt/2*k1, u, params);
        k3 = full_ode(t+dt/2, x+dt/2*k2, u, params);
        k4 = full_ode(t+dt, x+dt*k3, u, params);
        x = x + dt/6*(k1 + 2*k2 + 2*k3 + k4);

        log.t(k) = t;
        log.x(:,k) = x;
        log.u(:,k) = [u_boiler; u_turbine];
        t = t + dt;
    end

    fprintf('  完成: %d 步, %.2f 秒\n', Nsteps, toc);

    %% 整理
    results.t = log.t';
    results.x = log.x';
    results.u = log.u';
    results.params = params;
    results.scenario = opts.scenario;
    results.ctrl_mode = opts.ctrl_mode;
    results.boiler.P = log.x(1,:) * params.boiler.P_drum;
    results.boiler.Tsh = log.x(3,:);
    results.turbine.Pmech = log.x(7,:) + log.x(8,:) + log.x(9,:);
    results.turbine.N = log.x(6,:);
    results.turbine.Php = log.x(7,:);
    results.turbine.Pip = log.x(8,:);
    results.turbine.Plp = log.x(9,:);
    results.condenser.P = log.x(10,:);
    results.condenser.T = log.x(11,:);

    plot_full_results(results);
end

function y = measure(x, params)
    y.P_steam = x(1) * params.boiler.P_drum;
    y.T_steam = x(3);
    y.L_drum = x(2);
    y.P_mech = x(7) + x(8) + x(9);
    y.N = x(6);
    y.V_t = 1.0;
    y.m_steam = params.boiler.m_steam * x(1);
end

function u = build_u(u_boiler, u_turbine, y, params)
    u.boiler = u_boiler;
    u.turbine = [y.P_steam; y.T_steam; y.m_steam; params.boiler.T_reheat; u_turbine; y.P_mech; params.condenser.P];
    u.condenser = [y.m_steam*0.7; 2200; params.condenser.T_cw_in; 5000];
    u.feedwater = [y.m_steam; 35; 5;3;1.5;0.8;0.4;0.2;0.1;0.05; 380;320;270;200;150;120;90;60; params.boiler.T_feedwater];
end

function dxdt = full_ode(t, x, u, params)
    xb = x(1:5); xt = x(6:9); xc = x(10:11); xf = x(12:20); xg = x(21:25); xe = x(26:27);
    db = boiler_dynamics(t, xb, u.boiler, params);
    dt_ = turbine_dynamics(t, xt, u.turbine, params);
    [dc, ~] = condenser_model(t, xc, u.condenser, params);
    [df, ~] = feedwater_system(t, xf, u.feedwater, params);
    [dg, ~] = generator_model(t, xg, [1.0; u.boiler(1); 1.0; 1.0], params);
    [de, ~] = excitation_system(t, xe, [1.05; 1.0; 0], params);
    dxdt = [db; dt_; dc; df; dg; de];
    dxdt = max(-100, min(100, dxdt));
end

function plot_full_results(r)
    figure('Name',['全厂仿真-',r.ctrl_mode,'-',r.scenario],'Position',[30 30 1400 800]);
    subplot(2,4,1); plot(r.t,r.boiler.P,'r','LineWidth',1.5);
    xlabel('s'); ylabel('MPa'); title('主蒸汽压力'); grid on;
    subplot(2,4,2); plot(r.t,r.boiler.Tsh,'r','LineWidth',1.5);
    xlabel('s'); ylabel('\circC'); title('过热汽温'); grid on;
    subplot(2,4,3); plot(r.t,r.turbine.Pmech,'b','LineWidth',1.5);
    xlabel('s'); ylabel('MW'); title('汽机功率'); grid on;
    subplot(2,4,4); plot(r.t,r.turbine.N*3000,'g','LineWidth',1.5);
    xlabel('s'); ylabel('rpm'); title('转速'); grid on;
    subplot(2,4,5); plot(r.t,r.u(:,1),'r','LineWidth',1.5);
    xlabel('s'); ylabel('pu'); title('燃料指令'); grid on;
    subplot(2,4,6); plot(r.t,r.u(:,5),'b','LineWidth',1.5);
    xlabel('s'); ylabel('pu'); title('阀位指令'); grid on;
    subplot(2,4,7); plot(r.t,r.turbine.Pmech,'b','LineWidth',1.5);
    xlabel('s'); ylabel('MW'); title('电磁功率'); grid on;
    sgtitle(sprintf('全厂仿真 [%s/%s]',r.ctrl_mode,r.scenario),'FontSize',14);
end
