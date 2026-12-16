function data = getControlledInstance(instanceName, schemaName, versionNumber, options)
% getControlledInstance - Read the document of a controlled term from the library
%
%   Only controlled terms are served here: they are stored one type per
%   folder under a fixed name, so their path can be built from the type.
%   Instances of other modules are stored under pluralized type names that
%   upstream renames, and are found through the InstanceLibrary instead.

    arguments
        instanceName (1,1) string
        schemaName (1,1) string
        % Untyped: see resolveModelVersion below
        versionNumber = missing
        options.FileSource (1,1) string ...
            {mustBeMember(options.FileSource, ["local", "github"])} = "local"
    end

    versionNumber = resolveModelVersion(versionNumber);

    versionNumber = string(versionNumber);

    % Make type name lowercase unless it is an abbreviated typename like
    % e.g. UBERONParcellation
    if ~strcmp( upper(schemaName{1}(1:2)), schemaName{1}(1:2))
        schemaName{1}(1) = lower(schemaName{1}(1));
    end
    
    if options.FileSource == "local"
        try
            data = getOfflineInstance(instanceName, schemaName, versionNumber);
        catch
            data = getOnlineInstance(instanceName, schemaName, versionNumber);
        end
    else
        data = getOnlineInstance(instanceName, schemaName, versionNumber);
    end
end

function data = getOnlineInstance(instanceName, schemaName, versionNumber)

    filePath = getOnlineFilepath(instanceName, schemaName, versionNumber);
    jsonStr = webread(filePath);
    data = openminds.internal.utility.json.decode(jsonStr);

    % Save instance locally
    filePath = getOfflineFilepath(instanceName, schemaName, versionNumber);
    openminds.internal.utility.filewrite(filePath, jsonStr)
end

function data = getOfflineInstance(instanceName, schemaName, versionNumber)
% Reading a document decodes JSON, and a document read from a file is kept
% for the session: reading many documents that use the same terms, such as
% a species or a unit, would otherwise read the same file once per use.

    persistent documentsByPath
    if isempty(documentsByPath)
        documentsByPath = containers.Map('KeyType', 'char', 'ValueType', 'any');
    end

    filePath = char(getOfflineFilepath(instanceName, schemaName, versionNumber));

    if isKey(documentsByPath, filePath)
        data = documentsByPath(filePath);
        return
    end

    if ~isfile(filePath)
        error('File does not exist')
    end

    jsonStr = fileread(filePath);
    data = openminds.internal.utility.json.decode(jsonStr);
    documentsByPath(filePath) = data;
end

function pathStr = getOnlineFilepath(instanceName, schemaName, versionNumber)
    import openminds.internal.constants.Github
    import openminds.internal.utility.string.uriJoin

    fileParts = getRelativeInstanceFileParts(instanceName, schemaName);
    relativePath = uriJoin(["main", "instances", versionNumber, fileParts]);
    pathStr = Github.getRawFileUrl("instances", relativePath);
end

function pathStr = getOfflineFilepath(instanceName, schemaName, versionNumber)
    rootPath = openminds.internal.constants.Paths.LocalInstanceFolder;
    fileParts = getRelativeInstanceFileParts(instanceName, schemaName);

    pathStr = fullfile(rootPath, versionNumber, fileParts{:});
end

function fileParts = getRelativeInstanceFileParts(instanceName, schemaName)
% getRelativeInstanceFileParts - Path of a controlled term's file within a version
%
%   Controlled terms are stored one type per folder under "terminologies",
%   which is the one layout a path can be built for from a type name.

    fileName = instanceName + ".jsonld";
    fileParts = ["terminologies", schemaName, fileName];
end

function versionNumber = resolveModelVersion(versionSpecification)
% resolveModelVersion - Return a model version, or the selected one if none is given
%
%   With no input, returns the model version on the search path, as a
%   VersionNumber. Otherwise converts versionSpecification (a VersionNumber,
%   a number such as 4, or text such as "v4.0" or "latest") to a
%   VersionNumber and errors if the toolbox has no generated types for it.
%
%   A version input declared as a VersionNumber with a validator would
%   convert and validate its default on every call. Here the selected
%   version comes from the cache in
%   openminds.internal.getSelectedModelVersion.

    arguments
        versionSpecification = missing
    end

    if isscalar(versionSpecification) && ismissing(versionSpecification)
        versionNumber = openminds.internal.getSelectedModelVersion();
        return
    end

    if isa(versionSpecification, "openminds.internal.utility.VersionNumber")
        versionNumber = versionSpecification;
    else
        versionNumber = openminds.internal.utility.VersionNumber(versionSpecification);
    end
    openminds.mustBeValidModelVersion(versionNumber)
end
