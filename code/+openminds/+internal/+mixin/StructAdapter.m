classdef StructAdapter < handle & matlab.mixin.SetGet
%StructAdapter Facility for converting objects to struct
%
%   Inherit from this class to provide your class with methods for
%   converting an object to and from a struct. The options properties of
%   this class can be used to determine what properties to include based on
%   the property attributes.
%
%   Add names of object superclasses in the ExcludeSuperclass property to
%   exclude properties from certain superclasses.

% Todo:
%   - Add filter, i.e propertyIgnoreFilter
%   - Add option to include specific properties

    properties (Hidden) % Options
        IncludeHidden (1,1) logical = false
        IncludeTransient (1,1) logical = false
        IncludeDependent (1,1) logical = false
        IncludePrivate (1,1) logical = false
        ExcludeSuperclass (1,:) cell = {} % Cell array with names of superclasses to exclude (Todo)
    end
    
    properties (SetAccess = protected, Hidden)
        % SchemaViolations - Values that fromStruct kept although they
        % break a rule of the schema. It describes the values as they
        % were read, and assigning a property later does not change it.
        % See fromStruct for the fields.
        SchemaViolations struct = struct("Property", {}, "Identifier", {}, "Message", {})
    end

    properties (Access = private)
        % Cache names of properties that should be included in struct
        PropertyNames_ cell
    end

    properties (Hidden, Dependent)
        PropertyNames
    end

    properties (Constant, Access = private)
        PROPERTY_NAMES_SELF = openminds.internal.mixin.StructAdapter.getOwnPropertyNames()
    end
    
    % Public methods for converting object array to/from struct or table
    methods

        function S = toStruct(obj, recursive)

            if nargin < 2
                recursive = false;
            end
            
            % Todo: Does the following support arrays?

            % Get all values for properties that should be retrieved
            values = get(obj, obj(1).PropertyNames);
            
            % Assign names and values to a struct.
            S = cell2struct(values, obj(1).PropertyNames, 2);

            % Check if any of the properties values are themselved objects
            % of the structAdapter class and convertible to structs
            for iProp = 1:numel(obj(1).PropertyNames)
                thisProp = obj(1).PropertyNames{iProp};
                for jInstance = 1:numel(S) % Account for arrays?
                    if isa( S(jInstance).(thisProp), 'openminds.internal.mixin.StructAdapter' ) && recursive
                        if numel( S(jInstance).(thisProp)) == 0
                            S(jInstance).(thisProp) = struct.empty;
                        else
                            S(jInstance).(thisProp) = S(jInstance).(thisProp).toStruct();
                        end
                    end
                end
            end
        end

        function obj = fromStruct(obj, S, options)
        %fromStruct Populate instance/list of instances from a struct array
        %
        %   obj = fromStruct(obj, S) assigns the fields of each element of S
        %   that name a property of obj. A value the property's validators
        %   reject raises an error.
        %
        %   obj = fromStruct(obj, S, KeepInvalidValues=true) keeps a value
        %   that breaks a rule of the schema, so that data that breaks the
        %   rule can be read. This applies to the rules whose validators
        %   report through
        %   openminds.internal.validator.ValidationContext.reportViolation:
        %   minItems (mustBeMinLength), maxItems (mustBeMaxLength),
        %   uniqueItems (mustBeListOfUniqueItems) and pattern
        %   (mustMatchPattern). Each such value is
        %   recorded in the hidden property SchemaViolations, a struct
        %   array with one element per violation and the string fields:
        %       Property   - name of the property
        %       Identifier - identifier of the error the validator raises
        %                    without the option
        %       Message    - message of that error
        %   Each node read with the option gets a new SchemaViolations;
        %   without it, SchemaViolations is left as it is. Embedded nodes
        %   built by the same call are read the same way and record their
        %   own violations. All other validation is unchanged. Assigning a
        %   property later validates as usual and leaves SchemaViolations
        %   as it is, so the record describes the values as they were read.

            arguments
                obj (1,:) openminds.internal.mixin.StructAdapter
                S (1,:) {mustBeSameLengthAs(S, obj)}
                options.KeepInvalidValues (1,1) logical = false
            end

            import openminds.internal.validator.ValidationContext

            % Embedded nodes are built by their constructors, which take
            % no options, so they read the reading scope instead. The
            % scope ends when endReading is cleared on exit, error or not.
            keepInvalidValues = options.KeepInvalidValues || ValidationContext.isReading();
            if keepInvalidValues
                endReading = ValidationContext.startReading(); %#ok<NASGU>
            end

            numInstances = numel(S);
            allowedPropertyNames = [obj(1).PropertyNames];
            knownFieldNames = [string(allowedPropertyNames), ...
                openminds.internal.utility.jsonLdKeywordFields()];

            for i = 1:numInstances
                C = struct2cell(S(i));
                fieldNames = reshape(string(fieldnames(S(i))), 1, []);

                % A property whose schema name is not a valid MATLAB
                % identifier arrives under the spelling jsondecode gives
                % that name, not under the property name. Only a field
                % that names no property or keyword can be such a
                % spelling, and describing the type costs a registry
                % lookup per instance, so the type is described only then.
                if ~all(ismember(fieldNames, knownFieldNames))
                    metaType = openminds.introspection.fromClassName(class(obj));
                    fieldNames = metaType.getPropertyNamesFromFieldNames(fieldNames);
                end

                [fieldNames, iA] = intersect(cellstr(fieldNames), allowedPropertyNames, 'stable');

                propertyValues = C(iA);

                % A list that mixes nulls with objects or text decodes to a
                % cell that holds [] for each null. A null names no value,
                % so it is left out of the list.
                isCell = cellfun(@iscell, propertyValues);
                propertyValues(isCell) = cellfun(@removeNulls, ...
                    propertyValues(isCell), UniformOutput=false);

                % An empty value (a decoded null) is not set, because an
                % empty value of another type cannot be assigned to every
                % property. Empty text ('', a decoded "") is a value, and
                % is set on a text property.
                isTextProperty = cellfun(@(name) isstring(obj(i).(name)), fieldNames(:));
                keep = cellfun(@(c) ~isempty(c), propertyValues(:)) ...
                    | (cellfun(@ischar, propertyValues(:)) & isTextProperty);
                propertyNames = fieldNames(keep);
                propertyValues = propertyValues(keep);

                % An embedded or linked value arrives as a struct, a struct
                % array, or, for a list whose elements do not share the
                % same fields, a cell of structs. It is built into an
                % instance of the property's class here rather than
                % converted on assignment, because a conversion that fails
                % raises MATLAB:validation:UnableToConvert in place of the
                % error of the class constructor, which names the rule
                % the value breaks.
                isStructValue = cellfun(@(c) isstruct(c) ...
                    || (iscell(c) && all(cellfun(@isstruct, c))), propertyValues);

                violations = emptyViolations();
                for iProp = 1:numel(propertyNames)
                    % The frame is opened before the value is built, so
                    % that a violation of a node built without fromStruct
                    % (a controlled term from the instance library) is
                    % recorded for this property.
                    if keepInvalidValues
                        closeFrame = ValidationContext.openFrame();
                    end

                    value = propertyValues{iProp};
                    if isStructValue(iProp)
                        instances = buildPropertyValue(obj(i), propertyNames{iProp}, value);
                        if ~isempty(instances)
                            value = instances;
                        end
                    end
                    set(obj(i), propertyNames{iProp}, value);

                    if keepInvalidValues
                        violations = [violations, recordsToViolations( ...
                            propertyNames{iProp}, ValidationContext.frameRecords())]; %#ok<AGROW>
                        delete(closeFrame)
                    end
                end
                if keepInvalidValues
                    obj(i).SchemaViolations = violations;
                end

                identifier = []; % Todo: Should be handled by serializer
                if isfield(S, 'at_id') % Not present for embedded values
                    identifier = S(i).at_id;
                elseif isfield(S, 'x_id') % Not present for embedded values
                    identifier = S(i).x_id;
                end

                if ~isempty(identifier)
                    obj(i).assignInstanceId( identifier );
                end
            end

            if ~nargout
                clear obj
            end
        end
    
        function T = toTable(obj)
            S = obj.toStruct();
            T = struct2table(S, 'AsArray', true);
        end

        function fromTable(obj, T)
            S = table2struct(T);
            obj.fromStruct(S)
        end
    end
    
    methods (Access = protected)
        function instances = instancesFromStructs(obj, propertyName, structs)
        % instancesFromStructs - Build structs into an instance of a property's class
        %
        %   structs is a struct array or a cell of structs. Returns what
        %   the constructor of the class the property is declared with
        %   makes of them, or empty when the property has no declared
        %   class or the class is neither an openMINDS type nor a mixed
        %   type set. The constructor is called as a conversion on
        %   assignment would call it, with one exception: the
        %   constructor of an openMINDS type is called once for each
        %   element of a cell, because it does not take a cell.

            arguments
                obj (1,1) openminds.internal.mixin.StructAdapter
                propertyName (1,1) string
                structs {mustBeStructOrCellOfStructs}
            end

            instances = [];
            metaProperty = findprop(obj, propertyName);
            if isempty(metaProperty) || isempty(metaProperty.Validation) ...
                    || isempty(metaProperty.Validation.Class)
                return
            end

            propertyClass = metaProperty.Validation.Class;
            className = propertyClass.Name;
            if propertyClass <= ?openminds.base.ControlledTerm
                instances = buildControlledTerms(className, structs);
            elseif propertyClass <= ?openminds.Node
                if iscell(structs)
                    built = cellfun(@(s) feval(className, s), structs, UniformOutput=false);
                    instances = [built{:}];
                else
                    instances = feval(className, structs);
                end
            elseif propertyClass <= ?openminds.base.MixedTypeSet
                instances = feval(className, structs);
            end
        end
    end

    % Set/get methods
    methods
        
        function set.IncludeHidden(obj, newValue)
            obj.IncludeHidden = newValue;
            obj.updatePropertyNames()
        end
                
        function set.IncludeTransient(obj, newValue)
            obj.IncludeTransient = newValue;
            obj.updatePropertyNames()
        end

        function set.IncludeDependent(obj, newValue)
            obj.IncludeDependent = newValue;
            obj.updatePropertyNames()
        end

        function set.IncludePrivate(obj, newValue)
            obj.IncludePrivate = newValue;
            obj.updatePropertyNames()
        end
        
        function propertyNames = get.PropertyNames(obj)
            if isempty(obj.PropertyNames_)
                propertyNames = initializePropertyNames(obj);
            else
                propertyNames = obj.PropertyNames_;
            end
        end
    end
    
    % Methods for updating list of property names
    methods (Access = private)
        
        function propertyNames = initializePropertyNames(obj)
        %initializePropertyNames Build the cached list of property names
            obj.PropertyNames_ = obj.listPropertyNames();
            propertyNames = obj.PropertyNames_;
        end

        function updatePropertyNames(obj)
        %updatePropertyNames Update the list of cached property names
        %
        %   The list is built on first use, so an object whose list has
        %   not been built yet is left as it is.
            if isempty(obj.PropertyNames_); return; end
            obj.PropertyNames_ = obj.listPropertyNames();
        end

        function propertyNames = listPropertyNames(obj)
        %listPropertyNames Names of the properties to include, by the options
        %
        %   With every option at its default the list depends only on the
        %   class, and it is kept per class for the session: building it
        %   from the metaclass takes longer than creating an instance, and
        %   reading a collection creates thousands of instances. A class
        %   is redefined when another model version is selected, so a kept
        %   list is used only while its class definition is the one in use.

            persistent namesByClass
            if isempty(namesByClass)
                namesByClass = containers.Map('KeyType', 'char', 'ValueType', 'any');
            end

            mc = metaclass(obj);

            if obj.IncludeHidden || obj.IncludeTransient ...
                    || obj.IncludeDependent || obj.IncludePrivate
                propertyNames = obj.selectPropertyNames(mc);
                return
            end

            if isKey(namesByClass, mc.Name)
                entry = namesByClass(mc.Name);
                if isvalid(entry.MetaClass) && entry.MetaClass == mc
                    propertyNames = entry.Names;
                    return
                end
            end

            propertyNames = obj.selectPropertyNames(mc);
            namesByClass(mc.Name) = struct('MetaClass', mc, 'Names', {propertyNames});
        end

        function propertyNames = selectPropertyNames(obj, mc)
        %selectPropertyNames Select the property names of a class by the options
            classPropertyList = mc.PropertyList;

            % Get all property names
            propertyNames = {classPropertyList.Name};

            % Exclude all properties that are members of the StructAdapter
            % class.
            [propertyNames, keep] = setdiff(propertyNames, obj.PROPERTY_NAMES_SELF);
            classPropertyList = classPropertyList(keep);

            isHidden = [ classPropertyList.Hidden ];
            isTransient = [ classPropertyList.Transient ];
            isDependent = [ classPropertyList.Dependent ];

            isPrivateGet = ~contains({classPropertyList.GetAccess}, 'public');
            isPrivateSet = ~contains({classPropertyList.SetAccess}, 'public');
            
            % Todo: Refine this
            isPrivate = isPrivateGet | isPrivateSet;

            keep = true(1, numel(propertyNames));

            if ~obj.IncludeHidden
                keep(isHidden) = false;
            end

            if ~obj.IncludeTransient
                keep(isTransient) = false;
            end

            if ~obj.IncludeDependent
                keep(isDependent) = false;
            end

            if ~obj.IncludePrivate
                keep(isPrivate) = false;
            end

            propertyNames = propertyNames(keep);
        end
    end
    
    methods (Static, Access = private)
        function propertyNames = getOwnPropertyNames()
        %getOwnPropertyNames Get list of property names for this superclass
            mc = meta.class.fromName('openminds.internal.mixin.StructAdapter');
            propertyNames = {mc.PropertyList.Name};
        end
    end
