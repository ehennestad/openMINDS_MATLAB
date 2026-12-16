function data = getControlledInstance(instanceName, typeName, versionNumber)
% getControlledInstance - Read the document of a controlled term from the instance snapshot
%
%   data = openminds.internal.getControlledInstance(instanceName, typeName)
%   returns the document of the instance named instanceName of the type
%   typeName, such as "Species", in the instance snapshot of the selected
%   model version, as a struct with JSON-LD keywords in at_ form.
%
%   data = openminds.internal.getControlledInstance(..., versionNumber)
%   reads the snapshot of the model version versionNumber instead.
%
%   The snapshot of each model version is shipped with the toolbox, under
%   code/generated/resources/<version>/resources/instances.
%
%   See also openminds.internal.snapshot.readIndex,
%   openminds.internal.snapshot.readInstance

    arguments
        instanceName (1,1) string
        typeName (1,1) string
        % Untyped: see resolveModelVersion below
        versionNumber = missing
    end

    versionName = string(resolveModelVersion(versionNumber));
    snapshotFolder = fullfile(openminds.internal.constants.Paths.GeneratedFolder, ...
        versionName, "resources", "instances");

    index = openminds.internal.snapshot.readIndex(snapshotFolder);
    isOfType = endsWith(string({index.Type}), "/" + typeName);
    holdsInstance = isOfType;
    holdsInstance(isOfType) = cellfun(@(names) any(names == instanceName), ...
        {index(isOfType).Instances});

    if ~any(holdsInstance)
        error('openminds:getControlledInstance:InstanceNotFound', ...
            'The instance snapshot of model version "%s" holds no %s named "%s".', ...
            versionName, typeName, instanceName)
    end

    data = openminds.internal.snapshot.readInstance( ...
        index(find(holdsInstance, 1)).Path, instanceName);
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
