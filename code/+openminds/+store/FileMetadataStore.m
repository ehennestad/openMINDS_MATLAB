classdef FileMetadataStore < openminds.interface.MetadataStore
% FileMetadataStore - Metadata store implementation for single metadata files
%
% This class handles saving and loading openMINDS Collections to/from
% a single metadata file using a configurable serializer.
%
% Saving an instance also saves every instance reachable from it through
% links and embeddings, as nodes of the same file, because a reference to
% a node that is not in the file could not be followed when it is loaded
% again.
%
% USAGE:
%   store = openminds.store.FileMetadataStore("metadata.jsonld");
%   store.save(instances);
%   loadedInstances = store.load();
%
%   collection = openminds.Collection.fromStore(store);  % Has the nodes of store
%   collection.save()

    properties (SetAccess = immutable)
        Location (1,1) string  % File path for saving/loading

        % ControlledInstances - Whether controlled instances get documents
        %   "embed" (default) writes a document for each controlled
        %   instance, so the output can be read without the openMINDS
        %   instance library. "reference" leaves them out: links to them
        %   are written as their identifiers, which a reader resolves from
        %   the library.
        ControlledInstances (1,1) string
    end

    methods
        function obj = FileMetadataStore(filePath, options)
            arguments
                filePath (1,1) string
                options.Serializer = []
                options.PrettyPrint (1,1) logical = true
                options.PropertyNameSyntax (1,1) string {mustBeMember(options.PropertyNameSyntax, ["compact","expanded"])} = "compact"
                options.IncludeEmptyProperties (1,1) logical = false
                options.IncludeIdentifier (1,1) logical = true
                options.ControlledInstances (1,1) string ...
                    {mustBeMember(options.ControlledInstances, ["embed", "reference"])} = "embed"
            end
            
            % Call parent constructor
            obj = obj@openminds.interface.MetadataStore();
            
            % Set immutable location
            obj.Location = filePath;
            obj.ControlledInstances = options.ControlledInstances;
            
            % Create JsonLdSerializer if not provided. The store flattens
            % the graph itself, so the serializer does not need to recurse
            % into links, and recursion depth is not configurable here.
            if isempty(options.Serializer)
                obj.Serializer = openminds.internal.serializer.JsonLdSerializer(...
                    'RecursionDepth', 0, ...
                    'PrettyPrint', options.PrettyPrint, ...
                    'PropertyNameSyntax', options.PropertyNameSyntax, ...
                    'IncludeEmptyProperties', options.IncludeEmptyProperties, ...
                    'IncludeIdentifier', options.IncludeIdentifier, ...
                    'OutputMode', 'single');
            else
                obj.Serializer = options.Serializer;
            end
        end
    end

    methods
        function filePath = save(obj, instances, options)
        % save - Save openMINDS instances to a single file
        %
        %   filePath = save(obj, instances)
        %   filePath = save(obj, instances, options)
        %
        %   PARAMETERS:
        %   -----------
        %   instances : openminds.Node, cell array, or openminds.Collection
        %       Instance(s) to save
        %   options : struct (optional)
        %       Additional options (implementation-specific)
        %
        %   RETURNS:
        %   --------
        %   filePath : string
        %       Path to the created file

            arguments
                obj (1,1) openminds.store.FileMetadataStore
                instances % openminds.Node, cell array, or openminds.Collection
                options struct = struct() %#ok<INUSA>
            end

            instances = openminds.internal.store.listNodesToSave( ...
                instances, obj.ControlledInstances);

            % Serialize instances
            serializedContent = obj.Serializer.serialize(instances);
            
            % Ensure directory exists
            [folder, ~, ~] = fileparts(obj.Location);
            if folder ~= "" && ~isfolder(folder)
                mkdir(folder);
            end
            
            % Write to file
            openminds.internal.utility.filewrite(obj.Location, serializedContent);
            
            % Return the file path
            filePath = obj.Location;
        end
        
        function instances = load(obj, options)
        % load - Load openMINDS instances from a metadata file
        %
        %   instances = load(obj)
        %   instances = load(obj, options)
        %
        %   PARAMETERS:
        %   -----------
        %   options : struct (optional)
        %       Additional options (implementation-specific)
        %
        %   RETURNS:
        %   --------
        %   instances : cell array
        %       Cell array of openminds.Node instances
            
            arguments
                obj (1,1) openminds.store.FileMetadataStore
                options struct = struct() %#ok<INUSA>
            end
            
            if ~isfile(obj.Location)
                error('openminds:FileMetadataStore:FileNotFound', ...
                    'File not found: %s', obj.Location);
            end
            
            % Use the existing loadInstances functionality
            instances = openminds.internal.store.loadInstances(obj.Location);
        end
    end
end
