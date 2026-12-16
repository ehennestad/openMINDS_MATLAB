classdef SoftwareVersion < openminds.Node
%SoftwareVersion - No description available.
%
%   PROPERTIES:
%
%   accessibility          : (1,1) <a href="matlab:help openminds.controlledterms.ProductAccessibility" style="font-weight:bold">ProductAccessibility</a>
%                            Add the accessibility of the data for this research product version.
%
%   applicationCategory    : (1,:) <a href="matlab:help openminds.controlledterms.SoftwareApplicationCategory" style="font-weight:bold">SoftwareApplicationCategory</a>
%                            Add all categories to which this software version belongs.
%
%   copyright              : (1,1) <a href="matlab:help openminds.core.data.Copyright" style="font-weight:bold">Copyright</a>
%                            Add the copyright information of this research product version.
%
%   custodian              : (1,:) <a href="matlab:help openminds.core.actors.Organization" style="font-weight:bold">Organization</a>, <a href="matlab:help openminds.core.actors.Person" style="font-weight:bold">Person</a>
%                            Add one or several custodians (person or organization) that are responsible for this research product version.
%
%   description            : (1,1) string
%                            If necessary, enter a version specific description (abstract) for this research product version (max. 2000 characters, incl. spaces; no references). If left blank, the research product version will inherit the 'description' of it's corresponding research product.
%
%   developer              : (1,:) <a href="matlab:help openminds.core.actors.Organization" style="font-weight:bold">Organization</a>, <a href="matlab:help openminds.core.actors.Person" style="font-weight:bold">Person</a>
%                            If necessary, add one or several developers (person or organization) that contributed to the code implementation of this software version. Note that these developers will overwrite the once provided in the software product this version belongs to.
%
%   device                 : (1,:) <a href="matlab:help openminds.controlledterms.OperatingDevice" style="font-weight:bold">OperatingDevice</a>
%                            Add all hardware devices compatible with this software version.
%
%   digitalIdentifier      : (1,1) <a href="matlab:help openminds.core.miscellaneous.DOI" style="font-weight:bold">DOI</a>, <a href="matlab:help openminds.core.miscellaneous.SWHID" style="font-weight:bold">SWHID</a>
%                            Add the globally unique and persistent digital identifier of this research product version.
%
%   feature                : (1,:) <a href="matlab:help openminds.controlledterms.SoftwareFeature" style="font-weight:bold">SoftwareFeature</a>
%                            Add all distinguishing characteristics of this software version (e.g. performance, portability, or functionality).
%
%   fullDocumentation      : (1,1) <a href="matlab:help openminds.core.data.File" style="font-weight:bold">File</a>, <a href="matlab:help openminds.core.miscellaneous.DOI" style="font-weight:bold">DOI</a>, <a href="matlab:help openminds.core.miscellaneous.URL" style="font-weight:bold">URL</a>
%                            Add the DOI, file or URL that points to a full documentation of this research product version.
%
%   fullName               : (1,1) string
%                            If necessary, enter a version specific descriptive full name (title) for this research product version. If left blank, the research product version will inherit the 'fullName' of it's corresponding research product.
%
%   funding                : (1,:) <a href="matlab:help openminds.core.miscellaneous.Funding" style="font-weight:bold">Funding</a>
%                            Add all funding information of this research product version.
%
%   hasComponent           : (1,:) <a href="matlab:help openminds.core.products.SoftwareVersion" style="font-weight:bold">SoftwareVersion</a>
%                            Add all software versions that supplement this software version.
%
%   homepage               : (1,1) <a href="matlab:help openminds.core.miscellaneous.URL" style="font-weight:bold">URL</a>
%                            Add the uniform resource locator (URL) to the homepage of this research product version.
%
%   howToCite              : (1,1) string
%                            Enter the preferred citation text for this research product version. Leave blank if citation text can be extracted from the assigned digital identifier.
%
%   inputFormat            : (1,:) <a href="matlab:help openminds.core.data.ContentType" style="font-weight:bold">ContentType</a>
%                            Add the content types of all possible input formats for this software version.
%
%   isAlternativeVersionOf : (1,:) <a href="matlab:help openminds.core.products.SoftwareVersion" style="font-weight:bold">SoftwareVersion</a>
%                            Add all software versions that can be used alternatively to this software version.
%
%   isNewVersionOf         : (1,1) <a href="matlab:help openminds.core.products.SoftwareVersion" style="font-weight:bold">SoftwareVersion</a>
%                            Add the software version preceding this software version.
%
%   keyword                : (1,:) string
%                            Enter custom keywords to this research product version.
%
%   language               : (1,:) <a href="matlab:help openminds.controlledterms.Language" style="font-weight:bold">Language</a>
%                            Add all languages supported by this software version.
%
%   license                : (1,:) <a href="matlab:help openminds.core.data.License" style="font-weight:bold">License</a>
%                            Add at least one license for this software version.
%
%   operatingSystem        : (1,:) <a href="matlab:help openminds.controlledterms.OperatingSystem" style="font-weight:bold">OperatingSystem</a>
%                            Add all operating systems supported by this software version.
%
%   otherContribution      : (1,:) <a href="matlab:help openminds.core.actors.Contribution" style="font-weight:bold">Contribution</a>
%                            Add the contributions for each involved person or organization going beyond being an author, custodian or developer of this research product version.
%
%   outputFormat           : (1,:) <a href="matlab:help openminds.core.data.ContentType" style="font-weight:bold">ContentType</a>
%                            Add the content types of all possible input formats for this software version.
%
%   programmingLanguage    : (1,:) <a href="matlab:help openminds.controlledterms.ProgrammingLanguage" style="font-weight:bold">ProgrammingLanguage</a>
%                            Add all programming languages used for this software version.
%
%   relatedPublication     : (1,:) <a href="matlab:help openminds.core.miscellaneous.DOI" style="font-weight:bold">DOI</a>, <a href="matlab:help openminds.core.miscellaneous.ISBN" style="font-weight:bold">ISBN</a>
%                            Add further publications besides the documentation (e.g. an original research article) providing the original context for the production of this research product version.
%
%   releaseDate            : (1,1) datetime
%                            Enter the date (actual or intended) of the first broadcast/publication of this research product version.
%
%   repository             : (1,1) <a href="matlab:help openminds.core.data.FileRepository" style="font-weight:bold">FileRepository</a>
%                            Add the file repository of this research product version.
%
%   requirement            : (1,:) string
%                            Enter all requirements of this software version.
%
%   shortName              : (1,1) string
%                            Enter a short name (alias) for this research product version (max. 30 characters, no space).
%
%   supportChannel         : (1,:) string
%                            Enter all channels through which a user can receive support for handling this research product.
%
%   versionIdentifier      : (1,1) string
%                            Enter the version identifier of this research product version.
%
%   versionInnovation      : (1,1) string
%                            Enter a summary/description of the novelties/peculiarities of this research product version in comparison to other versions of it's research product. If this research product version is the first released version, you can enter the following disclaimer 'This is the first version of this research product.'

