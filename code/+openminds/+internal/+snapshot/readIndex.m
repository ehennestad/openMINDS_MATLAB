function index = readIndex(snapshotFolder)
% readIndex - The index of an instance snapshot folder
%
%   index = openminds.internal.snapshot.readIndex(snapshotFolder) reads
%   snapshot.json in snapshotFolder and returns its index of files as a
%   struct array with one element per snapshot file and the fields:
%
%       Path      - Full path of the snapshot file
%       Type      - Type IRI the instances of the file declare
%       IRIPrefix - "@id" of the instances up to the last "/"
%       Instances - Names of the instances, the rest of each "@id"
%
%   Each folder's index is read once per session. Every model version has
%   its own snapshot folder, and the folders are shipped with the toolbox,
%   so an index does not change while a session runs.
%
%   The openMINDS_MATLAB pipeline writes the snapshot of each model version
%   into code/generated/resources/<version>/resources/instances.
%
%   See also openminds.internal.snapshot.readInstance

    arguments
        snapshotFolder (1,1) string
    end

    persistent indexByFolder
    if isempty(indexByFolder)
        indexByFolder = containers.Map('KeyType', 'char', 'ValueType', 'any');
    end

    folderKey = char(snapshotFolder);
    if isKey(indexByFolder, folderKey)
        index = indexByFolder(folderKey);
        return
    end

    record = jsondecode(fileread(fullfile(snapshotFolder, "snapshot.json")));
    files = record.files;

    index = struct( ...
        'Path', cellfun(@(p) fullfile(folderKey, p), {files.path}, 'UniformOutput', false), ...
        'Type', {files.type}, ...
        'IRIPrefix', {files.iriPrefix}, ...
        'Instances', cellfun(@string, {files.instances}, 'UniformOutput', false));
    index = reshape(index, [], 1);

    indexByFolder(folderKey) = index;
end
