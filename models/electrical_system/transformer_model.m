function y = transformer_model(u, params)
%TRANSFORMER_MODEL 升压变压器静态模型
%   忽略变压器暂态 (时间常数很小)
%
%   输入 u:
%     u(1) = 一次侧电压 V1 [pu]
%     u(2) = 一次侧有功功率 P1 [pu]
%     u(3) = 一次侧无功功率 Q1 [pu]
%
%   输出 y:
%     y(1) = 二次侧电压 V2 [pu]
%     y(2) = 二次侧有功功率 P2 [pu]
%     y(3) = 二次侧无功功率 Q2 [pu]
%     y(4) = 变压器损耗 P_loss [pu]

    %% 参数
    X = params.transformer.X;         % 短路电抗 [pu]
    eta = params.transformer.eta;     % 效率
    V_ratio = params.transformer.V_secondary / params.transformer.V_primary;

    %% 输入
    V1 = u(1);
    P1 = u(2);
    Q1 = u(3);

    %% 阻抗压降
    S = sqrt(P1^2 + Q1^2);  % 视在功率 [pu]
    dV = S * X;               % 电压降 [pu]

    %% 输出
    V2 = V1 - dV;
    P2 = P1 * eta;
    Q2 = Q1 - S^2 * X;       % 无功损耗
    P_loss = P1 * (1 - eta);

    y = [V2; P2; Q2; P_loss];
end
