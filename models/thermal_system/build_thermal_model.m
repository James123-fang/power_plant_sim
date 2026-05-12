function build_thermal_model(varargin)
%BUILD_THERMAL_MODEL 构建热力系统Simulink模型
%   build_thermal_model()          使用默认 300MW 参数
%   build_thermal_model('600MW')   使用 600MW 参数

    if nargin == 0
        unit_type = '300MW';
    else
        unit_type = varargin{1};
    end

    model_name = 'thermal_system';
    params = plant_params(unit_type);

    fprintf('构建 %s 热力系统 Simulink 模型...\n', unit_type);

    %% 创建新模型
    if exist([model_name, '.slx'], 'file')
        close_system(model_name, 0);
        delete([model_name, '.slx']);
    end
    new_system(model_name);
    open_system(model_name);

    %% 设置求解器
    set_param(model_name, 'Solver', 'ode23t');
    set_param(model_name, 'MaxStep', '0.1');
    set_param(model_name, 'StopTime', '3600');

    %% 添加子系统
    add_boiler_subsystem(model_name, params);
    add_superheater_subsystem(model_name, params);
    add_turbine_subsystem(model_name, params);
    add_condenser_subsystem(model_name, params);
    add_feedwater_subsystem(model_name, params);
    add_input_signals(model_name);
    add_output_display(model_name);
    connect_subsystems(model_name);

    save_system(model_name);
    fprintf('模型已保存: %s.slx\n', model_name);
end

function add_boiler_subsystem(model, params)
    blk = [model, '/Boiler'];
    add_block('simulink/Ports & Subsystems/Subsystem', blk, ...
        'Position', [100 100 250 250]);
    add_block('simulink/Sources/In1', [blk, '/Fuel_Cmd'], 'Position', [10 30 40 44]);
    add_block('simulink/Sources/In1', [blk, '/Air_Cmd'], 'Position', [10 70 40 84]);
    add_block('simulink/Sources/In1', [blk, '/FW_Flow'], 'Position', [10 110 40 124]);
    add_block('simulink/Sinks/Out1', [blk, '/P_steam'], 'Position', [250 30 280 44]);
    add_block('simulink/Sinks/Out1', [blk, '/T_steam'], 'Position', [250 70 280 84]);
    add_block('simulink/Sinks/Out1', [blk, '/m_steam'], 'Position', [250 110 280 124]);
    % 燃烧→蒸汽 惯性环节
    add_block('simulink/Continuous/Transfer Fcn', [blk, '/Combustion'], ...
        'Position', [80 20 200 50], 'Numerator', '1', 'Denominator', '[120 1]');
    add_block('simulink/Continuous/Transfer Fcn', [blk, '/Evaporation'], ...
        'Position', [80 80 200 110], 'Numerator', '1', 'Denominator', '[60 1]');
end

function add_superheater_subsystem(model, params)
    blk = [model, '/Superheater'];
    add_block('simulink/Ports & Subsystems/Subsystem', blk, ...
        'Position', [350 100 500 200]);
    add_block('simulink/Continuous/Transfer Fcn', [blk, '/SH'], ...
        'Position', [80 50 200 90], 'Numerator', '1', 'Denominator', '[50 1]');
    add_block('simulink/Sources/In1', [blk, '/In1'], 'Position', [10 60 40 74]);
    add_block('simulink/Sinks/Out1', [blk, '/Out1'], 'Position', [250 60 280 74]);
end

function add_turbine_subsystem(model, params)
    blk = [model, '/Turbine'];
    add_block('simulink/Ports & Subsystems/Subsystem', blk, ...
        'Position', [100 350 250 500]);
    add_block('simulink/Continuous/Transfer Fcn', [blk, '/HP'], ...
        'Position', [50 30 180 70], ...
        'Numerator', num2str(params.turbine.eta_hp), 'Denominator', '[0.5 1]');
    add_block('simulink/Continuous/Transfer Fcn', [blk, '/IP'], ...
        'Position', [50 100 180 140], ...
        'Numerator', num2str(params.turbine.eta_ip), 'Denominator', '[1.0 1]');
    add_block('simulink/Continuous/Transfer Fcn', [blk, '/LP'], ...
        'Position', [50 170 180 210], ...
        'Numerator', num2str(params.turbine.eta_lp), 'Denominator', '[2.0 1]');
    add_block('simulink/Sources/In1', [blk, '/In1'], 'Position', [10 100 40 114]);
    add_block('simulink/Sinks/Out1', [blk, '/Out1'], 'Position', [250 100 280 114]);
end

function add_condenser_subsystem(model, params)
    blk = [model, '/Condenser'];
    add_block('simulink/Ports & Subsystems/Subsystem', blk, ...
        'Position', [350 350 500 450]);
    add_block('simulink/Continuous/Transfer Fcn', [blk, '/Cond'], ...
        'Position', [80 50 200 90], 'Numerator', '1', 'Denominator', '[10 1]');
    add_block('simulink/Sources/In1', [blk, '/In1'], 'Position', [10 60 40 74]);
    add_block('simulink/Sinks/Out1', [blk, '/Out1'], 'Position', [250 60 280 74]);
end

function add_feedwater_subsystem(model, params)
    blk = [model, '/Feedwater'];
    add_block('simulink/Ports & Subsystems/Subsystem', blk, ...
        'Position', [350 500 500 600]);
    n = params.feedwater.n_heaters;
    add_block('simulink/Continuous/Transfer Fcn', [blk, '/FW'], ...
        'Position', [80 50 200 90], 'Numerator', '1', ...
        'Denominator', sprintf('[%d 1]', n*15));
    add_block('simulink/Sources/In1', [blk, '/In1'], 'Position', [10 60 40 74]);
    add_block('simulink/Sinks/Out1', [blk, '/Out1'], 'Position', [250 60 280 74]);
end

function add_input_signals(model)
    add_block('simulink/Sources/Step', [model, '/Load_Cmd'], ...
        'Position', [20 120 60 150], 'Time', '60', 'Before', '0.8', 'After', '1.0');
    add_block('simulink/Sources/Step', [model, '/Fuel_Cmd'], ...
        'Position', [20 170 60 200], 'Time', '60', 'Before', '0.8', 'After', '1.0');
    add_block('simulink/Sources/Constant', [model, '/Air_Cmd'], ...
        'Position', [20 220 60 250], 'Value', '1.0');
end

function add_output_display(model)
    add_block('simulink/Sinks/Scope', [model, '/Boiler_Scope'], ...
        'Position', [650 100 690 140]);
    add_block('simulink/Sinks/Scope', [model, '/Turbine_Scope'], ...
        'Position', [650 350 690 390]);
    add_block('simulink/Sinks/To Workspace', [model, '/To_WS'], ...
        'Position', [650 250 720 280], 'VariableName', 'simout');
end

function connect_subsystems(model)
    try
        add_line(model, 'Fuel_Cmd/1', 'Boiler/1');
        add_line(model, 'Air_Cmd/1', 'Boiler/2');
        add_line(model, 'Boiler/1', 'Superheater/1');
        add_line(model, 'Superheater/1', 'Turbine/1');
        add_line(model, 'Turbine/1', 'Condenser/1');
        add_line(model, 'Condenser/1', 'Feedwater/1');
    catch ME
        fprintf('部分连线跳过: %s\n', ME.message);
    end
end
