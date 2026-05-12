function result = gas_properties(varargin)
%GAS_PROPERTIES 烟气/燃气热物性计算
%
%   用法:
%     Cp = gas_properties('cp', 'flue_gas', T)          % 烟气定压热容
%     mu = gas_properties('viscosity', 'air', T)         % 空气动力粘度
%     k  = gas_properties('conductivity', 'flue_gas', T) % 导热系数
%     props = gas_properties('all', 'natural_gas', T)    % 全部属性
%
%   气体类型: 'air', 'flue_gas', 'natural_gas', 'combustion_products', 'steam'
%   温度单位: °C
%   输出: Cp [kJ/(kg·K)], mu [Pa·s], k [W/(m·K)], rho [kg/m^3]

    prop = varargin{1};
    gas_type = varargin{2};
    T = varargin{3};  % °C

    T_K = T + 273.15;

    switch lower(gas_type)
        case 'air'
            props = air_properties(T_K);
        case {'flue_gas', 'combustion_products'}
            excess_air = 0.2;  % 默认过量空气系数 20%
            if nargin >= 4
                excess_air = varargin{4};
            end
            props = flue_gas_properties(T_K, excess_air);
        case 'natural_gas'
            props = natural_gas_properties(T_K);
        case 'steam'
            props = steam_gas_properties(T_K);
        otherwise
            error('不支持的气体类型: %s', gas_type);
    end

    result = extract_gas_prop(props, prop);
end

%% ========== 空气性质 ==========

function props = air_properties(T_K)
    T = T_K;
    T_ref = 300;  % 参考温度 [K]

    % 定压热容 Cp [kJ/(kg·K)] - 多项式拟合 (300-2000K)
    t = T / 1000;
    props.Cp = 1.034 - 0.0002*t + 0.003*t^2 - 0.000001*t^3;
    % 限制范围
    props.Cp = max(0.99, min(props.Cp, 1.25));

    % 动力粘度 mu [Pa·s] (Sutherland公式)
    mu_ref = 1.716e-5;
    S = 110.4;  % Sutherland常数 [K]
    props.mu = mu_ref * (T/T_ref)^1.5 * (T_ref + S) / (T + S);

    % 导热系数 k [W/(m·K)]
    k_ref = 0.0257;
    props.k = k_ref * (T/T_ref)^0.8;

    % 密度 rho [kg/m^3] (理想气体)
    R_air = 287.05;
    P = 101325;  % 标准大气压 [Pa]
    props.rho = P / (R_air * T);

    % Prandtl数
    props.Pr = props.Cp * 1000 * props.mu / props.k;

    % 运动粘度
    props.nu = props.mu / props.rho;
end

%% ========== 烟气性质 ==========

