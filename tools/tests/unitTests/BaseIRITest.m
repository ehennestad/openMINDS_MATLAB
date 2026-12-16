classdef BaseIRITest < matlab.unittest.TestCase
% BaseIRITest - Unit tests for openminds.constant.BaseIRI

    properties (Constant)
        EbrainsBaseIRI = "https://openminds.ebrains.eu"
        OmiBaseIRI = "https://openminds.om-i.org"
    end

    properties (TestParameter)
        % Model versions given in each form the function accepts, with the
        % base IRI each should return. v1.0 to v3.0 use the ebrains.eu
        % namespace, v4.0 onwards and latest use om-i.org.
        versionAndIRI = struct( ...
            "number3", {{3, BaseIRITest.EbrainsBaseIRI}}, ...
            "number4", {{4, BaseIRITest.OmiBaseIRI}}, ...
            "text_v1", {{"v1.0", BaseIRITest.EbrainsBaseIRI}}, ...
            "text_v5", {{"v5.0", BaseIRITest.OmiBaseIRI}}, ...
            "latest", {{"latest", BaseIRITest.OmiBaseIRI}}, ...
            "versionNumber", {{openminds.internal.utility.VersionNumber("v2.0"), BaseIRITest.EbrainsBaseIRI}})
    end

    methods (Test)
        function testBaseIRIForGivenVersion(testCase, versionAndIRI)
            [versionSpecification, expectedIRI] = versionAndIRI{:};
            testCase.verifyEqual( ...
                openminds.constant.BaseIRI(versionSpecification), expectedIRI)
        end

        function testBaseIRIDefaultsToSelectedVersion(testCase)
            testCase.applyFixture(ommtest.helper.ModelVersionFixture("v3.0"))
            testCase.verifyEqual(openminds.constant.BaseIRI(), testCase.EbrainsBaseIRI)
        end
    end
end
