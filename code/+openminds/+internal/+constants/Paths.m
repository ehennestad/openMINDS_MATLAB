classdef Paths < handle
%Paths Folders the toolbox reads from
%
%   See also openminds.toolboxdir

    properties (Constant)
        % Everything written by the openMINDS pipeline, one subfolder per
        % model version. Named "resources" so that genpath skips it and no
        % addpath can put two model versions on the path at once.
        GeneratedFolder = fullfile(openminds.toolboxdir(), 'generated', 'resources')
    end
end
