classdef InstanceResolver < openminds.interface.LinkResolver
% InstanceResolver - Resolves openMINDS controlled instances from the local library

    properties (Constant)
        IRIPrefix = openminds.constant.BaseIRI("v1") + "/instances" % Todo: get from constant
    end

    methods
        function instance = resolveNode(~, instance)
            arguments
                ~
                instance (1,1) openminds.Node
            end

            [typeEnum, instanceName] = openminds.utility.parseInstanceIRI(instance.id);
            instances = openminds.internal.listControlledInstances(typeEnum);

            isMatch = instances.InstanceName == string(instanceName);
            if ~any(isMatch)
                error('openMINDS:LinkResolver:InstanceNotFound', ...
                    'Could not find data for instance with IRI "%s"', instance.id)
            end

            data = openminds.internal.snapshot.readInstance( ...
                instances.SnapshotFile(find(isMatch, 1)), instanceName);
            instance.fromStruct(data);
        end

        function tf = canResolve(~, IRI)
        % canResolve - Check whether this resolver can resolve an IRI
            arguments
                ~
                IRI (1,1) string
            end
            tf = startsWith(IRI, openminds.constant.BaseIRI("v1") + "/instances") || ...
                startsWith(IRI, openminds.constant.BaseIRI("v4") + "/instances");
        end
    end
end
