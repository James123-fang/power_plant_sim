function result = heat_transfer(varargin)
%HEAT_TRANSFER 换热系数与换热量计算工具库
%
%   Q = heat_transfer('convection', 'forced', h, A, dT)
%   Q = heat_transfer('convection', 'natural', T_s, T_inf, L, geom)
%   Q = heat_transfer('conduction', k, A, dT, dx)
%   Q = heat_transfer('radiation', eps, A, T1, T2)
%   Q = heat_transfer('overall', U, A, dT_lm)
%   h = heat_transfer('htc_fluegas', D, m_flow, T_gas, T_wall)
%   h = heat_transfer('htc_steam', P, x, T_wall)

    type = varargin{1};

    switch lower(type)
        case 'convection'
            result = convection_calc(varargin{2:end});
        case 'conduction'
            result = conduction_calc(varargin{2:end});
        case 'radiation'
            result = radiation_calc(varargin{2:end});
        case 'overall'
            result = overall_calc(varargin{2:end});
        case 'htc_fluegas'
            result = htc_fluegas(varargin{2:end});
        case 'htc_steam'
            result = htc_steam(varargin{2:end});
        case 'lmtd'
            result = lmtd_calc(varargin{2:end});
        case 'ntu'
            result = ntu_calc(varargin{2:end});
        otherwise
            error('不支持的计算类型: %s', type);
    end
end

%% ========== 对流换热 ==========

function Q = convection_calc(subtype, varargin)
    switch lower(subtype)
        case 'forced'
            h = varargin{1};    % 对流换热系数 [W/(m^2·K)]
            A = varargin{2};    % 换热面积 [m^2]
            dT = varargin{3};   % 温差 [K]
            Q = h * A * dT;     % 换热量 [W]

        case 'natural'
            T_s = varargin{1};      % 表面温度 [K]
            T_inf = varargin{2};    % 环境温度 [K]
            L = varargin{3};        % 特征长度 [m]
            geom = varargin{4};     % 几何类型: 'vertical', 'horizontal'

            g = 9.81;
            T_film = (T_s + T_inf) / 2;
            beta = 1 / T_film;  % 热膨胀系数 (理想气体)

            % 空气物性
            nu = 1.5e-5 * (T_film/300)^1.5;    % 运动粘度
            alpha = 2.2e-5 * (T_film/300)^0.8; % 热扩散率
            k = 0.0257 * (T_film/300)^0.8;     % 导热系数
            Pr = nu / alpha;

            % Grashof 数
            Gr = g * beta * abs(T_s - T_inf) * L^3 / nu^2;
            Ra = Gr * Pr;

            switch lower(geom)
                case 'vertical'
                    Nu = (0.825 + 0.387 * (Ra/(1 + (0.492/Pr)^(9/16))^(16/9))^(1/6))^2;
                case 'horizontal'
                    if T_s > T_inf
                        Nu = 0.54 * Ra^(1/4);  % 热面朝上
                    else
                        Nu = 0.27 * Ra^(1/4);  % 热面朝下
                    end
                otherwise
                    Nu = 0.59 * Ra^(1/4);
            end

            h = Nu * k / L;
            Q = h * abs(T_s - T_inf);
            result = struct('Q', Q, 'h', h, 'Nu', Nu, 'Gr', Gr, 'Ra', Ra);
    end
end

%% ========== 导热 ==========

function Q = conduction_calc(k, A, dT, dx)
    Q = k * A * dT / dx;
end

%% ========== 辐射换热 ==========

function Q = radiation_calc(eps, A, T1, T2)
    sigma = 5.67e-8;  % Stefan-Boltzmann 常数
    Q = eps * sigma * A * (T1^4 - T2^4);
end

%% ========== 总传热 ==========

function Q = overall_calc(U, A, dT_lm)
    Q = U * A * dT_lm;
end

%% ========== 烟气侧对流换热系数 ==========

