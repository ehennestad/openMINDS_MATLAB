function data = readInstance(snapshotFile, instanceName)
% readInstance - The document of one instance from a file of an instance snapshot
%
%   data = openminds.internal.snapshot.readInstance(snapshotFile, instanceName)
%   returns the document of the instance named instanceName, the last
%   segment of its "@id", as a struct with JSON-LD keywords in at_ form.
%
%   A snapshot file holds every instance of an instance folder, up to a few
%   thousand, and a session asks for the same few repeatedly, so each file
%   is decoded once per session.
%
%   See also openminds.internal.snapshot.readIndex

    arguments
        snapshotFile (1,1) string
        instanceName (1,1) string
    end

    persistent documentsByFile
    if isempty(documentsByFile)
        documentsByFile = containers.Map('KeyType', 'char', 'ValueType', 'any');
    end

    fileKey = char(snapshotFile);
    if ~isKey(documentsByFile, fileKey)
        documentsByFile(fileKey) = decodeSnapshotFile(fileKey);
    end

    documentsByName = documentsByFile(fileKey);
    if ~isKey(documentsByName, char(instanceName))
        error('openminds:snapshot:InstanceNotFound', ...
            'The instance snapshot file "%s" holds no instance named "%s".', ...
            snapshotFile, instanceName)
    end
    data = documentsByName(char(instanceName));
end

function documentsByName = decodeSnapshotFile(filePath)
% decodeSnapshotFile - Map the name of each instance of a snapshot file to its document
    documents = openminds.internal.utility.json.decode(fileread(filePath));

    % jsondecode returns a struct array when every document has the same
    % fields, and a cell array otherwise.
    if isstruct(documents)
        documents = num2cell(documents);
    end

    identifiers = string(cellfun(@(document) document.at_id, documents, 'UniformOutput', false));
    instanceNames = regexprep(identifiers, ".*/", "");

    documentsByName = containers.Map(cellstr(instanceNames), documents);
end