end

function violations = emptyViolations()
    violations = struct("Property", {}, "Identifier", {}, "Message", {});
end

function violations = recordsToViolations(propertyName, records)
% recordsToViolations - Turn the records of a frame into violations of a property
    violations = emptyViolations();
    for iRecord = 1:numel(records)
        violations(iRecord) = struct( ...
            "Property", string(propertyName), ...
            "Identifier", records(iRecord).Identifier, ...
            "Message", records(iRecord).Message);
    end
end

function mustBeSameLengthAs(S, obj)
%MUSTBESAMELENGTHAS Validate that S has same length as obj
%   Throws an error if the number of elements in S and obj differ.
    if ~isequal(numel(S), numel(obj))
        error("mustBeSameLengthAs:DimensionMismatch", ...
            "The length of struct array must be the same length as the object array.\n" + ...
            "Got %d and %d.", numel(S), numel(obj));
    end
end

function instances = buildPropertyValue(obj, propertyName, structs)
% buildPropertyValue - Build structs into a property's class, naming the property on failure
%
%   The constructor's error names the rule the value breaks but not the
%   property, which a reader of a document needs to find the value. The
%   error is raised again with the property name in front of its message
%   and the same identifier, and the original error as its cause.

    try
        instances = obj.instancesFromStructs(propertyName, structs);
    catch cause
        exception = MException(cause.identifier, "%s: %s", propertyName, cause.message);
        throw(exception.addCause(cause))
    end