%   This class was auto-generated by the openMINDS pipeline

    properties (SetObservable)
        % Add the accessibility of the data for this research product version.
        accessibility (1,:) openminds.controlledterms.ProductAccessibility ...
            {mustBeScalarOrEmpty(accessibility)}

        % Add all categories to which this software version belongs.
        applicationCategory (1,:) openminds.controlledterms.SoftwareApplicationCategory ...
            {openminds.internal.validator.mustBeMinLength(applicationCategory, 1), openminds.internal.validator.mustBeListOfUniqueItems(applicationCategory)}

        % Add the copyright information of this research product version.
        copyright (1,:) openminds.core.data.Copyright ...
            {mustBeScalarOrEmpty(copyright)}

        % Add one or several custodians (person or organization) that are responsible for this research product version.
        custodian (1,:) openminds.internal.mixedtype.softwareversion.Custodian ...
            {openminds.internal.validator.mustBeMinLength(custodian, 1), openminds.internal.validator.mustBeListOfUniqueItems(custodian)} = openminds.internal.mixedtype.softwareversion.Custodian()

        % If necessary, enter a version specific description (abstract) for this research product version (max. 2000 characters, incl. spaces; no references). If left blank, the research product version will inherit the 'description' of it's corresponding research product.
        description (1,:) string ...
            {mustBeScalarOrEmpty(description), openminds.internal.validator.mustBeValidStringLength(description, 0, 2000)}

        % If necessary, add one or several developers (person or organization) that contributed to the code implementation of this software version. Note that these developers will overwrite the once provided in the software product this version belongs to.
        developer (1,:) openminds.internal.mixedtype.softwareversion.Developer ...
            {openminds.internal.validator.mustBeMinLength(developer, 1), openminds.internal.validator.mustBeListOfUniqueItems(developer)} = openminds.internal.mixedtype.softwareversion.Developer()

        % Add all hardware devices compatible with this software version.
        device (1,:) openminds.controlledterms.OperatingDevice ...
            {openminds.internal.validator.mustBeMinLength(device, 1), openminds.internal.validator.mustBeListOfUniqueItems(device)}

        % Add the globally unique and persistent digital identifier of this research product version.
        digitalIdentifier (1,:) openminds.internal.mixedtype.softwareversion.DigitalIdentifier ...
            {mustBeScalarOrEmpty(digitalIdentifier)} = openminds.internal.mixedtype.softwareversion.DigitalIdentifier()

        % Add all distinguishing characteristics of this software version (e.g. performance, portability, or functionality).
        feature (1,:) openminds.controlledterms.SoftwareFeature ...
            {openminds.internal.validator.mustBeMinLength(feature, 1), openminds.internal.validator.mustBeListOfUniqueItems(feature)}

        % Add the DOI, file or URL that points to a full documentation of this research product version.
        fullDocumentation (1,:) openminds.internal.mixedtype.softwareversion.FullDocumentation ...
            {mustBeScalarOrEmpty(fullDocumentation)} = openminds.internal.mixedtype.softwareversion.FullDocumentation()

        % If necessary, enter a version specific descriptive full name (title) for this research product version. If left blank, the research product version will inherit the 'fullName' of it's corresponding research product.
        fullName (1,:) string ...
            {mustBeScalarOrEmpty(fullName)}

        % Add all funding information of this research product version.
        funding (1,:) openminds.core.miscellaneous.Funding ...
            {openminds.internal.validator.mustBeMinLength(funding, 1), openminds.internal.validator.mustBeListOfUniqueItems(funding)}

        % Add all software versions that supplement this software version.
        hasComponent (1,:) openminds.core.products.SoftwareVersion ...
            {openminds.internal.validator.mustBeMinLength(hasComponent, 1), openminds.internal.validator.mustBeListOfUniqueItems(hasComponent)}

        % Add the uniform resource locator (URL) to the homepage of this research product version.
        homepage (1,:) openminds.core.miscellaneous.URL ...
            {mustBeScalarOrEmpty(homepage)}

        % Enter the preferred citation text for this research product version. Leave blank if citation text can be extracted from the assigned digital identifier.
        howToCite (1,:) string ...
            {mustBeScalarOrEmpty(howToCite)}

        % Add the content types of all possible input formats for this software version.
        inputFormat (1,:) openminds.core.data.ContentType ...
            {openminds.internal.validator.mustBeMinLength(inputFormat, 1), openminds.internal.validator.mustBeListOfUniqueItems(inputFormat)}

        % Add all software versions that can be used alternatively to this software version.
        isAlternativeVersionOf (1,:) openminds.core.products.SoftwareVersion ...
            {openminds.internal.validator.mustBeMinLength(isAlternativeVersionOf, 1), openminds.internal.validator.mustBeListOfUniqueItems(isAlternativeVersionOf)}

        % Add the software version preceding this software version.
        isNewVersionOf (1,:) openminds.core.products.SoftwareVersion ...
            {mustBeScalarOrEmpty(isNewVersionOf)}

        % Enter custom keywords to this research product version.
        keyword (1,:) string ...
            {openminds.internal.validator.mustBeMinLength(keyword, 1), openminds.internal.validator.mustBeMaxLength(keyword, 5), openminds.internal.validator.mustBeListOfUniqueItems(keyword)}

        % Add all languages supported by this software version.
        language (1,:) openminds.controlledterms.Language ...
            {openminds.internal.validator.mustBeMinLength(language, 1), openminds.internal.validator.mustBeListOfUniqueItems(language)}

        % Add at least one license for this software version.
        license (1,:) openminds.core.data.License ...
            {openminds.internal.validator.mustBeMinLength(license, 1), openminds.internal.validator.mustBeListOfUniqueItems(license)}

        % Add all operating systems supported by this software version.
        operatingSystem (1,:) openminds.controlledterms.OperatingSystem ...
            {openminds.internal.validator.mustBeMinLength(operatingSystem, 1), openminds.internal.validator.mustBeListOfUniqueItems(operatingSystem)}

        % Add the contributions for each involved person or organization going beyond being an author, custodian or developer of this research product version.
        otherContribution (1,:) openminds.core.actors.Contribution ...
            {openminds.internal.validator.mustBeMinLength(otherContribution, 1), openminds.internal.validator.mustBeListOfUniqueItems(otherContribution)}

        % Add the content types of all possible input formats for this software version.
        outputFormat (1,:) openminds.core.data.ContentType ...
            {openminds.internal.validator.mustBeMinLength(outputFormat, 1), openminds.internal.validator.mustBeListOfUniqueItems(outputFormat)}

        % Add all programming languages used for this software version.
        programmingLanguage (1,:) openminds.controlledterms.ProgrammingLanguage ...
            {openminds.internal.validator.mustBeMinLength(programmingLanguage, 1), openminds.internal.validator.mustBeListOfUniqueItems(programmingLanguage)}

        % Add further publications besides the documentation (e.g. an original research article) providing the original context for the production of this research product version.
        relatedPublication (1,:) openminds.internal.mixedtype.softwareversion.RelatedPublication ...
            {openminds.internal.validator.mustBeMinLength(relatedPublication, 1), openminds.internal.validator.mustBeListOfUniqueItems(relatedPublication)} = openminds.internal.mixedtype.softwareversion.RelatedPublication()

        % Enter the date (actual or intended) of the first broadcast/publication of this research product version.
        releaseDate (1,:)  ...
            {openminds.internal.validator.mustBeScalarDateTimeOrText(releaseDate), openminds.internal.validator.mustBeValidDate(releaseDate)} = datetime.empty(1,0)

        % Add the file repository of this research product version.
        repository (1,:) openminds.core.data.FileRepository ...
            {mustBeScalarOrEmpty(repository)}

        % Enter all requirements of this software version.
        requirement (1,:) string ...
            {openminds.internal.validator.mustBeMinLength(requirement, 1), openminds.internal.validator.mustBeListOfUniqueItems(requirement)}

        % Enter a short name (alias) for this research product version (max. 30 characters, no space).
        shortName (1,:) string ...
            {mustBeScalarOrEmpty(shortName), openminds.internal.validator.mustBeValidStringLength(shortName, 0, 30)}

        % Enter all channels through which a user can receive support for handling this research product.
        supportChannel (1,:) string ...
            {openminds.internal.validator.mustBeMinLength(supportChannel, 1), openminds.internal.validator.mustBeListOfUniqueItems(supportChannel)}

        % Enter the version identifier of this research product version.
        versionIdentifier (1,:) string ...
            {mustBeScalarOrEmpty(versionIdentifier)}

        % Enter a summary/description of the novelties/peculiarities of this research product version in comparison to other versions of it's research product. If this research product version is the first released version, you can enter the following disclaimer 'This is the first version of this research product.'
        versionInnovation (1,:) string ...
            {mustBeScalarOrEmpty(versionInnovation)}
    end

    properties (Access = protected)
        Required = ["accessibility", "applicationCategory", "device", "feature", "fullDocumentation", "funding", "language", "license", "operatingSystem", "programmingLanguage", "releaseDate", "shortName", "versionIdentifier", "versionInnovation"]
    end

    properties (Constant, Hidden)
        X_TYPE = "https://openminds.ebrains.eu/core/SoftwareVersion"
    end

    properties (Constant, Hidden)
        LINKED_PROPERTIES = struct(...
            'accessibility', "openminds.controlledterms.ProductAccessibility", ...
            'applicationCategory', "openminds.controlledterms.SoftwareApplicationCategory", ...
            'custodian', ["openminds.core.actors.Organization", "openminds.core.actors.Person"], ...
            'developer', ["openminds.core.actors.Organization", "openminds.core.actors.Person"], ...
            'device', "openminds.controlledterms.OperatingDevice", ...
            'digitalIdentifier', ["openminds.core.miscellaneous.DOI", "openminds.core.miscellaneous.SWHID"], ...
            'feature', "openminds.controlledterms.SoftwareFeature", ...
            'fullDocumentation', ["openminds.core.data.File", "openminds.core.miscellaneous.DOI", "openminds.core.miscellaneous.URL"], ...
            'funding', "openminds.core.miscellaneous.Funding", ...
            'hasComponent', "openminds.core.products.SoftwareVersion", ...
            'homepage', "openminds.core.miscellaneous.URL", ...
            'inputFormat', "openminds.core.data.ContentType", ...
            'isAlternativeVersionOf', "openminds.core.products.SoftwareVersion", ...
            'isNewVersionOf', "openminds.core.products.SoftwareVersion", ...
            'language', "openminds.controlledterms.Language", ...
            'license', "openminds.core.data.License", ...
            'operatingSystem', "openminds.controlledterms.OperatingSystem", ...
            'outputFormat', "openminds.core.data.ContentType", ...
            'programmingLanguage', "openminds.controlledterms.ProgrammingLanguage", ...
            'relatedPublication', ["openminds.core.miscellaneous.DOI", "openminds.core.miscellaneous.ISBN"], ...
            'repository', "openminds.core.data.FileRepository" ...
        )
        EMBEDDED_PROPERTIES = struct(...
            'copyright', "openminds.core.data.Copyright", ...
            'otherContribution', "openminds.core.actors.Contribution" ...
        )
    end

    methods
        function obj = SoftwareVersion(structInstance, propValues)
            arguments
                structInstance (1,:) {mustBeA(structInstance, 'struct')} = struct.empty
                propValues.accessibility
                propValues.applicationCategory
                propValues.copyright
                propValues.custodian
                propValues.description
                propValues.developer
                propValues.device
                propValues.digitalIdentifier
                propValues.feature
                propValues.fullDocumentation
                propValues.fullName
                propValues.funding
                propValues.hasComponent
                propValues.homepage
                propValues.howToCite
                propValues.inputFormat
                propValues.isAlternativeVersionOf
                propValues.isNewVersionOf
                propValues.keyword
                propValues.language
                propValues.license
                propValues.operatingSystem
                propValues.otherContribution
                propValues.outputFormat
                propValues.programmingLanguage
                propValues.relatedPublication
                propValues.releaseDate
                propValues.repository
                propValues.requirement
                propValues.shortName
                propValues.supportChannel
                propValues.versionIdentifier
                propValues.versionInnovation
                propValues.id (1,1) string
                propValues.IsReference (1,1) logical
            end
            propValues = namedargs2cell(propValues);
            obj@openminds.Node(structInstance, propValues{:})
        end

        function set.releaseDate(obj, value)
            obj.releaseDate = openminds.internal.utility.convertToDatetime(value, "releaseDate");
        end
    end

    methods (Access = protected)
        function str = getDisplayLabel(obj)
            str = sprintf('%s', obj.fullName);
        end
    end
end
