function selectModelVersion(versionNumber)
% selectModelVersion - Select and "import" a specific version of the openMINDS model.
%
% This function allows you to select a specific version of the openMINDS
% metadata model and load its components (classes for metadata types and mixed
% types) into the MATLAB environment. The selected version can be specified as
% a version number or as "latest" to load the most recent version available.
%
% Usage:
%   selectModelVersion(version)
%
% Arguments:
%   - version (optional) : string (default: "latest")
%     The version of the openMINDS metadata model to select and load. Use a
%     specific version number like 1 or use "latest" to load the latest
%     available version.
%
% Notes:
%   - The openMINDS package must be on the search path before using this function.
%   - This function modifies the MATLAB search path to include the selected
%     version's types and mixedtypes subdirectories while removing the others.
%
% Example:
%   % Load the latest version of openMINDS metadata model
%   selectModelVersion();
%
%   % Load a specific version (e.g., v1.0) of openMINDS metadata model
%   selectModelVersion(1);
%
%   % Load the latest version using version number
%   selectModelVersion("latest");
%
% See also: openminds.getModelVersion

% Author: Eivind Hennestad
% Created: 2023-08-08
% Last Modified: 2023-08-08
%
% Copyright 2023 Open Metadata Initiative
% Licensed under MIT License

    arguments
        versionNumber (1,1) openminds.internal.utility.VersionNumber ...
            {openminds.mustBeValidModelVersion(versionNumber)} = "latest"
    end

    rootPath = openminds.toolboxdir();

    addpath(rootPath)
    addpath( genpath( fullfile(rootPath, 'livescripts') ) )

    % Get version number as string matching version numbers of version folders
    if versionNumber == "latest"
        versionAsString = 'latest';
    else
        versionAsString = string(versionNumber);
    end

    generatedFolder = openminds.internal.constants.Paths.GeneratedFolder;

    % Remove every model version from the path. Classes of different versions
    % share names, so two versions on the path would shadow one another.
    warning('off', 'MATLAB:rmpath:DirNotFound')
    for versionFolder = listModelVersionFolders(generatedFolder)
        rmpath(genpath( versionFolder ))
    end
    warning('on', 'MATLAB:rmpath:DirNotFound')

    % Add the selected version. One folder holds its types, mixedtypes,
    % enumerations and the controlled term base class generated for it.
    selectedFolder = fullfile(generatedFolder, versionAsString);
    addpath(genpath( selectedFolder ))
    assertTypesResolveTo(selectedFolder)
    openminds.internal.getSelectedModelVersion(true);

    % MATLAB reads the classes of the selected version only once nothing
    % holds those of the previous one. The type registry holds enumeration
    % values of the version it was built for, so it is released here,
    % before the instance library resolves types against the selected
    % version's classes. Its next use rebuilds it.
    openminds.introspection.internal.MetaTypeRegistry.notifyModelVersionChanged()

    % An instance library already in memory was typed against the previous
    % model version, so it is rebuilt for the version selected here.
    openminds.internal.InstanceLibrary.notifyModelVersionChanged(versionAsString)
end

function assertTypesResolveTo(selectedFolder)
% assertTypesResolveTo - Error unless the Types enumeration is found in selectedFolder
%
%   The enumeration of types is generated for each model version, so the
%   file MATLAB finds for it on the path tells which version a type name
%   resolves to.
    typesFile = string(which("openminds.enum.Types"));
    if ~startsWith(typesFile, string(selectedFolder) + filesep)
        error('openminds:selectModelVersion:TypesNotOnPath', ...
            ['After adding "%s" to the search path, MATLAB finds the ', ...
            'openMINDS types in "%s". Remove other folders with ', ...
            'openMINDS types from the search path and select the version again.'], ...
            selectedFolder, typesFile)
    end
end

function versionFolders = listModelVersionFolders(generatedFolder)
% listModelVersionFolders - Full path of every model version folder present
    folderInfo = dir(generatedFolder);
    folderInfo = folderInfo([folderInfo.isdir]);
    folderNames = string({folderInfo.name});
    folderNames = folderNames(~startsWith(folderNames, "."));
    versionFolders = fullfile(generatedFolder, folderNames);
end
