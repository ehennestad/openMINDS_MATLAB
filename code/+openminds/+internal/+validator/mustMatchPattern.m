function mustMatchPattern(str, pattern)
% mustMatchPattern - Validates that every string matches a specified pattern.
%
% Syntax:
%   mustMatchPattern(str, pattern)
%
% Input Arguments:
%   str     - The strings to be validated. An empty array is an unset
%             value and passes.
%   pattern - The regular expression pattern that each string must match.
%
% A string that does not match is reported through
% openminds.internal.validator.ValidationContext.reportViolation, which
% raises the error, or records it on the node while
% StructAdapter.fromStruct reads the node with KeepInvalidValues set.

    isValid = all(arrayfun(@(s) ~isempty(regexp(s, pattern, "once")), str));
    if ~isValid
        openminds.internal.validator.ValidationContext.reportViolation( ...
            "OPENMINDS_MATLAB:PropertyValidators:TextDoesNotMatchPattern", ...
            "String must match the following pattern: " + pattern)
    end
end
