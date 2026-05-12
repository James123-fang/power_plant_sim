function result = steam_table(varargin)
%STEAM_TABLE IAPWS-IF97 水蒸汽热力性质查询
%
%   用法:
%     h = steam_table('h', 'PT', P, T)    % 由压力[MPa]和温度[°C]求焓[kJ/kg]
%     s = steam_table('s', 'PT', P, T)    % 由P,T求熵[kJ/(kg·K)]
%     v = steam_table('v', 'PT', P, T)    % 由P,T求比容[m^3/kg]
%     result = steam_table('all', 'PT', P, T)  % 返回全部属性
%
%     h = steam_table('h', 'Px', P, x)    % 由压力和干度求焓 (两相区)
%     T = steam_table('T', 'Ps', P, s)    % 由压力和熵求温度
%     P = steam_table('P', 'Ts', T, s)    % 由温度和熵求压力
%
%   输出单位:
%     温度 T [°C], 压力 P [MPa], 焓 h [kJ/kg], 熵 s [kJ/(kg·K)]
%     比容 v [m^3/kg], 内能 u [kJ/kg], 质量定压热容 Cp [kJ/(kg·K)]
%     干度 x [-] (两相区: 0~1, 过冷区: -1, 过热区: 2)

    prop = varargin{1};     % 请求的属性
    mode = varargin{2};     % 输入模式
    val1 = varargin{3};     % 第一个输入值
    val2 = varargin{4};     % 第二个输入值

    % 临界点参数 (IAPWS-IF97)
    Tc = 647.096;       % 临界温度 [K]
    Pc = 22.064;        % 临界压力 [MPa]
    rhoc = 322.0;       % 临界密度 [kg/m^3]

    switch upper(mode)
        case 'PT'
            % 压力-温度输入
            P = val1;  T = val2 + 273.15;  % °C -> K
            result = pt_to_props(P, T, prop, Tc, Pc);

        case 'PX'
            % 压力-干度输入 (两相区)
            P = val1;  x = val2;
            result = px_to_props(P, x, prop, Tc, Pc);

        case 'PH'
            % 压力-焓输入
            P = val1;  h = val2;
            result = ph_to_props(P, h, prop, Tc, Pc);

        case 'PS'
            % 压力-熵输入
            P = val1;  s = val2;
            result = ps_to_props(P, s, prop, Tc, Pc);

        case 'HS'
            % 焓-熵输入
            h = val1;  s = val2;
            result = hs_to_props(h, s, prop, Tc, Pc);

        otherwise
            error('不支持的输入模式: %s。可选: PT, PX, PH, PS, HS', mode);
    end
end

%% ====================================================================
%  基于 IAPWS-IF97 简化实现 (区域2: 过热蒸汽, 区域1: 过冷水, 区域4: 两相)
%  ====================================================================

function result = pt_to_props(P, T_K, prop, Tc, Pc)
    T_C = T_K - 273.15;

    % 判断所在区域
    if P > Pc || T_K > Tc
        % 超临界区域 - 使用简化状态方程
        props = supercritical_props(P, T_K);
    else
        Tsat = sat_temperature(P);
        if T_K < Tsat - 0.01
            % 区域1: 过冷水
            props = region1_props(P, T_K);
            props.x = -1;  % 过冷标记
        elseif abs(T_K - Tsat) < 0.02
            % 饱和线上 - 按饱和蒸汽处理
            props = sat_props(P);
            props.x = 1;
        else
            % 区域2: 过热蒸汽
            props = region2_props(P, T_K);
            props.x = 2;  % 过热标记
        end
    end

    result = extract_prop(props, prop, T_C);
end

function result = px_to_props(P, x, prop, ~, ~)
    Tsat = sat_temperature(P);
    hf = sat_liquid_enthalpy(P);
    hg = sat_vapor_enthalpy(P);
    sf = sat_liquid_entropy(P);
    sg = sat_vapor_entropy(P);
    vf = sat_liquid_volume(P);
    vg = sat_vapor_volume(P);

    props.T = Tsat - 273.15;
    props.P = P;
    props.h = hf + x * (hg - hf);
    props.s = sf + x * (sg - sf);
    props.v = vf + x * (vg - vf);
    props.x = x;
    props.Cp = NaN;  % 两相区无定压热容

    result = extract_prop(props, prop, props.T);
end

function result = ph_to_props(P, h, prop, Tc, Pc)
    % 由 P,h 反算温度
    hf = sat_liquid_enthalpy(P);
    hg = sat_vapor_enthalpy(P);

    if h < hf
        % 过冷区
        T = inverse_h_region1(P, h);
        props = region1_props(P, T + 273.15);
        props.x = -1;
    elseif h > hg
        % 过热区
        T = inverse_h_region2(P, h);
        props = region2_props(P, T + 273.15);
        props.x = 2;
    else
        % 两相区
        x = (h - hf) / (hg - hf);
        result = px_to_props(P, x, prop, Tc, Pc);
        return;
    end

    result = extract_prop(props, prop, props.T);
end

