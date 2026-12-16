classdef InstanceLibrary < handle
% InstanceLibrary - Singleton class representing the openMINDS instance library
%
%   The library lists the instances of the selected model version from the
%   instance snapshot shipped with the toolbox. The openMINDS_MATLAB
%   pipeline writes one snapshot per model version, read from one commit of
%   openMINDS_instances, into <location>/<version>/resources/instances:
%   snapshot.json indexes the snapshot files, and each snapshot file holds
%   the documents of one instance folder of openMINDS_instances. The
%   library reads the index only. A document is read from its snapshot
%   file when it is asked for, by openminds.internal.snapshot.readInstance.

    properties (Constant, Access = private)
        SINGLETON_NAME = "InstanceLibrarySingleton"
    end

    properties (SetAccess = private)
        % InstanceLibraryLocation - Folder with one subfolder per model
        % version, each holding its snapshot under resources/instances
        InstanceLibraryLocation (1,1) string

        % InstanceTable - One row per instance: its name, type, module,
        % subgroup and the snapshot file that holds its document
        InstanceTable table

        % ModelVersion - Model version the instance table was built
        % against. Instance types are resolved against the model classes
        % on the search path, so the table must be rebuilt when another
        % model version is selected.
        ModelVersion (1,1) string = ""

        % LibraryVersion - Version of the instance library that was read.
        % It equals ModelVersion when the library has instances for that
        % version and is missing otherwise. It is never chosen on its own:
        % reading one version's instances against another version's
        % classes leaves instances untyped.
        LibraryVersion (1,1) string = missing
    end

    properties (SetAccess = private)
        AvailableVersions (1,:) string
    end

    properties (Access = private)
        % Maps the IRI path segment that names a type, e.g. "licenses" or
        % "biologicalSex", to the type name. A few segments are plural and
        % openMINDS publishes no plural-to-singular mapping, so the mapping
        % is read from the snapshot index.
        IRISegmentIndex table
    end

    methods (Static)
        % Method for retrieving singleton object. Defined in class folder
        singletonObject = getSingleton(folderPath, options)

        function notifyModelVersionChanged(modelVersion)
        % notifyModelVersionChanged - Rebuild the library for a model version
        %
        %   Syntax:
        %       openminds.internal.InstanceLibrary.notifyModelVersionChanged(modelVersion)
        %
        %   Input:
        %       modelVersion : The model version that was just selected
        %
        %   The instance table is typed against the model classes on the
        %   search path when it was built, so selecting another model
        %   version makes it stale. Only a library that already exists is
        %   rebuilt; one that does not is built on its first use.

            arguments
                modelVersion (1,1) string
            end

            singletonObject = getappdata(0, ...
                openminds.internal.InstanceLibrary.SINGLETON_NAME);

            if isempty(singletonObject) || ~isvalid(singletonObject)
                return
            end

            singletonObject.updateInstanceTable(normalizeModelVersion(modelVersion))
        end
    end

    methods (Access = private)
        function obj = InstanceLibrary(folderPath)
            arguments
                folderPath (1,1) string
            end

            % Stored as an absolute path. The location is read again on
            % every rebuild, so it must not depend on the working directory.
            obj.InstanceLibraryLocation = ...
                openminds.internal.utility.resolveAbsolutePath(folderPath);

            obj.AvailableVersions = openminds.internal.InstanceLibrary ...
                .listVersionFolders(obj.InstanceLibraryLocation);
            obj.updateInstanceTable()
        end
    end

    methods
        function typeEnum = getTypeFromIRISegment(obj, iriSegment)
        % getTypeFromIRISegment - Get the type named by an IRI path segment
        %
        %   Syntax:
        %       typeEnum = getTypeFromIRISegment(obj, iriSegment)
        %
        %   Input:
        %       iriSegment : The path segment of an instance IRI that names
        %       the type, i.e. "licenses" for the instance IRI
        %       https://openminds.om-i.org/instances/licenses/MIT
        %
        %   Output:
        %       typeEnum : The openminds.enum.Types member for that segment
        %
        %   Most segments are the singular type name and resolve without
        %   this lookup. It exists for the few plural segments, for which
        %   openMINDS publishes no mapping.

            arguments
                obj (1,1) openminds.internal.InstanceLibrary
                iriSegment (1,1) string
            end

            isMatch = obj.IRISegmentIndex.IRISegment == iriSegment;

            if ~any(isMatch)
                error("OPENMINDS:InstanceLibrary:UnknownIRISegment", ...
                    ['"%s" does not name a type in the openMINDS instance ', ...
                    'library read for model version "%s".'], ...
                    iriSegment, obj.ModelVersion)
            end

            typeName = obj.IRISegmentIndex.TypeName(find(isMatch, 1));
            typeEnum = openminds.enum.Types(typeName);
        end
    end

    methods (Static, Access = private)
        function versionNames = listVersionFolders(folderPath)
        % listVersionFolders - The model versions a folder holds a snapshot for
        %
        %   A version folder holds a snapshot when it has
        %   resources/instances/snapshot.json. Empty for a folder that
        %   holds none, and for one that does not exist.

            L = dir(folderPath);
            names = string({L.name});
            names = names(~startsWith(names, '.') & [L.isdir]);

            hasSnapshot = arrayfun(@(name) isfile(fullfile(folderPath, ...
                snapshotFolderOf(name), "snapshot.json")), names);
            versionNames = names(hasSnapshot);
        end
    end

    methods (Access = private)
        function updateInstanceTable(obj, modelVersion)
            arguments
                obj (1,1) openminds.internal.InstanceLibrary

                % The model version to type the instances against.
                modelVersion (1,1) string = openminds.getModelVersion()
            end

            libraryVersion = obj.resolveLibraryVersion(modelVersion);

            if ismissing(libraryVersion)
                [instanceTable, iriSegmentIndex] = emptyInstanceTables();
            else
                snapshotFolder = fullfile(obj.InstanceLibraryLocation, ...
                    snapshotFolderOf(libraryVersion));
                [instanceTable, iriSegmentIndex] = ...
                    createInstanceTable(snapshotFolder, libraryVersion, modelVersion);
            end

            % All four are assigned after the read has succeeded, so that a
            % read that errors part way leaves the previous version and
            % table in place together. getSingleton compares ModelVersion
            % to decide whether the table is current, so the version must
            % never be updated ahead of the table.
            obj.ModelVersion = modelVersion;
            obj.LibraryVersion = libraryVersion;
            obj.InstanceTable = instanceTable;
            obj.IRISegmentIndex = iriSegmentIndex;
        end

        function libraryVersion = resolveLibraryVersion(obj, modelVersion)
        % resolveLibraryVersion - Pick the library version for a model version
        %
        %   The library version equals the model version. openMINDS
        %   publishes no instances for model versions 1 and 2, which predate
        %   the type names the library uses, and no other library version
        %   can substitute for them. For such a version this warns and
        %   returns missing.

            if ismember(modelVersion, obj.AvailableVersions)
                libraryVersion = modelVersion;
                return
            end

            libraryVersion = missing;

            warning('OPENMINDS:InstanceLibrary:NoInstancesForModelVersion', ...
                ['The openMINDS instance library publishes no instances ', ...
                'for version "%s" of the metadata model, so no controlled ', ...
                'instances are available. Select one of the model versions ', ...
                'it does publish instances for: %s.'], ...
                modelVersion, strjoin(obj.AvailableVersions, ', '))
        end
    end
