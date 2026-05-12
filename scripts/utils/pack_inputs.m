function u = pack_inputs(L, xb, params)
%PACK_inputs 打包各子系统输入向量 (共享函数)
%   u = pack_inputs(load_cmd, x_boiler, params)
%
%   L: 负荷指令 [pu]
%   xb: 锅炉状态向量 [P, L_drum, T_sh, T_rh, T_fg]

    L = max(0, min(1, L));

    u.boiler = [L; L; L * params.boiler.m_steam; 0];

    P_in = xb(1) * params.boiler.P_drum;
    m_st = params.boiler.m_steam * xb(1);
    u.turbine = [P_in; xb(3); m_st; xb(4); L; L * params.turbine.P_rated; params.condenser.P];

    u.condenser = [m_st * 0.7; 2200; params.condenser.T_cw_in; 5000];

    u.feedwater = [m_st; 35; ...
        5; 3; 1.5; 0.8; 0.4; 0.2; 0.1; 0.05; ...
        380; 320; 270; 200; 150; 120; 90; 60; ...
        params.boiler.T_feedwater];
end