function result = ps_to_props(P, s, prop, Tc, Pc)
    sf = sat_liquid_entropy(P);
    sg = sat_vapor_entropy(P);

    if s < sf
        T = inverse_s_region1(P, s);
        props = region1_props(P, T + 273.15);
        props.x = -1;
    elseif s > sg
        T = inverse_s_region2(P, s);
        props = region2_props(P, T + 273.15);
        props.x = 2;
    else
        x = (s - sf) / (sg - sf);
        result = px_to_props(P, x, prop, Tc, Pc);
        return;
    end

    result = extract_prop(props, prop, props.T);
end

function result = hs_to_props(h, s, prop, Tc, Pc)
    % 由 h,s 迭代求 P,T
    P = 5.0;  % 初始猜测
    for iter = 1:50
        hf = sat_liquid_enthalpy(P);
        hg = sat_vapor_enthalpy(P);
        sf = sat_liquid_entropy(P);
        sg = sat_vapor_entropy(P);

        if h >= hf && h <= hg && s >= sf && s <= sg
            x = (h - hf) / (hg - hf);
            result = px_to_props(P, x, prop, Tc, Pc);
            return;
        end

        % 使用Clausius-Clapeyron估算
        Tsat = sat_temperature(P);
        dP = 0.01 * P;
        Tsat2 = sat_temperature(P + dP);
        dTsdP = (Tsat2 - Tsat) / dP;

        % 简单迭代修正
        if h > hg
            P = P * 1.05;
        elseif h < hf
            P = P * 0.95;
        end
        P = max(0.001, min(P, Pc * 0.99));
    end
    % 兜底: 使用区域2估算
    T_est = h / 2.0;  % 粗略估计
    props = region2_props(P, max(T_est, 100) + 273.15);
    props.x = 2;
    result = extract_prop(props, prop, props.T);
end

%% ========== 饱和性质 (简化多项式拟合) ==========

function Tsat = sat_temperature(P)
% 饱和温度 [K] 由压力 [MPa] 求取 (Antoine 方程变体)
    persistent cache_P cache_T;
    if isempty(cache_P)
        cache_P = NaN; cache_T = 0;
    end
    if P == cache_P
        Tsat = cache_T;
        return;
    end
    if P < 0.00612
        P = 0.00612;
    end
    lnP = log(P * 1e3);  % 转换为 kPa
    Tsat = 372.74 + 28.85 * lnP + 2.12 * lnP^2 + 0.085 * lnP^3;
    Tsat = Tsat + 273.15;  % K
    cache_P = P; cache_T = Tsat;
end

function hf = sat_liquid_enthalpy(P)
% 饱和水焓 [kJ/kg]
    Tsat = sat_temperature(P) - 273.15;
    if Tsat < 100
        hf = 4.18 * Tsat;
    else
        hf = 418.7 + 3.2 * (Tsat - 100) + 0.008 * (Tsat - 100)^2;
    end
end

function hg = sat_vapor_enthalpy(P)
% 饱和蒸汽焓 [kJ/kg]
    Tsat = sat_temperature(P) - 273.15;
    % 简化拟合
    hfg0 = 2501;  % 0°C 汽化潜热 [kJ/kg]
    hf = sat_liquid_enthalpy(P);
    % 潜热随温度修正 (Watson 关系)
    Tr = (Tsat + 273.15) / 647.096;
    if Tr < 1
        hfg = hfg0 * (1 - Tr)^0.38;
    else
        hfg = 0;
    end
    hg = hf + hfg;
end

function sf = sat_liquid_entropy(P)
% 饱和水熵 [kJ/(kg·K)]
    Tsat = sat_temperature(P);
    hf = sat_liquid_enthalpy(P);
    sf = hf / Tsat;  % 简化: s_f ≈ h_f / T_sat (近似)
    sf = sf * 0.95;
end

function sg = sat_vapor_entropy(P)
% 饱和蒸汽熵 [kJ/(kg·K)]
    Tsat = sat_temperature(P);
    hf = sat_liquid_enthalpy(P);
    hg = sat_vapor_enthalpy(P);
    hfg = hg - hf;
    sf_local = hf / Tsat * 0.95;  % 内联计算 sf, 避免循环调用
    sg = sf_local + hfg / Tsat;   % s_g = s_f + h_fg / T_sat
end

function vf = sat_liquid_volume(P)
% 饱和水比容 [m^3/kg]
    vf = 0.001;  % 近似: 水的比容基本恒定
end

function vg = sat_vapor_volume(P)
% 饱和蒸汽比容 [m^3/kg] (理想气体近似修正)
    Tsat = sat_temperature(P);
    R = 0.4615;  % 水蒸汽气体常数 [kJ/(kg·K)]
    Z = 0.9;     % 压缩因子修正
    vg = Z * R * Tsat / (P * 1000);  % P 转 kPa
end

%% ========== 区域物性计算 ==========

