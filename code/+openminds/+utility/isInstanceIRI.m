function tf = isInstanceIRI(name)
% isInstanceIRI Check if a name represents an openMINDS instance IRI
%
%   tf = openminds.utility.isInstanceIRI(name) returns true if the
%   input `name` is a valid openMINDS instance IRI, and false otherwise. This
%   function verifies if `name` meets the conditions to be identified as an
%   instance IRI by:
%
%       1. Checking that it starts with an openMINDS base IRI, of either
%          namespace, followed by a slash.
%       2. Checking that the first segment of the path is "instances".
%
%   Input:
%       name - A string containing the IRI to be validated as an instance.
%
%   Output:
%       tf - A logical value (true or false) indicating whether `name` is a
%            valid openMINDS instance IRI.
%
%   Example:
%       instanceIRI = "https://openminds.om-i.org/instances/ageCategory/adolescent"
%       tf = openminds.utility.isInstanceIRI(instanceIRI);
%
%   See also: openminds.constant.BaseIRI

    % The IRI is compared as text rather than parsed with matlab.net.URI,
    % which takes about a millisecond. Documents are checked IRI by IRI
    % while they are read.
    name = string(name);
    tf = false;

    if startsWith(name, openminds.constant.BaseIRI(4) + "/")
        baseIRI = openminds.constant.BaseIRI(4);
    elseif startsWith(name, openminds.constant.BaseIRI(3) + "/")
        baseIRI = openminds.constant.BaseIRI(3);
    else
        return
    end

    % Empty segments come from repeated slashes or a trailing slash, and
    % name nothing.
    pathSegments = split(extractAfter(name, strlength(baseIRI)), "/");
    pathSegments(pathSegments == "") = [];

    tf = ~isempty(pathSegments) && pathSegments(1) == "instances";
end
