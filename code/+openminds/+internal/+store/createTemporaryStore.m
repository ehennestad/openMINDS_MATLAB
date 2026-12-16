function tempStore = createTemporaryStore(savePath, options)
% createTemporaryStore - Create a store for one save to a file or folder
%
%   A path with a file extension gives a FileMetadataStore, and a path
%   without one a FolderMetadataStore. Options are passed to the store.

    arguments
        savePath (1,1) string
        options.ControlledInstances (1,1) string = "embed"
    end

    [~, ~, fileExtension] = fileparts(savePath);

    if fileExtension ~= ""
        tempStore = openminds.internal.FileMetadataStore(savePath, ...
            ControlledInstances=options.ControlledInstances);
    else
        tempStore = openminds.internal.FolderMetadataStore(savePath, ...
            ControlledInstances=options.ControlledInstances);
    end
end
