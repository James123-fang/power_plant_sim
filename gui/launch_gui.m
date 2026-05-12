function launch_gui()
%LAUNCH_GUI 启动电站仿真系统图形界面
%
%   使用方法:
%     launch_gui          直接启动
%     main('gui')         从主菜单启动

    root_dir = fileparts(fileparts(mfilename('fullpath')));
    addpath(genpath(root_dir));

    fprintf('正在启动图形界面...\n');
    app = PowerPlantGUI();
    fprintf('界面已启动。关闭窗口退出。\n');
end
