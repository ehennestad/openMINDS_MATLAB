function modelVersion = getModelVersion()
% getModelVersion - Return the version of the openMINDS model in use
%
%   modelVersion = openminds.getModelVersion() returns the version of the
%   openMINDS metadata model whose types are on the search path, as a
%   string such as "v5.0", or "latest" for the development version.
%
%   Select a version with openminds.selectModelVersion.
%
%   Example:
%       openminds.selectModelVersion("v3.0");
%       openminds.getModelVersion()   % returns "v3.0"
%
%   See also openminds.selectModelVersion

    [~, modelVersion] = openminds.internal.getSelectedModelVersion();
end