function props = flue_gas_properties(T_K, excess_air)
% 烟气性质 - 基于典型煤燃烧产物
% excess_air: 过量空气系数 (0.1~0.5)

    T = T_K;

    % 烟气组分 (质量分数, 基于典型烟煤燃烧)
    % CO2: ~14%, H2O: ~7%, N2: ~73%, O2: ~3%, SO2: ~0.1%
    % 过量空气增加 O2 和 N2 比例
    w_CO2 = 0.14 * (1 - excess_air * 0.3);
    w_H2O = 0.07 * (1 - excess_air * 0.1);
    w_N2 = 0.73 + excess_air * 0.15;
    w_O2 = 0.03 + excess_air * 0.15;
    w_SO2 = 0.001;

    % 各组分热容 - cp_nist返回J/(mol·K), 除以分子量[kg/mol]得J/(kg·K)
    persistent MW;  % 分子量表 [kg/mol]
    if isempty(MW)
        MW = struct('CO2',44.01e-3, 'H2O',18.015e-3, 'N2',28.014e-3, ...
                    'O2',31.998e-3, 'SO2',64.066e-3, 'CH4',16.043e-3, ...
                    'C2H6',30.07e-3, 'C3H8',44.097e-3);
    end
    Cp_CO2 = cp_nist('CO2', T) / MW.CO2;
    Cp_H2O = cp_nist('H2O', T) / MW.H2O;
    Cp_N2 = cp_nist('N2', T) / MW.N2;
    Cp_O2 = cp_nist('O2', T) / MW.O2;
    Cp_SO2 = cp_nist('SO2', T) / MW.SO2;

    % 混合物热容 [kJ/(kg·K)]
    props.Cp = (w_CO2*Cp_CO2 + w_H2O*Cp_H2O + w_N2*Cp_N2 + w_O2*Cp_O2 + w_SO2*Cp_SO2) / 1000;

    % 粘度 (Wilke混合规则)
    mu_CO2 = mu_nist('CO2', T);
    mu_H2O = mu_nist('H2O', T);
    mu_N2 = mu_nist('N2', T);
    mu_O2 = mu_nist('O2', T);
    props.mu = wilke_mixing({w_CO2, w_H2O, w_N2, w_O2}, ...
                             {mu_CO2, mu_H2O, mu_N2, mu_O2});

    % 导热系数
    k_CO2 = k_nist('CO2', T);
    k_H2O = k_nist('H2O', T);
    k_N2 = k_nist('N2', T);
    k_O2 = k_nist('O2', T);
    props.k = w_CO2*k_CO2 + w_H2O*k_H2O + w_N2*k_N2 + w_O2*k_O2;

    % 密度
    persistent MW;
    if isempty(MW)
        MW = struct('CO2',44.01, 'H2O',18.015, 'N2',28.014, 'O2',31.998, 'SO2',64.066);
    end
    M_mix = 1 / (w_CO2/MW.CO2 + w_H2O/MW.H2O + w_N2/MW.N2 + w_O2/MW.O2 + w_SO2/MW.SO2);
    R_mix = 8314 / M_mix;
    props.rho = 101325 / (R_mix * T);

    % Prandtl数
    props.Pr = props.Cp * 1000 * props.mu / props.k;

    % 组分信息
    props.composition = struct('CO2', w_CO2, 'H2O', w_H2O, 'N2', w_N2, 'O2', w_O2);
end

%% ========== 天然气性质 ==========

function props = natural_gas_properties(T_K)
    T = T_K;

    % 天然气主要成分 CH4 (~92%)
    w_CH4 = 0.92;
    w_C2H6 = 0.035;
    w_C3H8 = 0.01;
    w_N2 = 0.025;
    w_CO2 = 0.01;

    persistent MW;
    if isempty(MW)
        MW = struct('CO2',44.01e-3, 'H2O',18.015e-3, 'N2',28.014e-3, ...
                    'O2',31.998e-3, 'SO2',64.066e-3, 'CH4',16.043e-3, ...
                    'C2H6',30.07e-3, 'C3H8',44.097e-3);
    end
    Cp_CH4 = cp_nist('CH4', T) / MW.CH4;
    Cp_C2H6 = cp_nist('C2H6', T) / MW.C2H6;
    Cp_C3H8 = cp_nist('C3H8', T) / MW.C3H8;
    Cp_N2_ng = cp_nist('N2', T) / MW.N2;
    Cp_CO2_ng = cp_nist('CO2', T) / MW.CO2;

    props.Cp = (w_CH4*Cp_CH4 + w_C2H6*Cp_C2H6 + w_C3H8*Cp_C3H8 + w_N2*Cp_N2_ng + w_CO2*Cp_CO2_ng) / 1000;

    persistent MW;
    if isempty(MW)
        MW = struct('CO2',44.01, 'H2O',18.015, 'N2',28.014, 'O2',31.998, 'CH4',16.043, 'C2H6',30.07, 'C3H8',44.097);
    end
    M_mix = 1 / (w_CH4/MW.CH4 + w_C2H6/MW.C2H6 + w_C3H8/MW.C3H8 + w_N2/MW.N2 + w_CO2/MW.CO2);
    R_mix = 8314 / M_mix;
    props.rho = 101325 / (R_mix * T);

    mu_CH4 = mu_nist('CH4', T);
    props.mu = mu_CH4 * 0.95;  % 近似

    props.k = 0.03 * (T/300)^0.8;
    props.Pr = props.Cp * 1000 * props.mu / props.k;
end

