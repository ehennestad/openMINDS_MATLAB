function validVersions = listModelVersions()
% listModelVersions - Versions of the openMINDS model this toolbox has type classes for

    % The generated folders are part of the installed toolbox and do not
    % change while it is in use. Model versions are validated for every
    % controlled term, so the folder is listed once.
    persistent cachedVersions
    if isempty(cachedVersions)
        generatedFolder = openminds.internal.constants.Paths.GeneratedFolder;
        L = dir(generatedFolder);
        L(startsWith({L.name}, '.') | ~[L.isdir]) = [];
        cachedVersions = cellstr({L.name});
    end
    validVersions = cachedVersions;
end