function h = htc_fluegas(D, m_flow, T_gas, T_wall)
%HTC_FLUEGAS 烟气管内/管外对流换热系数
%   D: 管径 [m]
%   m_flow: 质量流量 [kg/s]
%   T_gas: 烟气温度 [°C]
%   T_wall: 管壁温度 [°C]

    T_film = (T_gas + T_wall) / 2 + 273.15;

    % 烟气物性 (近似)
    rho = 101325 / (287 * T_film);
    mu = 1.716e-5 * (T_film/300)^1.5 * (300 + 110.4) / (T_film + 110.4);
    k = 0.0257 * (T_film/300)^0.8 * 0.8;  % 烟气修正
    Cp = 1050;  % J/(kg·K) 近似

    % 流速与 Re
    A_cs = pi * D^2 / 4;  % 截面积
    v = m_flow / (rho * A_cs);
    Re = rho * v * D / mu;
    Pr = Cp * mu / k;

    if Re > 10000
        % 湍流 - Dittus-Boelter
        Nu = 0.023 * Re^0.8 * Pr^0.3;
    elseif Re > 2300
        % 过渡区
        Nu = 0.023 * Re^0.8 * Pr^0.3 * 0.8;
    else
        % 层流
        Nu = 3.66;
    end

    h = Nu * k / D;
end

%% ========== 蒸汽凝结换热系数 ==========

function h = htc_steam(P, x, T_wall)
%HTC_STEAM 蒸汽凝结/沸腾换热系数
%   P: 压力 [MPa]
%   x: 干度 (0~1)
%   T_wall: 壁面温度 [°C]

    % 饱和温度
    Tsat = sat_temp_approx(P) + 273.15;
    T_w = T_wall + 273.15;

    if x > 0.9
        % 膜状凝结 (Nusselt)
        rho_l = 1000;  % 水密度
        rho_v = 101325 / (461.5 * Tsat);
        mu_l = 2.8e-4;  % 水粘度
        k_l = 0.68;     % 水导热系数
        hfg = 2257e3;   % 汽化潜热

        g = 9.81;
        L = 1.0;  % 特征长度

        h = 0.943 * ((rho_l * (rho_l - rho_v) * g * hfg * k_l^3) / ...
             (mu_l * abs(Tsat - T_w) * L))^0.25;
    else
        % 核态沸腾 (Rohsenow)
        Cpl = 4200;     % 水热容
        mu_l = 2.8e-4;
        hfg = 2257e3;
        sigma = 0.059;  % 表面张力
        rho_v = 101325 / (461.5 * Tsat);
        rho_l = 1000;
        Csf = 0.013;    % 表面-液体组合常数
        Pr_l = 1.75;
        n = 1.0;        % 水的指数

        q = 1e5;  % 热通量估计 [W/m^2]
        Tsat_C = Tsat - 273.15;

        dT = abs(T_wall - Tsat_C);
        if dT < 1
            dT = 5;
        end

        h = q / dT;
    end
end

%% ========== 对数平均温差 ==========

function dT_lm = lmtd_calc(T_h_in, T_h_out, T_c_in, T_c_out)
%LMTD 对数平均温差
    dT1 = T_h_in - T_c_out;
    dT2 = T_h_out - T_c_in;

    if abs(dT1 - dT2) < 0.01
        dT_lm = (dT1 + dT2) / 2;
    else
        dT_lm = (dT1 - dT2) / log(dT1 / dT2);
    end
end

%% ========== NTU法换热计算 ==========

function result = ntu_calc(C_h, C_c, U, A, T_h_in, T_c_in)
%NTU_CALC NTU-有效度法
%   C_h, C_c: 热/冷侧热容流率 [W/K]
%   U: 总传热系数 [W/(m^2·K)]
%   A: 换热面积 [m^2]

    NTU = U * A / min(C_h, C_c);
    C_ratio = min(C_h, C_c) / max(C_h, C_c);

    % 逆流换热器有效度
    if C_ratio < 0.99
        epsilon = (1 - exp(-NTU * (1 - C_ratio))) / ...
                  (1 - C_ratio * exp(-NTU * (1 - C_ratio)));
    else
        epsilon = NTU / (1 + NTU);
    end

    Q_max = min(C_h, C_c) * (T_h_in - T_c_in);
    Q = epsilon * Q_max;

    T_h_out = T_h_in - Q / C_h;
    T_c_out = T_c_in + Q / C_c;

    result = struct('Q', Q, 'epsilon', epsilon, 'NTU', NTU, ...
                    'T_h_out', T_h_out, 'T_c_out', T_c_out);
end

%% ========== 辅助函数 ==========

function Tsat = sat_temp_approx(P)
% 近似饱和温度 [°C]
    lnP = log(P * 1000);
    Tsat = 372.74 + 28.85*lnP + 2.12*lnP^2 + 0.085*lnP^3 - 273.15;
end
