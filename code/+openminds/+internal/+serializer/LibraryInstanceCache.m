classdef (Sealed) LibraryInstanceCache
% LibraryInstanceCache - Library instances built during one read, by identifier
%
%   A document links many nodes to the same instance of the instance
%   library, such as the species of every subject. Building the instance
%   for each link reads the library and assigns every property each
%   time, and link wiring then keeps only the first object built for an
%   identifier. While a read is open, the object built for the first link
%   to an identifier is reused for every later link to it.
%
%   Outside a read nothing is cached, so two instances a user creates
%   from the same name or IRI are separate objects.
%
%   LibraryInstanceCache methods:
%       startRead  - Cache library instances until the returned object is deleted
%       isReadOpen - Whether a read is open
%       lookup     - The instance cached for an identifier, or empty
%       store      - Cache an instance for an identifier
%
%   See also openminds.base.Deserializer, openminds.instanceFromIRI

    methods (Access = private)
        function obj = LibraryInstanceCache()
        end
    end

    methods (Static)
        function endRead = startRead()
        % startRead - Cache library instances until the returned object is deleted
        %
        %   A read inside another read shares the cache of the outer one,
        %   and the cache is cleared when the outer read ends.
            import openminds.internal.serializer.LibraryInstanceCache
            state = LibraryInstanceCache.accessState();
            previousNumReads = state.NumReads;
            state.NumReads = previousNumReads + 1;
            LibraryInstanceCache.accessState(state);
            endRead = onCleanup(@() LibraryInstanceCache.restoreNumReads(previousNumReads));
        end

        function tf = isReadOpen()
        % isReadOpen - Whether a read is open
            state = openminds.internal.serializer.LibraryInstanceCache.accessState();
            tf = state.NumReads > 0;
        end

        function instance = lookup(identifier, className)
        % lookup - The instance cached for an identifier, or empty
        %
        %   Returns empty outside a read, when no instance is cached for
        %   the identifier, or when the cached instance is not of class
        %   className.
            arguments
                identifier (1,1) string
                className (1,1) string
            end
            instance = [];
            state = openminds.internal.serializer.LibraryInstanceCache.accessState();
            if state.NumReads > 0 && isKey(state.Instances, identifier)
                cached = state.Instances(identifier);
                if isa(cached, className)
                    instance = cached;
                end
            end
        end

        function store(identifier, instance)
        % store - Cache an instance for an identifier, if a read is open
        %
        %   identifier is the IRI of the link, which can spell the
        %   instance's own identifier differently, as an IRI of another
        %   schema version does. The instance is then cached for both.
            arguments
                identifier (1,1) string
                instance (1,1) openminds.Node
            end
            state = openminds.internal.serializer.LibraryInstanceCache.accessState();
            if state.NumReads > 0
                % containers.Map is a handle, so the state need not be
                % written back.
                state.Instances(identifier) = instance;
                if ~isKey(state.Instances, instance.id)
                    state.Instances(instance.id) = instance;
                end
            end
        end
    end

    methods (Static, Access = private)
        function state = accessState(newState)
        % accessState - Get, or set and get, the process-wide state
            persistent currentState
            if isempty(currentState)
                currentState = struct("NumReads", 0, ...
                    "Instances", containers.Map("KeyType", "char", "ValueType", "any"));
            end
            if nargin == 1
                currentState = newState;
            end
            state = currentState;
        end

        function restoreNumReads(numReads)
            state = openminds.internal.serializer.LibraryInstanceCache.accessState();
            state.NumReads = numReads;
            if numReads == 0
                state.Instances = containers.Map("KeyType", "char", "ValueType", "any");
            end
            openminds.internal.serializer.LibraryInstanceCache.accessState(state);
        end
    end
end
