classdef LinkWiringVisitor < openminds.base.Visitor
% LinkWiringVisitor - Replaces reference stubs with the instances they name
%
%   After a document is parsed, each node is built on its own and its
%   linked properties hold stubs carrying an identifier and nothing else.
%   This visitor walks the instances and swaps each stub for the instance
%   with that identifier, so the separate nodes of a document become one
%   connected graph. A linked node written in place, with its own
%   property values, is swapped for the document node with the same
%   identifier when the document has one of a type the property accepts,
%   so each identifier is one object whatever the order of the nodes.
%
%   A stub naming a controlled instance that is not part of the document
%   is resolved from the local instance library instead. A stub naming an
%   openMINDS instance IRI whose type segment names no type, or whose name
%   the library lacks, is left as it is and recorded in UnresolvedLinks.
%   A link to a controlled term that the library holds is resolved when
%   its node is built. A link to one the library lacks reaches this
%   visitor as a stub, and is wired to the document node with its
%   identifier or recorded in UnresolvedLinks.
%
%   The type of each instance a link names is compared with the types
%   its property accepts before the link is wired. A link to an instance
%   of another type, in the document or in the library, is left as it is
%   and recorded in DisallowedLinks.
%
%   An embedded value written as a link, {"@id": ...}, is left as the
%   reference it was read as and recorded in LinksInEmbeddedProperties.
%
%   A library instance reached through a link can itself hold a link the
%   library cannot resolve. The document does not contain that link, so
%   it is recorded in UnresolvedLibraryLinks under the library instance.
%
%   The visitor also collects, in PatternMismatches, the text values that
%   were kept when the nodes were read although they do not match the
%   pattern of their property.
%
%   See also openminds.base.Deserializer

    properties (SetAccess = private)
        % Links left unwired because the instance they name is of a type
        % the property does not accept. One entry per document node, with
        % one reason per link. A link held by an embedded instance is
        % listed under the document node the instance is embedded in.
        DisallowedLinks = struct('Identifier', {}, 'Reason', {})

        % Links left unwired because they name an openMINDS instance IRI
        % that the instance library cannot resolve. Listed like
        % DisallowedLinks.
        UnresolvedLinks = struct('Identifier', {}, 'Reason', {})

        % Links of library instances that the instance library cannot
        % resolve. One entry per library instance that holds such a link.
        UnresolvedLibraryLinks = struct('Identifier', {}, 'Reason', {})

        % Text values that do not match the pattern of their property,
        % taken from the SchemaViolations of the nodes. Listed like
        % DisallowedLinks. Values of library instances are left out.
        PatternMismatches = struct('Identifier', {}, 'Reason', {})

        % Links that could not be written back to their property, because
        % the assignment raised an error. The property keeps the value it
        % had before wiring. Listed like DisallowedLinks.
        UnwritableLinks = struct('Identifier', {}, 'Reason', {})

        % Links written where a property holds an embedded value. Such a
        % value is kept as a reference with the link's identifier, so the
        % instance lacks the embedded value. Listed like DisallowedLinks.
        LinksInEmbeddedProperties = struct('Identifier', {}, 'Reason', {})
    end

    properties (Access = private)
        % Identifier to instance, for everything in the document
        InstancesById containers.Map

        % Identifiers of the document nodes being visited, innermost last.
        % An embedded instance has a generated identifier that the
        % document does not contain, so its links are reported under the
        % last of these.
        DocumentNodeIds (1,:) string = string.empty

        % Identifiers of the document nodes and library instances being
        % visited, innermost last. The last of these holds the link being
        % wired. It differs from the last of DocumentNodeIds inside a
        % library instance.
        LinkHolderIds (1,:) string = string.empty
    end

    methods
        function obj = LinkWiringVisitor(instances)
            arguments
                instances cell
            end

            obj.InstancesById = containers.Map( ...
                'KeyType', 'char', 'ValueType', 'any');

            for i = 1:numel(instances)
                obj.InstancesById(char(instances{i}.id)) = instances{i};
            end
        end
    end

    methods (Access = protected)
        function children = doForLinkedEdge(obj, parentNode, propertyName, children)
            for i = 1:numel(children)
                [children{i}, isDisallowed] = obj.wireChild(parentNode, propertyName, children{i});

                % A stub left in place has no links to wire, and is not
                % visited. Visiting marks its identifier as visited, so a
                % later stub with that identifier would be swapped for
                % this one: for a disallowed link, the instance of the
                % wrong type; for a link to a node outside the document,
                % a stub of the class built for another property, which
                % a property of a single type refuses.
                if ~isDisallowed && ~children{i}.isReference()
                    children{i} = obj.visit(children{i});
                end
            end
        end

        function children = doForEmbeddedEdge(obj, parentNode, propertyName, children)
        % An embedded instance belongs to the node that holds it, so its
        % edges are expanded without visiting it. A visit would match it
        % with other instances by identifier: an embedded value written
        % as a link, {"@id": ...}, carries the identifier of another node,
        % and whichever of the two was visited first would stand for
        % both, so the result would depend on the order of the nodes.
        % The embedded instance can still hold stubs of its own.

            for i = 1:numel(children)
                if children{i}.isReference()
                    obj.addLinkReason("LinksInEmbeddedProperties", sprintf( ...
                        "the property ""%s"" of %s holds an embedded value, " + ...
                        "but the data links to ""%s""", ...
                        propertyName, class(parentNode), children{i}.id))
                else
                    obj.expandEdges(children{i});
                end
            end
        end

        function node = onVisitNode(obj, node)
            if obj.InstancesById.isKey(char(node.id))
                obj.DocumentNodeIds(end+1) = node.id;
                obj.LinkHolderIds(end+1) = node.id;
            elseif isLibraryInstance(node)
                obj.LinkHolderIds(end+1) = node.id;
            end
        end

        function expandEdges(obj, node)
        % expandEdges - Collect the pattern mismatches of a node, then walk its edges
        %
        %   Every node passes here once, embedded nodes included.

            if ~obj.isInLibraryInstance()
                obj.recordPatternMismatches(node)
            end
            expandEdges@openminds.base.Visitor(obj, node);
        end

        function setEdgeChildren(obj, node, propertyName, children)
        % setEdgeChildren - Write the wired children back to a property
        %
        %   Wiring swaps each child for the instance with its identifier,
        %   so the list has the values it had when the node was read. In
        %   a reading scope, a value that breaks a minItems, maxItems or
        %   uniqueItems rule was kept and recorded in the node's
        %   SchemaViolations then. The assignment is made inside a frame,
        %   so the rule is not checked a second time, and the frame's
        %   records, which repeat that record, are dropped.
        %
        %   An assignment that raises an error is recorded in
        %   UnwritableLinks, and the property keeps its value.

            import openminds.internal.validator.ValidationContext

            if ValidationContext.isReading()
                closeFrame = ValidationContext.openFrame(); %#ok<NASGU>
            end
            try
                setEdgeChildren@openminds.base.Visitor(obj, node, propertyName, children);
            catch exception
                obj.addLinkReason("UnwritableLinks", sprintf( ...
                    "the links of the property ""%s"" of %s could not be " + ...
                    "written back: %s", propertyName, class(node), exception.message))
            end
        end

        function onLeaveNode(obj, node)
            if ~isempty(obj.DocumentNodeIds) && obj.DocumentNodeIds(end) == node.id
                obj.DocumentNodeIds(end) = [];
            end
            if ~isempty(obj.LinkHolderIds) && obj.LinkHolderIds(end) == node.id
                obj.LinkHolderIds(end) = [];
            end
        end
    end

    methods (Access = private)
        function [child, isDisallowed] = wireChild(obj, parentNode, propertyName, child)
        % wireChild - Swap a stub for the instance it names
        %
        %   A node written in place in a linked property is swapped for
        %   the document node with its identifier, if the document has one
        %   of a type the property accepts. Otherwise the node is kept as
        %   it was written.
        %
        %   isDisallowed is true when the stub is kept because the
        %   instance it names is of a type the property does not accept.

            isDisallowed = false;

            if ~child.isReference()
                target = obj.findDocumentNode(child);
                if ~isempty(target) && isAcceptedBy(target, ...
                        string(parentNode.LINKED_PROPERTIES.(propertyName)))
                    child = target;
                end
                return
            end

            [target, lookupError] = obj.findTarget(child);
            if ~isempty(lookupError)
                reason = sprintf("the property ""%s"" of %s links to ""%s"", which the " + ...
                    "instance library cannot resolve: %s", ...
                    propertyName, class(parentNode), child.id, lookupError.message);
                if obj.isInLibraryInstance()
                    obj.addLinkReason("UnresolvedLibraryLinks", reason, obj.LinkHolderIds(end))
                else
                    obj.addLinkReason("UnresolvedLinks", reason)
                end
                return
            end
            if isempty(target)
                return
            end

            acceptedClassNames = string(parentNode.LINKED_PROPERTIES.(propertyName));
            if ~isAcceptedBy(target, acceptedClassNames)
                obj.recordDisallowedLink(parentNode, propertyName, child, target, acceptedClassNames)
                isDisallowed = true;
                return
            end

            child = target;
        end

        function target = findDocumentNode(obj, instance)
        % findDocumentNode - The document node with the identifier of an instance written in place
        %
        %   target is [] when the document has no node with that
        %   identifier, or when the instance is that node.

            identifier = char(instance.id);
            target = [];
            if obj.InstancesById.isKey(identifier)
                documentNode = obj.InstancesById(identifier);
                isSameObject = strcmp(class(documentNode), class(instance)) ...
                    && documentNode == instance;
                if ~isSameObject
                    target = documentNode;
                end
            end
        end

        function [target, lookupError] = findTarget(obj, stub)
        % findTarget - The instance a stub names, or [] if it is not known
        %
        %   lookupError is the error raised when the stub names an
        %   openMINDS instance IRI whose type segment names no type, or
        %   whose name the instance library lacks, and empty otherwise.
        %   Any other error from the lookup is raised.

            identifier = char(stub.id);
            lookupError = MException.empty();

            if obj.InstancesById.isKey(identifier)
                target = obj.InstancesById(identifier);

            % Not part of the document. A controlled instance can still be
            % resolved from the local library; anything else stays a stub
            % for the caller to resolve.
            elseif openminds.utility.isInstanceIRI(stub.id)
                try
                    target = openminds.instanceFromIRI(stub.id);
                catch lookupError
                    unresolvedIdentifiers = [ ...
                        "openMINDS:ParseInstanceIRI:UnresolvedType", ...
                        "openMINDS:HasControlledInstance:UnknownInstanceName"];
                    if ~any(lookupError.identifier == unresolvedIdentifiers)
                        rethrow(lookupError)
                    end
                    target = [];
                end
            else
                target = [];
            end
        end

        function recordDisallowedLink(obj, parentNode, propertyName, stub, target, acceptedClassNames)
        % recordDisallowedLink - Add a link to DisallowedLinks under its document node
        %
        %   The reason names the target by the identifier of the stub,
        %   which is the identifier the link has in the document. An
        %   instance taken from the library for an IRI of another schema
        %   version has the library's identifier instead.

            reason = sprintf("the property ""%s"" of %s links to ""%s"", an " + ...
                "instance of %s. The property accepts: %s", ...
                propertyName, class(parentNode), stub.id, class(target), ...
                strjoin(acceptedClassNames, ', '));
            obj.addLinkReason("DisallowedLinks", reason)
        end

        function tf = isInLibraryInstance(obj)
        % isInLibraryInstance - Whether the node being visited belongs to a library instance
            tf = ~isempty(obj.LinkHolderIds) && ~isempty(obj.DocumentNodeIds) ...
                && obj.LinkHolderIds(end) ~= obj.DocumentNodeIds(end);
        end

        function recordPatternMismatches(obj, node)
        % recordPatternMismatches - Add the values of a node that break a pattern to PatternMismatches

            for violation = node.SchemaViolations
                if violation.Identifier ~= "OPENMINDS_MATLAB:PropertyValidators:TextDoesNotMatchPattern"
                    continue
                end
                value = node.(violation.Property);
                if ~isstring(value)
                    % A violation of an instance built while the property
                    % was assigned; the text is not a value of this node.
                    continue
                end
                obj.addLinkReason("PatternMismatches", sprintf( ...
                    "the property ""%s"" of %s holds ""%s"". %s", ...
                    violation.Property, class(node), strjoin(value, """, """), ...
                    violation.Message))
            end
        end

        function addLinkReason(obj, listName, reason, identifier)
        % addLinkReason - Add a reason to a list under the node it belongs to
        %
        %   listName is the name of one of the public lists of this
        %   class. A list has one entry per node, so the reasons of
        %   several links held by one node are joined. identifier is the
        %   identifier of the node, by default the current document node.

            if nargin < 4
                identifier = obj.DocumentNodeIds(end);
            end
            links = obj.(listName);
            isSameNode = string({links.Identifier}) == identifier;
            if any(isSameNode)
                entry = find(isSameNode, 1);
                links(entry).Reason = links(entry).Reason + "; " + string(reason);
            else
                links(end+1) = struct('Identifier', identifier, 'Reason', string(reason));
            end
            obj.(listName) = links;
        end
    end
end

function tf = isLibraryInstance(node)
% True if the node was taken from the instance library in the open read.

    tf = ~isempty(openminds.internal.serializer.LibraryInstanceCache.lookup( ...
        node.id, class(node)));
end

function tf = isAcceptedBy(instance, acceptedClassNames)
% True if the instance is of one of the classes a linked property accepts.

    tf = any(arrayfun(@(className) isa(instance, className), acceptedClassNames));
end
