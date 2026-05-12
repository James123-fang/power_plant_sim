function result = efficiency_map(varargin)
%EFFICIENCY_MAP 机组效率MAP图与变工况曲线
%   result = efficiency_map()           默认
%   result = efficiency_map('plot',true) 显示图形

    p = inputParser;
    addParameter(p, 'unit_type', '300MW');
    addParameter(p, 'do_plot', true);
    parse(p, varargin{:});
    opts = p.Results;

    params = plant_params(opts.unit_type);
    fuel = fuel_params('coal');

    %% 负荷范围
    loads = 0.30:0.05:1.00;
    n = length(loads);

    % 预分配
    eta_net = zeros(1,n);
    eta_boiler = zeros(1,n);
    heat_rate = zeros(1,n);
    coal_rate = zeros(1,n);
    P_net = zeros(1,n);
    T_sh = zeros(1,n);
    m_steam = zeros(1,n);

    %% 额定工况
    dp = design_point(opts.unit_type);

    for i = 1:n
        LF = loads(i);

        % 锅炉效率随负荷变化 (典型曲线)
        eta_b = params.boiler.eta * (0.92 + 0.08 * LF);

        % 蒸汽参数随负荷变化 (滑压运行)
        if LF >= 0.6
            P_steam = params.boiler.P_steam * (0.6 + 0.4*LF);
            T_steam = params.boiler.T_steam;
        else
            P_steam = params.boiler.P_steam * 0.6 * (LF/0.6);
            T_steam = params.boiler.T_steam - 20*(1 - LF/0.6);
        end

        % 燃料量
        Q_fuel = dp.Q_fuel * LF;
        Q_steam = Q_fuel * eta_b;

        % 蒸汽流量
        h_steam = steam_table('h', 'PT', P_steam, T_steam);
        h_fw = 4.18 * params.boiler.T_feedwater;
        m_s = Q_steam * 1000 / max((h_steam - h_fw), 500);

        % 蒸汽循环效率 (Rankine循环, 考虑部分负荷)
        % 额定工况 ~42%, 低负荷时下降
        eta_rankine = 0.42 * (0.85 + 0.15 * LF);

        % 汽机做功 = 蒸汽吸热 × 循环效率
        W_mech = Q_steam * eta_rankine;
        P_e = W_mech * params.generator.eta;
        P_aux_ratio = 0.04 + 0.03*(1-LF);  % 厂用电率 4~7%
        P_n = P_e * (1 - P_aux_ratio);

        % 记录
        eta_net(i) = P_n / max(Q_fuel, 0.01);
        eta_boiler(i) = eta_b;
        heat_rate(i) = 3600 / max(eta_net(i), 0.01);
        coal_rate(i) = heat_rate(i) / (fuel.LHV * 1000) * 1000;  % g/kWh
        P_net(i) = P_n;
        T_sh(i) = T_steam;
        m_steam(i) = m_s;
    end

    %% 输出
    result = struct('loads', loads, 'eta_net', eta_net, 'eta_boiler', eta_boiler, ...
                    'heat_rate', heat_rate, 'coal_rate', coal_rate, ...
                    'P_net', P_net, 'T_sh', T_sh, 'm_steam', m_steam);

    %% 绘图
    if opts.do_plot
        figure('Name', '效率MAP图', 'Position', [100 100 1200 700]);

        subplot(2,2,1);
        plot(loads*100, eta_net*100, 'b-o', loads*100, eta_boiler*100, 'r-s', 'LineWidth',1.5);
        xlabel('负荷率 (%)'); ylabel('效率 (%)');
        title('效率曲线'); legend('净效率','锅炉效率','Location','southeast'); grid on;

        subplot(2,2,2);
        plot(loads*100, heat_rate, 'b-o', 'LineWidth',1.5);
        xlabel('负荷率 (%)'); ylabel('kJ/kWh');
        title('热耗率'); grid on;

        subplot(2,2,3);
        plot(loads*100, coal_rate, 'r-o', 'LineWidth',1.5);
        xlabel('负荷率 (%)'); ylabel('g/kWh');
        title('供电煤耗'); grid on;

        subplot(2,2,4);
        plot(loads*100, P_net, 'b-o', loads*100, m_steam, 'r-s', 'LineWidth',1.5);
        xlabel('负荷率 (%)'); ylabel('MW / kg/s');
        title('出力与蒸汽流量'); legend('净功率','蒸汽流量','Location','northwest'); grid on;

        sgtitle(sprintf('%s 变工况性能曲线', opts.unit_type), 'FontSize',14);
    end

    %% 打印表格
    fprintf('\n--- 变工况性能汇总 ---\n');
    fprintf('负荷(%%)  净功率(MW)  净效率(%%)  热耗率(kJ/kWh)  煤耗(g/kWh)\n');
    for i = 1:2:n  % 每隔5%打印
        fprintf('%3.0f%%    %6.1f     %5.2f      %7.1f        %6.2f\n', ...
            loads(i)*100, P_net(i), eta_net(i)*100, heat_rate(i), coal_rate(i));
    end
    fprintf('\n');
end
