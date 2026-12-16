function [versionNumber, versionName] = getSelectedModelVersion(refresh)
% getSelectedModelVersion - Return the model version on the search path
%
%   [versionNumber, versionName] = openminds.internal.getSelectedModelVersion()
%   returns the selected model version as a VersionNumber with the format
%   "vX.Y", and as a string such as "v5.0" or "latest".
%
%   openminds.internal.getSelectedModelVersion(true) reads the search path
%   again before returning. openminds.selectModelVersion calls it this way
%   after changing the path.
%
%   The selected version is the one whose generated folders are on the
%   search path. Reading and splitting the path takes about a millisecond,
%   and the version is read for every controlled term and every type
%   lookup, so the result is kept and read again from the path at most once
%   a second. The path can also be changed without selectModelVersion, for
%   example by restoring a saved path, which the one-second limit covers.
%
%   See also openminds.getModelVersion, openminds.selectModelVersion

    arguments
        refresh (1,1) logical = false
    end

    persistent lastTic cachedVersionNumber cachedVersionName
    if isempty(lastTic)
        lastTic = uint64(0);
    end

    if refresh || toc(lastTic) > 1
        selectedVersion = readVersionFromPath();
        cachedVersionNumber = openminds.internal.utility.VersionNumber(selectedVersion);
        cachedVersionNumber.Format = "vX.Y";
        % Converting a VersionNumber to text takes tens of microseconds, so
        % the text form is kept with the number.
        cachedVersionName = string(cachedVersionNumber);
        lastTic = tic();
    end

    versionNumber = cachedVersionNumber;
    versionName = cachedVersionName;
end

function versionName = readVersionFromPath()
% readVersionFromPath - Name of the model version whose folders are on the path
%
%   A version contributes several path entries, so the version names are
%   reduced to the distinct ones before they are counted.

    generatedFolder = string(openminds.internal.constants.Paths.GeneratedFolder) + filesep;
    pathEntries = string( strsplit(path, pathsep) );

    pathEntries = pathEntries(startsWith(pathEntries, generatedFolder));
    versionNames = extractAfter(pathEntries, strlength(generatedFolder));
    versionNames = unique( extractBefore(versionNames + filesep, filesep) );

    if isempty(versionNames)
        error('openMINDS:NoModelVersionOnPath', ...
            ['No openMINDS model version is on the search path. ', ...
             'Call openminds.startup to select one.'])
    end

    if numel(versionNames) > 1
        warning('openMINDS:MultipleModelVersionsOnPath', ...
            ['Multiple openMINDS model versions are on the search path: ', ...
            '%s. Types have the same names in every version, so they ', ...
            'conflict. Call openminds.selectModelVersion to put one ', ...
            'model version, and only that one, on the search path.'], ...
            strjoin(versionNames, ', '));
    end

    versionName = versionNames(1);
end
