function nodes = listNodesToSave(instances, controlledInstances)
% listNodesToSave - List the nodes a store writes for the given instances
%
%   nodes = openminds.internal.store.listNodesToSave(instances) returns,
%   as a cell array, every node reachable from instances through links
%   and embeddings, the instances included. A reference to a node that is
%   not written could not be followed when the output is loaded again.
%
%   nodes = openminds.internal.store.listNodesToSave(instances, "reference")
%   leaves out the controlled instances, whose identifiers a reader
%   resolves from the openMINDS instance library.
%
%   instances is an openminds.Node array, a cell array of nodes or an
%   openminds.Collection. A new collection does the flattening, so a
%   collection passed in is left as it was.

    arguments
        instances
        controlledInstances (1,1) string ...
            {mustBeMember(controlledInstances, ["embed", "reference"])} = "embed"
    end

    if isa(instances, "openminds.Collection")
        instances = instances.getAll();
    elseif ~iscell(instances)
        instances = num2cell(instances);
    end
    nodes = openminds.Collection(instances{:}).getAll();

    if controlledInstances == "reference"
        isControlledInstance = cellfun( ...
            @(node) openminds.utility.isInstanceIRI(node.id), nodes);
        nodes = nodes(~isControlledInstance);
    end
end
