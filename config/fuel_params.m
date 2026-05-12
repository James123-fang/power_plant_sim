function fuel = fuel_params(varargin)
%FUEL_PARAMS 燃料特性参数配置
%   fuel = fuel_params()             默认：烟煤
%   fuel = fuel_params('natural_gas') 天然气
%   fuel = fuel_params('fuel_oil')   燃料油

    if nargin == 0
        fuel_type = 'coal';
    else
        fuel_type = varargin{1};
    end

    fuel.type = fuel_type;

    switch lower(fuel_type)
        case {'coal', 'bituminous'}
            % --- 烟煤（典型值）---
            fuel.name = '烟煤';
            fuel.LHV = 22.0;            % 低位发热量 [MJ/kg]
            fuel.HHV = 23.5;            % 高位发热量 [MJ/kg]
            fuel.C = 0.60;              % 碳元素含量 [质量分数]
            fuel.H = 0.042;             % 氢元素含量
            fuel.O = 0.08;              % 氧元素含量
            fuel.N = 0.012;             % 氮元素含量
            fuel.S = 0.015;             % 硫元素含量
            fuel.A = 0.15;              % 灰分
            fuel.M = 0.10;              % 水分
            fuel.V = 0.30;              % 挥发分
            fuel.FC = 1 - fuel.C - fuel.H - fuel.O - fuel.N - fuel.S - fuel.A - fuel.M;
            fuel.density = 1300;        % 堆积密度 [kg/m^3]
            fuel.T_ash_fusion = 1200;   % 灰熔点 [°C]
            fuel.HGI = 55;              % 哈氏可磨系数

        case {'natural_gas', 'gas', 'ng'}
            % --- 天然气 ---
            fuel.name = '天然气';
            fuel.LHV = 48.0;            % 低位发热量 [MJ/kg] (~36 MJ/Nm^3)
            fuel.HHV = 53.5;            % 高位发热量 [MJ/kg]
            fuel.composition = struct(...
                'CH4',  0.92, ...
                'C2H6', 0.035, ...
                'C3H8', 0.01, ...
                'CO2',  0.01, ...
                'N2',   0.025);
            fuel.density = 0.72;        % 标况密度 [kg/Nm^3]
            fuel.stoich_air = 17.2;     % 理论空气量 [kg/kg_fuel]
            fuel.autoignition_T = 540;  % 自燃温度 [°C]
            fuel.flammability_lo = 0.05; % 爆炸下限
            fuel.flammability_hi = 0.15; % 爆炸上限

        case {'fuel_oil', 'oil', 'hfo'}
            % --- 重油 ---
            fuel.name = '重油';
            fuel.LHV = 40.0;            % 低位发热量 [MJ/kg]
            fuel.HHV = 42.5;
            fuel.C = 0.85;
            fuel.H = 0.11;
            fuel.O = 0.005;
            fuel.N = 0.003;
            fuel.S = 0.025;
            fuel.A = 0.002;
            fuel.M = 0.005;
            fuel.density = 950;         % [kg/m^3]
            fuel.viscosity = 180;       % 50°C 动力粘度 [cSt]
            fuel.pour_point = 20;       % 倾点 [°C]
            fuel.flash_point = 80;      % 闪点 [°C]

        otherwise
            error('不支持的燃料类型: %s。可选: coal, natural_gas, fuel_oil', fuel_type);
    end

    %% 通用计算
    fuel.air_stoich = calc_stoich_air(fuel);  % 理论空气量 [kg/kg_fuel]
end

function air_ratio = calc_stoich_air(fuel)
%CALC_STOICH_AIR 计算理论燃烧空气量
    if isfield(fuel, 'stoich_air')
        air_ratio = fuel.stoich_air;
        return;
    end
    % 基于元素分析: C + O2->CO2, H + 0.25*O2->0.5*H2O, S + O2->SO2
    O2_needed = fuel.C * 32/12 + fuel.H * 8 + fuel.S * 32/32 - fuel.O;
    air_ratio = O2_needed / 0.232;  % 空气中氧质量分数约 23.2%
end
