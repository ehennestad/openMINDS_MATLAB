function instance = instanceFromIRI(IRI)
% instanceFromIRI - Create an instance from an openMINDS IRI
%
% Syntax:
%   instance = openminds.instanceFromIRI(IRI) Creates an instance based on the
%   provided openMINDS IRI.
%
% Input Arguments:
%   IRI - A scalar string representing an openMINDS instance IRI.
%
% Output Arguments:
%   instance - A metadata instance corresponding to the given IRI.
%
%   Raises openMINDS:ParseInstanceIRI:UnresolvedType when the IRI names no
%   type, and openMINDS:HasControlledInstance:UnknownInstanceName when the
%   instance library has no instance of that name, including when the
%   library has no instances of that type at all.
%
% Example:
%
%  IRI = "https://openminds.ebrains.eu/instances/biologicalSex/male";
%  instance = openminds.instanceFromIRI(IRI)
%
%  instance =
%
%    BiologicalSex (https://openminds.om-i.org/types/BiologicalSex) with properties:
%
%                       definition: "Biological sex that produces sperm cells (spermatozoa)."
%                      description: "A male organism typically has the capacity to produce relatively small, usually mobile gametes (reproductive cells), called sperm cells (or spermatozoa). In the process of fertilization, these sperm cells fuse with a larger, usually immobile female gamete, called egg cell (or ovum)."
%               interlexIdentifier: "http://uri.interlex.org/base/ilx_0106489"
%               knowledgeSpaceLink: ""
%                             name: "male"
%      preferredOntologyIdentifier: "http://purl.obolibrary.org/obo/PATO_0000384"
%                          synonym: [1×0 string]
%
%    Required Properties: name

    arguments
        IRI (1,1) string {openminds.mustBeOpenMINDSIRI}
    end

    [typeEnum, instanceName] = openminds.utility.parseInstanceIRI(IRI);

    % During a read, the instance built for an earlier link to this IRI
    % is reused.
    instance = openminds.internal.serializer.LibraryInstanceCache.lookup(IRI, typeEnum.ClassName);
    if ~isempty(instance)
        return
    end

    if contains(typeEnum.ClassName, "controlledterms")
        try
            instance = feval(typeEnum.ClassName, IRI);
        catch exception
            if exception.identifier ~= "openMINDS:ControlledTerm:UnknownInstanceName"
                rethrow(exception)
            end
            error("openMINDS:HasControlledInstance:UnknownInstanceName", ...
                "Could not find data for instance of type ""%s"" with name ""%s""", ...
                string(typeEnum), instanceName)
        end
    elseif hasLibraryInstances(typeEnum.ClassName)
        fcnStr = sprintf('%s.fromName', typeEnum.ClassName);
        instance = feval(fcnStr, instanceName);
    else
        % Library documents link to IRIs of types the library holds no
        % instances of, such as instances/singleColor/#FF00FF.
        error("openMINDS:HasControlledInstance:UnknownInstanceName", ...
            "The instance library has no instances of type ""%s"", so it " + ...
            "has none named ""%s"".", string(typeEnum), instanceName)
    end
    openminds.internal.serializer.LibraryInstanceCache.store(IRI, instance);
end

function tf = hasLibraryInstances(className)
% hasLibraryInstances - Whether instances of a class can come from the instance library
    tf = meta.class.fromName(className) <= ?openminds.internal.mixin.HasControlledInstance;
end
