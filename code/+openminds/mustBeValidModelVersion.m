function mustBeValidModelVersion(version)
%mustBeValidModelVersion Validate that a version names an installed openMINDS model version
    arguments
        version (1,1) openminds.internal.utility.VersionNumber
    end

    % Allow missing version specification
    if ismissing(version); return; end

    validVersions = openminds.internal.listModelVersions();
    version.Format = 'vX.Y';

    % A listed version is recognised by its text form, which is much faster
    % than comparing VersionNumber objects. The folder names carry no patch
    % or build number, so a version with one is never listed.
    % validateVersion runs only for an unlisted version, to raise the error.
    isListed = version.Patch == 0 && version.Build == 0 ...
        && any(strcmp(char(version), validVersions));
    if ~isListed
        version.validateVersion(version, validVersions{:})
    end
end