end

function folderPath = snapshotFolderOf(versionName)
% snapshotFolderOf - Folder of a model version's snapshot, relative to the library location
%
%   The folder is named "resources", which genpath leaves out, so that the
%   snapshot stays off the search path when the version folder is added.
    folderPath = fullfile(versionName, "resources", "instances");
end

function [instanceTable, iriSegmentIndex] = createInstanceTable( ...
        snapshotFolder, libraryVersion, modelVersion)
% createInstanceTable - Build the instance table from the index of a snapshot
%
%   The type of an instance is the type IRI its documents declare, as
%   indexed, not derived from the name of its snapshot file. Snapshot files
%   are named after the folders of openMINDS_instances, which are
%   pluralized type names that upstream renames whenever a type is
%   renamed, so typing by name goes stale.
%
%   The versions are passed in rather than read from the object, because
%   the object is not updated until the table is built.

    arguments
        snapshotFolder (1,1) string
        libraryVersion (1,1) string
        modelVersion (1,1) string
    end

    index = openminds.internal.snapshot.readIndex(snapshotFolder);
    fileInfo = resolveFileInfo(index, libraryVersion, modelVersion);

    relativePaths = erase(string({index.Path})', snapshotFolder + filesep);
    subgroups = resolveSubgroups(relativePaths, fileInfo.TypeName);

    numInstances = cellfun(@numel, {index.Instances})';
    fileIndex = repelem((1:numel(index))', numInstances);

    instanceTable = table(...
        vertcat(index.Instances), ...
        fileInfo.TypeName(fileIndex), ...
        fileInfo.ModuleName(fileIndex), ...
        subgroups(fileIndex), ...
        string({index(fileIndex).Path})', ...
        'VariableNames', instanceTableVariableNames());

    iriSegmentIndex = createIRISegmentIndex(fileInfo);
end

function fileInfo = resolveFileInfo(index, libraryVersion, modelVersion)
% resolveFileInfo - Resolve the type each snapshot file holds
%
%   Output:
%       fileInfo : Table with the type name, module name and IRI path
%       segment for each snapshot file. The type and module are empty for
%       a file whose type the loaded model classes do not declare. Such
%       files are reported in one warning.

    numFiles = numel(index);
    [typeNames, moduleNames] = deal(repmat("", numFiles, 1));
    iriSegments = regexprep(string({index.IRIPrefix}'), '^.*/instances/([^/]+)/$', '$1');

    unresolvedTypeIRIs = strings(0, 1);

    for i = 1:numFiles
        try
            typeEnum = openminds.enum.Types.fromAtType(index(i).Type);
        catch
            unresolvedTypeIRIs(end+1) = index(i).Type; %#ok<AGROW>
            continue
        end

        typeNames(i) = string(typeEnum);
        moduleNames(i) = string(typeEnum.getModule());
    end

    % The library version equals the model version, so a type that the
    % library holds but the loaded classes do not declare has one of two
    % causes: the snapshot is newer than the generated model classes, or
    % MATLAB still holds the classes of a previously selected model version
    % because something in the session references them. The two cannot be
    % told apart here.
    if ~isempty(unresolvedTypeIRIs)
        warning('OPENMINDS:InstanceLibrary:UnresolvedInstanceType', ...
            ['Version "%s" of the openMINDS instance library holds ', ...
            'instances of type(s) that the openMINDS model classes ', ...
            'loaded in this session do not declare: %s. These ', ...
            'instances are listed without a type. Either the library ', ...
            'is ahead of model version "%s", or something in the ', ...
            'session still holds the classes of a model version ', ...
            'selected earlier; clear what holds them, or restart ', ...
            'MATLAB.'], ...
            libraryVersion, summarizeTypeNames(unresolvedTypeIRIs), ...
            modelVersion)
    end

    fileInfo = table(typeNames, moduleNames, iriSegments, ...
        'VariableNames', ["TypeName", "ModuleName", "IRISegment"]);
end

function iriSegmentIndex = createIRISegmentIndex(fileInfo)
% createIRISegmentIndex - Index IRI path segments by type name
%
%   Several snapshot files can hold the same type, so the rows are made
%   unique. Files whose type could not be resolved are left out.

    isResolved = fileInfo.TypeName ~= "";
    iriSegmentIndex = unique( ...
        fileInfo(isResolved, iriSegmentIndexVariableNames()) );
end

function subgroups = resolveSubgroups(relativePaths, typeNames)
% resolveSubgroups - Resolve the subgroup name for each snapshot file
%
%   Instances of one type are sometimes split over several files in one
%   folder, e.g. parcellationEntities/BA-human.json, where BA-human is a
%   subgroup. Other folders hold one type per file, e.g.
%   terminologies/ageCategory.json, where ageCategory is a type and not a
%   subgroup. Neither layout is declared anywhere, so the two are told apart
%   by the resolved types: a file is a subgroup when all the files in its
%   folder hold the same type.

    arguments
        relativePaths (:,1) string
        typeNames (:,1) string
    end

    subgroups = strings(numel(relativePaths), 1);
    subgroups(:) = missing;

    [parentPaths, fileNames] = fileparts(relativePaths);

    for parentPath = unique(parentPaths(parentPaths ~= ""))'
        isChild = parentPaths == parentPath;
        if isscalar(unique(typeNames(isChild)))
            subgroups(isChild) = fileNames(isChild);
        end
    end
end

function variableNames = instanceTableVariableNames()
% instanceTableVariableNames - Columns of the instance table
    variableNames = ["InstanceName", "Type", "Module", "Subgroup", "SnapshotFile"];
end

function variableNames = iriSegmentIndexVariableNames()
% iriSegmentIndexVariableNames - Columns of the IRI segment index
    variableNames = ["IRISegment", "TypeName"];
end

function [instanceTable, iriSegmentIndex] = emptyInstanceTables()
% emptyInstanceTables - The tables of a library with no instances to read
%
%   Returned when a model version has no instances. The tables have their
%   columns and no rows, so callers can filter and index them without
%   special-casing an empty library.

    numColumns = numel(instanceTableVariableNames());
    instanceTable = array2table(strings(0, numColumns), ...
        'VariableNames', instanceTableVariableNames());

    iriSegmentIndex = array2table(strings(0, 2), ...
        'VariableNames', iriSegmentIndexVariableNames());
end

function versionString = normalizeModelVersion(modelVersion)
% normalizeModelVersion - Name a model version the way getModelVersion does
%
%   Formats a model version as openminds.getModelVersion does, e.g.
%   "v3.0". getSingleton compares ModelVersion against
%   openminds.getModelVersion, so the stored value must use the same
%   format.

    versionNumber = openminds.internal.utility.VersionNumber(modelVersion);
    versionNumber.Format = "vX.Y";
    versionString = string(versionNumber);
end

function typeList = summarizeTypeNames(typeIRIs)
% summarizeTypeNames - Name the types of a set of type IRIs for a message
%
%   A version mismatch typically leaves every type of a module unresolved,
%   which is too many names for one warning, so the list is capped.

    MAX_LISTED_TYPES = 10;

    typeNames = unique( regexprep(typeIRIs, ".*/", "") );

    if numel(typeNames) > MAX_LISTED_TYPES
        typeList = strjoin(typeNames(1:MAX_LISTED_TYPES), ', ') + ...
            sprintf(" and %d more", numel(typeNames)-MAX_LISTED_TYPES);
    else
        typeList = strjoin(typeNames, ', ');
    end
end