end

function terms = buildControlledTerms(className, structs)
% buildControlledTerms - Build structs into controlled terms, one per element
%
%   A link to a library instance, a struct that holds only JSON-LD
%   keywords and an instance IRI, takes the term already built for that
%   IRI in the same read, if there is one. See
%   openminds.internal.serializer.LibraryInstanceCache.

    import openminds.internal.serializer.LibraryInstanceCache

    if isstruct(structs)
        structs = num2cell(structs);
    end
    terms = cell(1, numel(structs));
    for i = 1:numel(structs)
        structure = structs{i};
        identifier = libraryLinkIdentifier(structure);
        if identifier ~= ""
            terms{i} = LibraryInstanceCache.lookup(identifier, className);
        end
        if isempty(terms{i})
            terms{i} = feval(className, structure);
            if identifier ~= "" && ~terms{i}.isReference()
                LibraryInstanceCache.store(identifier, terms{i});
            end
        end
    end
    terms = [terms{:}];
end

function identifier = libraryLinkIdentifier(structure)
% libraryLinkIdentifier - The instance IRI a struct links to, or "" when it is not such a link
    identifier = "";
    isLink = all(ismember(string(fieldnames(structure)), ...
        openminds.internal.utility.jsonLdKeywordFields()));
    if isLink
        candidate = openminds.internal.utility.getStructIdentifier(structure);
        if isscalar(candidate) && openminds.utility.isInstanceIRI(candidate)
            identifier = candidate;
        end
    end
end

function values = removeNulls(values)
% Remove the elements of a decoded list that are decoded nulls (0x0 double).
% Empty text ('', a decoded "") is a value and is kept.
    isNull = cellfun(@(value) isa(value, "double") && isempty(value), values);
    values(isNull) = [];
end

function mustBeStructOrCellOfStructs(value)
    if ~(isstruct(value) || (iscell(value) && all(cellfun(@isstruct, value))))
        error("OPENMINDS_MATLAB:StructAdapter:NotStructs", ...
            "Value must be a struct array or a cell of structs.")
    end
end
