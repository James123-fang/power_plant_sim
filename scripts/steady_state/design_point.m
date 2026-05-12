function result = design_point(varargin)
%DESIGN_POINT 额定工况稳态计算
%   result = design_point()            默认 300MW
%   result = design_point('600MW')     600MW 超临界
%   result = design_point('gas_cc')    联合循环

    if nargin == 0
        unit_type = '300MW';
    else
        unit_type = varargin{1};
    end

    params = plant_params(unit_type);
    fuel = fuel_params('coal');

    fprintf('\n========== 额定工况计算: %s ==========\n\n', unit_type);

    %% 锅炉热平衡
    Q_fuel = params.boiler.Q_fuel;          % MW
    eta_boiler = params.boiler.eta;
    Q_steam = Q_fuel * eta_boiler;          % 蒸汽吸热 [MW]

    % 主蒸汽参数
    P_steam = params.boiler.P_steam;
    T_steam = params.boiler.T_steam;
    h_steam = steam_table('h', 'PT', P_steam, T_steam);
    s_steam = steam_table('s', 'PT', P_steam, T_steam);

    % 给水参数
    T_fw = params.boiler.T_feedwater;
    h_fw = 4.18 * T_fw;  % 简化

    % 蒸汽流量
    m_steam = Q_steam * 1000 / (h_steam - h_fw);  % kg/s

    fprintf('--- 锅炉 ---\n');
    fprintf('  燃料输入:      %.1f MW\n', Q_fuel);
    fprintf('  锅炉效率:      %.1f%%\n', eta_boiler*100);
    fprintf('  蒸汽吸热:      %.1f MW\n', Q_steam);
    fprintf('  主蒸汽压力:    %.1f MPa\n', P_steam);
    fprintf('  主蒸汽温度:    %.0f °C\n', T_steam);
    fprintf('  主蒸汽焓值:    %.1f kJ/kg\n', h_steam);
    fprintf('  蒸汽流量:      %.1f kg/s (%.0f t/h)\n', m_steam, m_steam*3.6);
    fprintf('  给水温度:      %.0f °C\n', T_fw);

    %% 汽轮机热力计算
    P_reheat = params.boiler.P_reheat;
    T_reheat = params.boiler.T_reheat;
    P_exhaust = params.turbine.P_exhaust;

    % 高压缸
    h_reheat_in = steam_table('h', 'PT', P_reheat, T_reheat);
    W_hp = m_steam * (h_steam - h_reheat_in) * params.turbine.eta_hp / 1000;

    % 中压缸
    h_ip_out = steam_table('h', 'PT', P_exhaust*5, T_reheat*0.85);
    W_ip = m_steam * (h_reheat_in - h_ip_out) * params.turbine.eta_ip / 1000;

    % 低压缸
    h_exhaust = steam_table('h', 'Px', P_exhaust, 0.9);
    W_lp = m_steam * (h_ip_out - h_exhaust) * params.turbine.eta_lp / 1000;

    W_total = W_hp + W_ip + W_lp;

    fprintf('\n--- 汽轮机 ---\n');
    fprintf('  高压缸做功:    %.1f MW\n', W_hp);
    fprintf('  中压缸做功:    %.1f MW\n', W_ip);
    fprintf('  低压缸做功:    %.1f MW\n', W_lp);
    fprintf('  总机械功率:    %.1f MW\n', W_total);
    fprintf('  排汽焓:        %.1f kJ/kg\n', h_exhaust);

    %% 凝汽器热平衡
    Q_cond = m_steam * (h_exhaust - 4.18*35) / 1000;  % 放热 [MW]
    m_cw = Q_cond * 1000 / (4.18 * 12);  % 冷却水量 (温升12°C)

    fprintf('\n--- 凝汽器 ---\n');
    fprintf('  排汽放热:      %.1f MW\n', Q_cond);
    fprintf('  冷却水流量:    %.0f kg/s (%.0f t/h)\n', m_cw, m_cw*3.6);

    %% 发电机
    P_elec = W_total * params.generator.eta;
    P_aux = P_elec * 0.05;  % 厂用电
    P_net = P_elec - P_aux;

    fprintf('\n--- 发电机 ---\n');
    fprintf('  发电效率:      %.1f%%\n', params.generator.eta*100);
    fprintf('  发电功率:      %.1f MW\n', P_elec);
    fprintf('  厂用电:        %.1f MW\n', P_aux);
    fprintf('  净输出功率:    %.1f MW\n', P_net);

    %% 全厂效率
    eta_net = P_net / Q_fuel;
    heat_rate = 3600 / eta_net;  % kJ/kWh

    fprintf('\n--- 全厂性能 ---\n');
    fprintf('  净效率:        %.2f%%\n', eta_net*100);
    fprintf('  热耗率:        %.1f kJ/kWh\n', heat_rate);
    fprintf('  煤耗率:        %.1f g/kWh\n', heat_rate / fuel.LHV);

    %% 输出结构体
    result = struct( ...
        'unit_type', unit_type, ...
        'Q_fuel', Q_fuel, ...
        'eta_boiler', eta_boiler, ...
        'm_steam', m_steam, ...
        'P_steam', P_steam, ...
        'T_steam', T_steam, ...
        'h_steam', h_steam, ...
        'W_hp', W_hp, ...
        'W_ip', W_ip, ...
        'W_lp', W_lp, ...
        'W_total', W_total, ...
        'P_elec', P_elec, ...
        'P_net', P_net, ...
        'eta_net', eta_net, ...
        'heat_rate', heat_rate ...
    );

    fprintf('\n============================================\n\n');
end