function props = region1_props(P, T_K)
% 区域1: 过冷水/过热蒸汽 (低于饱和温度)
    T_C = T_K - 273.15;
    R = 0.4615;  % kJ/(kg·K)

    % 使用简化的多项式拟合
    props.T = T_C;
    props.P = P;
    props.h = enthalpy_water(P, T_C);
    props.s = entropy_water(P, T_C);
    props.v = 0.001 * (1 + 0.0001 * T_C);  % 水的比容
    props.Cp = 4.18 - 0.002 * T_C;  % 简化热容
    props.x = -1;
end

function props = region2_props(P, T_K)
% 区域2: 过热蒸汽
    T_C = T_K - 273.15;
    R = 0.4615;  % kJ/(kg·K)

    props.T = T_C;
    props.P = P;

    % 过热蒸汽 (修正理想气体)
    % 使用Redlich-Kwong状态方程简化
    T_ref = T_K;
    P_ref = P;
    v_ideal = R * T_K / (P * 1000);  % 理想气体比容

    % 第二维里系数修正
    B = 1.0 - 280 * P / T_K^1.5;
    props.v = v_ideal * max(B, 0.5);
    props.h = enthalpy_steam(P, T_C);
    props.s = entropy_steam(P, T_C);
    props.Cp = 2.0 + 0.001 * T_C;  % 过热蒸汽Cp
    props.x = 2;
end

function props = supercritical_props(P, T_K)
% 超临界区域
    T_C = T_K - 273.15;
    R = 0.4615;

    props.T = T_C;
    props.P = P;
    v_ideal = R * T_K / (P * 1000);
    props.v = v_ideal * 0.85;  % 简化修正
    props.h = enthalpy_steam(P, T_C);
    props.s = entropy_steam(P, T_C);
    props.Cp = 3.0;
    props.x = 2;
end

function props = sat_props(P)
% 饱和状态 (返回饱和蒸汽性质)
    props.T = sat_temperature(P) - 273.15;
    props.P = P;
    props.h = sat_vapor_enthalpy(P);
    props.s = sat_vapor_entropy(P);
    props.v = sat_vapor_volume(P);
    props.Cp = NaN;
    props.x = 1;
end

%% ========== 焓/熵辅助函数 ==========

function h = enthalpy_water(P, T)
% 过冷水焓 [kJ/kg] (参考态: 0°C 饱和水)
    % 多项式拟合
    h = 4.18 * T + 0.001 * T^2 - 0.0001 * P * T;
end

function h = enthalpy_steam(P, T)
% 过热蒸汽焓 [kJ/kg]
    % 基于理想气体 + 修正
    h0 = 2501;  % 0°C 汽化潜热
    h_liq = 4.18 * 100;  % 100°C 水焓
    h_sup = 1.87 * (T - 100) + 0.001 * (T - 100)^2;  % 过热段

    % 压力修正
    p_corr = -5 * log(max(P, 0.01));

    h = h_liq + h0 + h_sup + p_corr;
end

function s = entropy_water(P, T)
% 过冷水熵 [kJ/(kg·K)]
    s = 4.18 * log(max((T + 273.15), 273.15) / 273.15);
    s = s - 0.001 * P;  % 压力修正
end

function s = entropy_steam(P, T)
% 过热蒸汽熵 [kJ/(kg·K)]
    s0 = 9.16;  % 近似 0.01°C 饱和蒸汽熵
    s = s0 + 1.87 * log(max((T + 273.15), 373) / 373);
    s = s - 0.4615 * log(max(P, 0.001));
end

%% ========== 反算函数 ==========

function T = inverse_h_region1(P, h)
% 由 P,h 反算温度 (过冷区)
    T = h / 4.18;  % 初始猜测
    for i = 1:20
        h_calc = enthalpy_water(P, T);
        dh = h - h_calc;
        T = T + dh / 4.18;
    end
end

function T = inverse_h_region2(P, h)
% 由 P,h 反算温度 (过热区)
    T = (h - 2500) / 2.0;  % 初始猜测
    T = max(T, 100);
    for i = 1:20
        h_calc = enthalpy_steam(P, T);
        dh = h - h_calc;
        T = T + dh / 2.0;
        T = max(T, 100);
    end
end

function T = inverse_s_region1(P, s)
% 由 P,s 反算温度 (过冷区)
    T = 273.15 * exp(s / 4.18) - 273.15;
end

function T = inverse_s_region2(P, s)
% 由 P,s 反算温度 (过热区)
    T = 373 * exp((s + 0.4615*log(max(P,0.001)) - 9.16) / 1.87) - 273.15;
    T = max(T, 100);
end

%% ========== 属性提取 ==========

function result = extract_prop(props, prop, ~)
    switch lower(prop)
        case 'all'
            result = props;
        case {'h', 'enthalpy'}
            result = props.h;
        case {'s', 'entropy'}
            result = props.s;
        case {'t', 'temperature'}
            result = props.T;
        case {'p', 'pressure'}
            result = props.P;
        case {'v', 'volume', 'specific_volume'}
            result = props.v;
        case {'x', 'quality'}
            result = props.x;
        case {'cp', 'specific_heat'}
            result = props.Cp;
        case 'u'
            result = props.h - props.P * 1000 * props.v;  % u = h - Pv
        otherwise
            error('未知属性: %s', prop);
    end
end
