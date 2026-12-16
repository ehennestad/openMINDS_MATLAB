function singletonObject = getSingleton(folderPath, options)
% getSingleton - Get the instance library of this session
%
%   Syntax:
%       library = openminds.internal.InstanceLibrary.getSingleton()
%       returns the one instance library of the session, read from the
%       instance snapshots shipped with the toolbox. The library is
%       created on first use.
%
%       library = getSingleton(folderPath) reads the snapshots under
%       folderPath instead. That folder holds one subfolder per model
%       version, such as "latest", each with its snapshot under
%       resources/instances, as the toolbox's generated folder does.
%
%       library = getSingleton(..., Reset=true) discards the library in
%       use and reads it again.
%
%   Input Arguments:
%       folderPath - Folder holding one subfolder per model version.
%       Defaults to the toolbox's generated folder.
%
%   Output Arguments:
%       singletonObject - The openminds.internal.InstanceLibrary of the
%       session. The same handle is returned on every call while the
%       library stays current. It is replaced, and the previous handle
%       deleted, when the location asked for differs from the one in
%       use, when the model version is found to have changed since the
%       library was read, or on Reset=true.
%
%   See also InstanceLibrary, notifyModelVersionChanged,
%   openminds.internal.listControlledInstances

    arguments
        folderPath (1,1) string = ...
            openminds.internal.constants.Paths.GeneratedFolder;

        options.Reset (1,1) logical = false
    end

    import openminds.internal.InstanceLibrary

    % InstanceLibraryLocation is stored as an absolute path, so the
    % requested path is made absolute before the two are compared.
    folderPath = openminds.internal.utility.resolveAbsolutePath(folderPath);

    if isempty(InstanceLibrary.listVersionFolders(folderPath))
        error("OPENMINDS:InstanceLibrary:LocationNotFound", ...
            ['No instance library at "%s": the folder does not exist, or ', ...
            'holds no version folder with an instance snapshot, such as ', ...
            '"latest/resources/instances/snapshot.json".'], folderPath)
    end

    SINGLETON_NAME = InstanceLibrary.SINGLETON_NAME;
    singletonObject = getappdata(0, SINGLETON_NAME);

    currentModelVersion = openminds.getModelVersion();

    if ~isempty(singletonObject) && isvalid(singletonObject)
        % Replaced when another location is asked for, when the table was
        % typed against another model version, or when asked to.
        isStale = ~strcmp(folderPath, singletonObject.InstanceLibraryLocation) ...
            || ~strcmp(currentModelVersion, singletonObject.ModelVersion) ...
            || options.Reset;

        if isStale
            delete(singletonObject)
            singletonObject = [];
        end
    end

    if isempty(singletonObject) || ~isvalid(singletonObject)
        singletonObject = InstanceLibrary(folderPath);
        setappdata(0, SINGLETON_NAME, singletonObject)
    end
end