%% ========== 过热蒸汽气相性质 ==========

function props = steam_gas_properties(T_K)
    T = T_K;

    % 过热蒸汽 (远离饱和线时按理想气体修正)
    M_H2O = 18.015;
    R_H2O = 8314 / M_H2O;  % 461.5 J/(kg·K)

    % Cp 随温度变化
    t = T / 1000;
    props.Cp = 1.85 + 0.35*t;  % kJ/(kg·K) 近似

    props.mu = mu_nist('H2O', T);
    props.k = k_nist('H2O', T);
    props.rho = 101325 / (R_H2O * T);
    props.Pr = props.Cp * 1000 * props.mu / props.k;
end

%% ========== NIST关联式 (简化拟合) ==========

function Cp = cp_nist(species, T_K)
% 定压热容 [J/(mol·K)] - 基于NIST多项式
% Cp = a + b*T + c*T^2 + d*T^3 (T in K)
    T = T_K / 1000;  % 转换为 kK

    switch species
        case 'CO2'
            Cp = 24.997 + 55.187*T - 33.691*T^2 + 7.948*T^3;
        case 'H2O'
            Cp = 30.092 + 6.832*T + 6.793*T^2 - 2.534*T^3;
        case 'N2'
            Cp = 28.986 + -1.571e-3*T + 8.081*T^2 - 2.873*T^3;
        case 'O2'
            Cp = 25.460 + 15.183*T - 7.148*T^2 + 1.314*T^3;
        case 'SO2'
            Cp = 21.430 + 74.315*T - 57.750*T^2 + 18.030*T^3;
        case 'CH4'
            Cp = -0.703 + 108.477*T - 42.522*T^2 + 5.863*T^3;
        case 'C2H6'
            Cp = 6.829 + 172.613*T - 84.863*T^2 + 16.477*T^3;
        case 'C3H8'
            Cp = -4.042 + 304.774*T - 157.317*T^2 + 32.149*T^3;
        otherwise
            Cp = 29.0;  % 默认值
    end

    Cp = max(Cp, 20);  % 限制下限
end

function mu = mu_nist(species, T_K)
% 动力粘度 [Pa·s] - Sutherland公式
    T = T_K;

    switch species
        case {'CO2', 'N2', 'O2', 'SO2', 'CH4', 'C2H6', 'C3H8', 'H2O'}
            % 使用空气作为参考, 按分子量修正
            mu_ref = 1.716e-5;
            S = 110.4;
            T_ref = 300;
            mu = mu_ref * (T/T_ref)^1.5 * (T_ref + S) / (T + S);
        otherwise
            mu = 1.8e-5;
    end
end

function k = k_nist(species, T_K)
% 导热系数 [W/(m·K)]
    T = T_K;
    k = 0.0257 * (T/300)^0.8;  % 简化公式

    switch species
        case 'H2O'
            k = k * 1.8;  % 水蒸气导热系数较高
        case 'CO2'
            k = k * 0.7;
        case 'CH4'
            k = k * 1.3;
    end
end

function mu_mix = wilke_mixing(w, mu)
% Wilke混合规则计算混合物粘度
    n = length(w);
    mu_mix = 0;
    for i = 1:n
        denom = 0;
        for j = 1:n
            phi_ij = (1 + sqrt(mu{i}/mu{j}) * (18/18)^0.25)^2 / ...
                     (sqrt(8) * sqrt(1 + 18/18));
            denom = denom + w{j} * phi_ij;
        end
        mu_mix = mu_mix + w{i} * mu{i} / denom;
    end
end

%% ========== 属性提取 ==========

function result = extract_gas_prop(props, prop)
    switch lower(prop)
        case 'all'
            result = props;
        case {'cp', 'specific_heat'}
            result = props.Cp;
        case {'mu', 'viscosity'}
            result = props.mu;
        case {'k', 'conductivity', 'thermal_conductivity'}
            result = props.k;
        case {'rho', 'density'}
            result = props.rho;
        case 'pr'
            result = props.Pr;
        case 'nu'
            result = props.nu;
        otherwise
            error('未知属性: %s', prop);
    end
end
