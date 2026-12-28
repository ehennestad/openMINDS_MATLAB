classdef DeserializerTest < matlab.unittest.TestCase
% DeserializerTest - Unit tests for reading openMINDS instances from JSON-LD
%
%   See also openminds.internal.serializer.JsonLdDeserializer

    properties (Constant, Access = private)
        TypeIRI = "https://openminds.om-i.org/types/"
        % A library instance that links to a SingleColor
        ParcellationEntityVersionIRI = "https://openminds.om-i.org/instances/parcellationEntityVersion/AMBA_CCFv3-2015_abducensNerve"
    end

    properties (TestParameter)
        % Order of a Project, a Person it links where an embedded value
        % belongs, and a ContactInformation the Person links
        ThreeNodeOrder = struct( ...
            'ProjectFirst', [1, 2, 3], ...
            'PersonFirst', [2, 1, 3], ...
            'ContactFirst', [3, 2, 1])
        % Each value is an identifier as written in a JSON document,
        % escapes included, and the reason a strict read gives for it.
        MalformedIdentifier = struct( ...
            'Empty', ["", "the @id is empty"], ...
            'ContainsSpace', ["person 1", "a character that cannot occur in an IRI"], ...
            'UriTemplate', ["https://example.org/datasets/{uuid}", "a character that cannot occur in an IRI"], ...
            'Nul', ["\u0000", "a character that cannot occur in an IRI"], ...
            'ControlCharacter', ["\u0007", "a character that cannot occur in an IRI"], ...
            'Delete', ["\u007F", "a character that cannot occur in an IRI"], ...
            'C1ControlCharacter', ["\u0085", "a character that cannot occur in an IRI"], ...
            'BlankNodeWithoutLabel', ["_:", "the blank node identifier has no label"])
        % Order of a top-level node and a node that holds a copy of it
        % written in place, as indices into a list of the two
        InlineNodeOrder = struct( ...
            'TopLevelNodeFirst', [1, 2], ...
            'HoldingNodeFirst', [2, 1])
        % Order of two nodes in a document, as indices into a list of them
        NodeOrder = struct( ...
            'TargetFirst', [1, 2], ...
            'LinkingNodeFirst', [2, 1])
        % Values of @id that are not strings, as written in a JSON document
        NonStringIdentifier = struct( ...
            'Number', "12345", ...
            'Boolean', "true", ...
            'Null', "null")
        % Values of @type that name no type, as written in a JSON document
        EmptyType = struct( ...
            'Null', "null", ...
            'EmptyString', '""', ...
            'BlankString', '" "', ...
            'EmptyList', "[]", ...
            'ListOfEmptyString', '[""]', ...
            'ListOfNull', "[null]", ...
            'EmptyObject', "{}")
        % openMINDS instance IRIs that the instance library cannot resolve
        UnresolvableInstanceIri = struct( ...
            'UnknownType', "https://openminds.om-i.org/instances/notAType/foo", ...
            'UnknownInstance', "https://openminds.om-i.org/instances/licenses/notALicense")
        WellFormedIdentifier = struct( ...
            'HttpsIri', "https://example.org/instances/0a3c8c33-58e2-4a4d-9b3c-1b6f0a2d7c11", ...
            'UrnIri', "urn:uuid:0a3c8c33-58e2-4a4d-9b3c-1b6f0a2d7c11", ...
            'BlankNode', "_:b0")
    end

    methods (Test)
        function testCollectionDocumentIsRead(testCase)
            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode("_:person-1", "Ada"));

            instances = testCase.deserialize(document);

            testCase.assertNumElements(instances, 1)
            testCase.verifyEqual(instances{1}.givenName, "Ada")
        end

        function testControlledTermLinkIsWiredWhateverTheNodeOrder(testCase, NodeOrder)
        % A link to a controlled term by an IRI outside openMINDS names a
        % node of the same document. The link is wired to that node
        % whether the node comes before or after the node that links to it.

            stateNode = sprintf(['{"@id": "https://example.org/country-1", ', ...
                '"@type": "%sSovereignState", "name": "Atlantis"}'], DeserializerTest.TypeIRI);
            organizationNode = sprintf(['{"@id": "_:organization-1", "@type": "%sOrganization", ', ...
                '"name": "Example Org", "countryOfFormation": {"@id": "https://example.org/country-1"}}'], ...
                DeserializerTest.TypeIRI);
            nodes = {stateNode, organizationNode};
            document = DeserializerTest.collectionDocument(nodes{NodeOrder});

            instances = testCase.deserialize(document);

            organization = DeserializerTest.findById(instances, "_:organization-1");
            state = DeserializerTest.findById(instances, "https://example.org/country-1");
            testCase.assertNotEmpty(organization)
            testCase.assertNotEmpty(state)
            testCase.verifySameHandle(organization.countryOfFormation, state)
        end

        function testLinksBetweenNodesAreWired(testCase)
        % Nodes are built one at a time, so a linked property first holds
        % a stub. Deserialization must swap the stub for the instance.

            document = DeserializerTest.collectionDocument( ...
                sprintf(['{"@id": "_:contact-1", "@type": "%sContactInformation", ', ...
                    '"email": "ada@example.org"}'], DeserializerTest.TypeIRI), ...
                sprintf(['{"@id": "_:person-1", "@type": "%sPerson", ', ...
                    '"givenName": "Ada", "contactInformation": [{"@id": "_:contact-1"}]}'], ...
                    DeserializerTest.TypeIRI));

            instances = testCase.deserialize(document);
            person = DeserializerTest.findByClass(instances, 'openminds.core.actors.Person');

            testCase.assertNotEmpty(person)
            testCase.verifyEqual(person.contactInformation.email, "ada@example.org")
        end

        function testLinksAreWiredAcrossDocuments(testCase)
        % Instances loaded from separate files form one graph, which is
        % what a folder of one file per instance relies on.

            firstDocument = DeserializerTest.collectionDocument( ...
                sprintf(['{"@id": "_:contact-2", "@type": "%sContactInformation", ', ...
                    '"email": "grace@example.org"}'], DeserializerTest.TypeIRI));
            secondDocument = DeserializerTest.collectionDocument( ...
                sprintf(['{"@id": "_:person-2", "@type": "%sPerson", ', ...
                    '"givenName": "Grace", "contactInformation": [{"@id": "_:contact-2"}]}'], ...
                    DeserializerTest.TypeIRI));

            instances = testCase.deserialize([firstDocument, secondDocument]);
            person = DeserializerTest.findByClass(instances, 'openminds.core.actors.Person');

            testCase.assertNotEmpty(person)
            testCase.verifyEqual(person.contactInformation.email, "grace@example.org")
        end

        function testCircularDocumentTerminates(testCase)
        % Two nodes referring to each other must not be wired forever.

            document = DeserializerTest.collectionDocument( ...
                sprintf(['{"@id": "_:type-a", "@type": "%sContentType", ', ...
                    '"name": "a/type", "isBasedOn": [{"@id": "_:type-b"}]}'], ...
                    DeserializerTest.TypeIRI), ...
                sprintf(['{"@id": "_:type-b", "@type": "%sContentType", ', ...
                    '"name": "b/type", "isBasedOn": [{"@id": "_:type-a"}]}'], ...
                    DeserializerTest.TypeIRI));

            instances = testCase.deserialize(document);

            testCase.assertNumElements(instances, 2)
            first = DeserializerTest.findById(instances, "_:type-a");
            testCase.verifyEqual(first.isBasedOn.name, "b/type")
        end

        function testNodeWithoutTypeIsReported(testCase)
        % A node with no @type cannot be turned into an instance. Skipping
        % it silently hides how much of a document was lost.

            document = DeserializerTest.collectionDocument( ...
                '{"@id": "_:untyped-1", "name": "no type here"}', ...
                DeserializerTest.personNode("_:person-3", "Ada"));

            instances = testCase.verifyWarning( ...
                @() testCase.deserialize(document), ...
                'openMINDS:Deserializer:UnreadableNodes');

            testCase.verifyNumElements(instances, 1, ...
                'The readable node should still be returned.')
        end

        function testNodeWithEmptyTypeIsReported(testCase, EmptyType)
        % A @type that names no type is read as a missing @type: the node
        % is reported and the rest of the document is still read.

            document = DeserializerTest.collectionDocument( ...
                sprintf('{"@id": "_:untyped-1", "@type": %s}', EmptyType), ...
                DeserializerTest.personNode("_:person-3", "Ada"));

            instances = testCase.verifyWarning( ...
                @() testCase.deserialize(document), ...
                'openMINDS:Deserializer:UnreadableNodes');

            testCase.assertNumElements(instances, 1, ...
                'The readable node should still be returned.')
            testCase.verifyClass(instances{1}, "openminds.core.actors.Person")
        end

        function testNodeWithEmptyTypeIsAnErrorInStrictMode(testCase, EmptyType)
            document = DeserializerTest.collectionDocument( ...
                sprintf('{"@id": "_:untyped-1", "@type": %s}', EmptyType), ...
                DeserializerTest.personNode("_:person-3", "Ada"));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                '_:untyped-1: the node has no @type')
        end

        function testUntypedNodeWithListIdentifierIsReported(testCase)
        % An @id written as a list gives the node no single identifier.
        % Without a @type the node is reported like any other untyped
        % node, and the rest of the document is still read.

            document = DeserializerTest.collectionDocument( ...
                '{"@id": ["_:untyped-1", "_:untyped-2"], "name": "no type here"}', ...
                DeserializerTest.personNode("_:person-3", "Ada"));

            instances = testCase.verifyWarning( ...
                @() testCase.deserialize(document), ...
                'openMINDS:Deserializer:UnreadableNodes');

            testCase.verifyNumElements(instances, 1, ...
                'The readable node should still be returned.')
        end

        function testNodeWithSeveralTypesIsReported(testCase)
        % An instance has one type, so a node whose @type names several
        % cannot be turned into one.

            document = DeserializerTest.collectionDocument( ...
                sprintf('{"@id": "_:person-1", "@type": ["%sPerson", "%sOrganization"], "preferredName": "Ada"}', ...
                    DeserializerTest.TypeIRI, DeserializerTest.TypeIRI), ...
                DeserializerTest.personNode("_:person-2", "Ada"));

            instances = testCase.verifyWarning( ...
                @() testCase.deserialize(document), ...
                'openMINDS:Deserializer:UnreadableNodes');

            testCase.verifyNumElements(instances, 1, ...
                'The readable node should still be returned.')
        end

        function testNodeWithSeveralTypesIsAnErrorInStrictMode(testCase)
            document = DeserializerTest.collectionDocument(sprintf( ...
                '{"@id": "_:person-1", "@type": ["%sPerson", "%sOrganization"], "preferredName": "Ada"}', ...
                DeserializerTest.TypeIRI, DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                '_:person-1: the node has more than one @type')
        end

        function testNodeWithArrayOfOneTypeIsReadInStrictMode(testCase)
            document = DeserializerTest.collectionDocument(sprintf( ...
                '{"@id": "_:person-1", "@type": ["%sPerson"], "preferredName": "Ada"}', ...
                DeserializerTest.TypeIRI));

            instances = DeserializerTest.deserializeStrictly(document);

            testCase.assertNumElements(instances, 1)
            testCase.verifyClass(instances{1}, "openminds.core.actors.Person")
        end

        function testUnreadableNodesCanBeAnError(testCase)
        % A caller that cannot work with a partial result can ask for the
        % read to fail instead.

            document = DeserializerTest.collectionDocument( ...
                '{"@id": "_:untyped-2", "name": "no type here"}');

            testCase.verifyError(@() DeserializerTest.deserializeStrictly(document), ...
                'openMINDS:Deserializer:UnreadableNodes')
        end
    end

    methods (Test) % Properties the active model does not have

        function testPropertiesUnknownToTheModelAreReported(testCase)
        % A document written for another model version can carry
        % properties the active model does not have. They cannot be kept,
        % but losing them silently would hide that the document was not
        % read in full, so they are reported once, by node, and the
        % known properties are still read.

            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:person-1", "@type": "%sPerson", "givenName": "Ada", ', ...
                 '"interlexIdentifier": "http://uri.interlex.org/base/ilx_0000000"}'], ...
                DeserializerTest.TypeIRI));

            instances = testCase.verifyWarning(@() testCase.deserialize(document), ...
                'openMINDS:Deserializer:DroppedProperties');

            testCase.assertNumElements(instances, 1)
            testCase.verifyEqual(instances{1}.givenName, "Ada", ...
                'The properties the model does have are still read.')
        end

        function testDocumentWithinTheModelIsReadWithoutReport(testCase)
        % The report fires only when something is lost. A document that
        % uses only properties the active model has produces none.

            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode("_:person-1", "Ada"));

            testCase.verifyWarningFree(@() testCase.deserialize(document));
        end
    end

    methods (Test) % References outside the document

        function testReferenceToBareHostIriIsLeftUnresolved(testCase)
        % A linked property may point outside the document. An identifier
        % with a host and no path is a valid IRI and stays an unresolved
        % reference rather than breaking the read.

            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:person-1", "@type": "%sPerson", "givenName": "Ada", ', ...
                 '"contactInformation": [{"@id": "https://example.org"}]}'], ...
                DeserializerTest.TypeIRI));

            instances = testCase.deserialize(document);

            testCase.assertNumElements(instances, 1)
            testCase.verifyTrue(instances{1}.contactInformation.isReference(), ...
                'A reference the document does not define stays unresolved.')
        end
    end

    methods (Test) % Linked nodes written in place

        function testInlineNodeInMixedTypePropertyIsReadWithItsProperties(testCase)
        % A linked node written in place, with @id, @type and properties,
        % in a property that allows several types is built in full, as it
        % is in a property that allows one type.

            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:person-1", "@type": "%sPerson", "givenName": "Ada", ', ...
                 '"digitalIdentifier": [{"@id": "_:orcid-1", "@type": "%sORCID", ', ...
                 '"identifier": "https://orcid.org/0000-0002-1825-0097"}]}'], ...
                DeserializerTest.TypeIRI, DeserializerTest.TypeIRI));

            instances = testCase.verifyWarningFree(@() testCase.deserialize(document));

            testCase.assertNumElements(instances, 1)
            orcid = instances{1}.digitalIdentifier(1);
            testCase.assertClass(orcid, "openminds.core.digitalidentifier.ORCID")
            testCase.verifyEqual(orcid.id, "_:orcid-1")
            testCase.verifyEqual(orcid.identifier, "https://orcid.org/0000-0002-1825-0097")
            testCase.verifyFalse(orcid.isReference())
        end

        function testInlineNodeOfDisallowedTypeInMixedTypePropertyIsRefused(testCase)
            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:person-1", "@type": "%sPerson", "givenName": "Ada", ', ...
                 '"digitalIdentifier": [{"@id": "_:contact-1", "@type": "%sContactInformation", ', ...
                 '"email": "ada@example.org"}]}'], ...
                DeserializerTest.TypeIRI, DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                ["_:person-1", "digitalIdentifier"])
        end

        function testLinkInMixedTypePropertyIsReference(testCase)
            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:person-1", "@type": "%sPerson", "givenName": "Ada", ', ...
                 '"digitalIdentifier": [{"@id": "https://example.org/orcid-1"}]}'], ...
                DeserializerTest.TypeIRI));

            instances = testCase.deserialize(document);

            testCase.assertNumElements(instances, 1)
            testCase.verifyClass(instances{1}.digitalIdentifier(1), "openminds.internal.MixedTypeReference")
        end

        function testTypedLinkInMixedTypePropertyIsReferenceOfItsType(testCase)
            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:person-1", "@type": "%sPerson", "givenName": "Ada", ', ...
                 '"digitalIdentifier": [{"@id": "https://example.org/orcid-1", "@type": "%sORCID"}]}'], ...
                DeserializerTest.TypeIRI, DeserializerTest.TypeIRI));

            instances = testCase.deserialize(document);

            testCase.assertNumElements(instances, 1)
            orcid = instances{1}.digitalIdentifier(1);
            testCase.assertClass(orcid, "openminds.core.digitalidentifier.ORCID")
            testCase.verifyEqual(orcid.id, "https://example.org/orcid-1")
            testCase.verifyTrue(orcid.IsReference)
        end

        function testTypedLinkWithTypeOutsideModelIsReferenceOfUnknownType(testCase)
            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:person-1", "@type": "%sPerson", "givenName": "Ada", ', ...
                 '"digitalIdentifier": [{"@id": "https://example.org/id-1", ', ...
                 '"@type": "https://example.org/types/Identifier"}]}'], ...
                DeserializerTest.TypeIRI));

            instances = testCase.deserialize(document);

            testCase.assertNumElements(instances, 1)
            testCase.verifyClass(instances{1}.digitalIdentifier(1), "openminds.internal.MixedTypeReference")
        end

        function testInlineNodeWithListOfOneTypeIsRead(testCase)
            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:person-1", "@type": "%sPerson", "givenName": "Ada", ', ...
                 '"digitalIdentifier": [{"@id": "_:orcid-1", "@type": ["%sORCID"], ', ...
                 '"identifier": "https://orcid.org/0000-0002-1825-0097"}]}'], ...
                DeserializerTest.TypeIRI, DeserializerTest.TypeIRI));

            instances = testCase.deserialize(document);

            testCase.assertNumElements(instances, 1)
            orcid = instances{1}.digitalIdentifier(1);
            testCase.assertClass(orcid, "openminds.core.digitalidentifier.ORCID")
            testCase.verifyEqual(orcid.identifier, "https://orcid.org/0000-0002-1825-0097")
        end

        function testTypedLinkOfDisallowedTypeInMixedTypePropertyIsRefused(testCase)
            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:person-1", "@type": "%sPerson", "givenName": "Ada", ', ...
                 '"digitalIdentifier": [{"@id": "https://example.org/contact-1", ', ...
                 '"@type": "%sContactInformation"}]}'], ...
                DeserializerTest.TypeIRI, DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                ["_:person-1", "digitalIdentifier"])
        end

        function testLinkWithTypeAndNullValuesIsReference(testCase)
        % A serializer that writes every property gives a link a @type and
        % null values. It has no values to build a node from, and is read
        % as a reference of its type.

            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:person-1", "@type": "%sPerson", "givenName": "Ada", ', ...
                 '"digitalIdentifier": [{"@id": "https://example.org/orcid-1", ', ...
                 '"@type": "%sORCID", "identifier": null}]}'], ...
                DeserializerTest.TypeIRI, DeserializerTest.TypeIRI));

            instances = testCase.deserialize(document);

            testCase.assertNumElements(instances, 1)
            orcid = instances{1}.digitalIdentifier(1);
            testCase.assertClass(orcid, "openminds.core.digitalidentifier.ORCID")
            testCase.verifyTrue(orcid.IsReference)
        end

        function testInlineNodeIsWiredToDocumentNodeWithItsIdentifier(testCase, InlineNodeOrder)
        % A node written in place whose @id a top-level node also carries
        % is the top-level node after the read, whatever the order of the
        % nodes, so the document holds one object per identifier.

            orcidNode = sprintf(['{"@id": "_:orcid-1", "@type": "%sORCID", ', ...
                '"identifier": "https://orcid.org/0000-0002-1825-0097"}'], DeserializerTest.TypeIRI);
            personNode = sprintf(['{"@id": "_:person-1", "@type": "%sPerson", "givenName": "Ada", ', ...
                '"digitalIdentifier": [%s]}'], DeserializerTest.TypeIRI, orcidNode);
            nodes = {orcidNode, personNode};
            document = DeserializerTest.collectionDocument(nodes{InlineNodeOrder});

            instances = testCase.deserialize(document);

            person = DeserializerTest.findById(instances, "_:person-1");
            orcid = DeserializerTest.findById(instances, "_:orcid-1");
            testCase.assertNotEmpty(person)
            testCase.assertNotEmpty(orcid)
            testCase.verifySameHandle(person.digitalIdentifier(1), orcid)
        end
    end

    methods (Test) % Embedded lists

        function testEmbeddedListWithUnlikeElementsIsRead(testCase)
        % A list of embedded values whose elements carry different
        % properties decodes to a cell of structs. The node must still be
        % read, with every element.

            typeIRI = "https://openminds.om-i.org/instances/contributionType/acquisition";
            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:dataset-1", "@type": "%sDatasetVersion", "shortName": "unlike", ', ...
                 '"contribution": [', ...
                 '{"@type": "%sContribution", "type": [{"@id": "%s"}]}, ', ...
                 '{"@type": "%sContribution"}]}'], ...
                DeserializerTest.TypeIRI, DeserializerTest.TypeIRI, typeIRI, DeserializerTest.TypeIRI));

            instances = testCase.verifyWarningFree(@() testCase.deserialize(document));

            testCase.assertNumElements(instances, 1)
            testCase.assertNumElements(instances{1}.contribution, 2)
            testCase.verifyNotEmpty(instances{1}.contribution(1).type)
            testCase.verifyEmpty(instances{1}.contribution(2).type)
        end

        function testLinkedListWithUnlikeElementsIsRead(testCase)
        % A list of links whose elements carry different keys decodes to
        % a cell of structs. Each link must still be wired to its node.

            document = DeserializerTest.collectionDocument( ...
                sprintf(['{"@id": "_:funding-1", "@type": "%sFunding", ', ...
                    '"awardTitle": "First award"}'], DeserializerTest.TypeIRI), ...
                sprintf(['{"@id": "_:funding-2", "@type": "%sFunding", ', ...
                    '"awardTitle": "Second award"}'], DeserializerTest.TypeIRI), ...
                sprintf(['{"@id": "_:dataset-1", "@type": "%sDatasetVersion", "shortName": "unlike", ', ...
                    '"funding": [{"@id": "_:funding-1"}, {"@id": "_:funding-2", "@type": "%sFunding"}]}'], ...
                    DeserializerTest.TypeIRI, DeserializerTest.TypeIRI));

            instances = testCase.verifyWarningFree(@() testCase.deserialize(document));
            dataset = DeserializerTest.findByClass(instances, 'openminds.core.products.DatasetVersion');

            testCase.assertNotEmpty(dataset)
            testCase.assertNumElements(dataset.funding, 2)
            testCase.verifyEqual(dataset.funding(1).awardTitle, "First award")
            testCase.verifyEqual(dataset.funding(2).awardTitle, "Second award")
        end

        function testConstructorReadsCellOfStructs(testCase)
        % A struct whose list property holds a cell of structs, as
        % jsondecode gives for unlike elements, builds an array.

            first = struct("type", struct("at_id", ...
                "https://openminds.om-i.org/instances/contributionType/acquisition"));
            second = struct();

            dataset = openminds.core.DatasetVersion(struct("contribution", {{first; second}}));

            testCase.verifyClass(dataset.contribution, 'openminds.core.actors.Contribution')
            testCase.verifySize(dataset.contribution, [1, 2])
        end

        function testEmbeddedMixedTypeListWithUnlikeElementsIsRead(testCase)
        % A list of embedded values of different types decodes to a cell
        % of structs. The property is declared with a mixed-type class,
        % which builds each element into an instance of its own type.
        % This guards that path, which fromStruct leaves to the
        % mixed-type class.

            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:analysis-1", "@type": "%sDataAnalysis", "lookupLabel": "unlike", ', ...
                 '"resourceUsage": [', ...
                 '{"@type": "%sQuantitativeValue", "value": 2}, ', ...
                 '{"@type": "%sQuantitativeValueRange", "minValue": 1, "maxValue": 5}]}'], ...
                DeserializerTest.TypeIRI, DeserializerTest.TypeIRI, DeserializerTest.TypeIRI));

            instances = testCase.verifyWarningFree(@() testCase.deserialize(document));

            testCase.assertNumElements(instances, 1)
            resourceUsage = instances{1}.resourceUsage;
            testCase.assertNumElements(resourceUsage, 2)
            testCase.verifyClass(resourceUsage(1), ...
                'openminds.core.miscellaneous.QuantitativeValue')
            testCase.verifyClass(resourceUsage(2), ...
                'openminds.core.miscellaneous.QuantitativeValueRange')
            testCase.verifyEqual(resourceUsage(2).maxValue, 5)
        end
    end

    methods (Test) % Lists that hold nulls

        function testNullInEmbeddedListIsLeftOut(testCase)
        % A list of objects with a null decodes to a cell that holds []
        % for the null. The node is read with the other elements.

            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:dataset-1", "@type": "%sDatasetVersion", "shortName": "withnull", ', ...
                 '"contribution": [{"@type": "%sContribution"}, null]}'], ...
                DeserializerTest.TypeIRI, DeserializerTest.TypeIRI));

            instances = testCase.verifyWarningFree(@() testCase.deserialize(document));

            testCase.assertNumElements(instances, 1)
            testCase.verifyNumElements(instances{1}.contribution, 1)
        end

        function testNullInLinkedListIsLeftOut(testCase)
            document = DeserializerTest.collectionDocument( ...
                sprintf('{"@id": "_:funding-1", "@type": "%sFunding", "acknowledgement": "Thanks"}', ...
                    DeserializerTest.TypeIRI), ...
                sprintf(['{"@id": "_:dataset-1", "@type": "%sDatasetVersion", ', ...
                    '"shortName": "withnull", "funding": [null, {"@id": "_:funding-1"}]}'], ...
                    DeserializerTest.TypeIRI));

            instances = testCase.verifyWarningFree(@() testCase.deserialize(document));

            testCase.assertNumElements(instances, 2)
            datasetVersion = DeserializerTest.findById(instances, "_:dataset-1");
            funding = datasetVersion.funding;
            testCase.assertNumElements(funding, 1)
            testCase.verifyEqual(funding.acknowledgement, "Thanks")
        end

        function testNullInTextListIsLeftOut(testCase)
        % An empty text in the same list is a value and is kept.

            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:dataset-1", "@type": "%sDatasetVersion", "shortName": "withnull", ', ...
                 '"supportChannel": ["mailto:help@example.org", null, ""]}'], ...
                DeserializerTest.TypeIRI));

            instances = testCase.verifyWarningFree(@() testCase.deserialize(document));

            testCase.assertNumElements(instances, 1)
            testCase.verifyEqual(instances{1}.supportChannel, ["mailto:help@example.org", ""])
        end
    end

    methods (Test) % Properties the schema names differently

        function testRenamedPropertyIsReadBack(testCase)
        % A document carries a renamed property under its schema name,
        % which is not a valid identifier and so does not survive
        % decoding as it is. It must still land in the property the type
        % declares, whichever property name syntax wrote it, and without
        % being reported as a property the model lacks.

            [instance, propertyName, schemaName] = instanceWithRenamedProperty();
            testCase.assumeNotEmpty(instance, ...
                'This model version has no property the schema names differently.')
            expectedDocument = string(instance.serialize());

            for syntax = ["compact", "expanded"]
                serializer = openminds.internal.serializer.JsonLdSerializer( ...
                    "PropertyNameSyntax", syntax);
                document = string(serializer.serialize(instance));
                % In expanded syntax the key carries the vocabulary IRI
                % before the schema name, so only the end of it is known.
                testCase.assertSubstring(document, sprintf('%s":', schemaName), ...
                    "The document written with the " + syntax + " syntax must " + ...
                    "carry the schema name for this test to mean anything.")

                instances = testCase.verifyWarningFree( ...
                    @() testCase.deserialize(document), "Syntax: " + syntax);

                testCase.assertNumElements(instances, 1)
                testCase.verifyNotEmpty(instances{1}.(propertyName), ...
                    "The property is read from the " + syntax + " document.")
                testCase.verifyEqual(string(instances{1}.serialize()), expectedDocument, ...
                    "The instance read from the " + syntax + " document " + ...
                    "writes the same document as the original.")
            end
        end

        function testRenamedPropertyIsReadFromDecodedStruct(testCase)
        % Code that decodes a document itself builds the instance from
        % the decoded struct, without the deserializer. The renamed
        % property arrives under the spelling jsondecode gives the schema
        % name and must still land in the property the type declares.

            [instance, propertyName, schemaName] = instanceWithRenamedProperty();
            testCase.assumeNotEmpty(instance, ...
                'This model version has no property the schema names differently.')
            expectedDocument = string(instance.serialize());

            decoded = openminds.internal.utility.json.decode(expectedDocument);
            testCase.assertTrue(isfield(decoded, matlab.lang.makeValidName(schemaName)), ...
                "The decoded struct must carry the decoded schema name for this test to mean anything.")

            copy = feval(class(instance), decoded);

            testCase.verifyNotEmpty(copy.(propertyName))
            testCase.verifyEqual(string(copy.serialize()), expectedDocument)
        end
    end

    methods (Test) % Malformed documents

        function testDuplicateIdentifiersAreReported(testCase)
        % Two nodes with one identifier cannot both be the target of a
        % link. The first is kept and the second reported as unreadable,
        % so a partial read is visible.

            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode("_:duplicate", "First"), ...
                DeserializerTest.personNode("_:duplicate", "Second"));

            instances = testCase.verifyWarning(@() testCase.deserialize(document), ...
                'openMINDS:Deserializer:UnreadableNodes');

            testCase.assertNumElements(instances, 1)
            testCase.verifyEqual(instances{1}.givenName, "First", ...
                'The first node with the identifier is the one kept.')
        end
    end

    methods (Test) % Node identifiers

        function testMalformedIdentifierIsAnErrorInStrictMode(testCase, MalformedIdentifier)
        % A node's @id must be an absolute IRI or a blank node identifier.
        % A strict read rejects any other identifier, names it and says
        % why. Control characters are named by their JSON escape.

            identifier = MalformedIdentifier(1);
            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode(identifier, "Ada"));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                [sprintf('"%s"', identifier), MalformedIdentifier(2)])
        end

        function testNonStringIdentifierIsAnErrorInStrictMode(testCase, NonStringIdentifier)
        % An @id that is a number, a boolean or null is not an identifier.

            document = DeserializerTest.collectionDocument(sprintf( ...
                '{"@id": %s, "@type": "%sPerson", "givenName": "Ada", "preferredName": "Ada"}', ...
                NonStringIdentifier, DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                NonStringIdentifier + ": the @id is not a string")
        end

        function testRelativeReferenceIsAnErrorInStrictMode(testCase)
        % An identifier without a scheme is a relative reference, which
        % this library does not resolve against a base IRI.

            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode("12345", "Ada"));

            DeserializerTest.verifyStrictReadFails(testCase, document, "the @id is a relative reference")
        end

        function testWellFormedIdentifierIsReadInStrictMode(testCase, WellFormedIdentifier)
        % Absolute IRIs of any scheme and blank node identifiers are read.

            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode(WellFormedIdentifier, "Ada"));

            instances = testCase.verifyWarningFree(@() DeserializerTest.deserializeStrictly(document));

            testCase.assertNumElements(instances, 1)
            testCase.verifyEqual(string(instances{1}.id), WellFormedIdentifier)
        end

        function testEmbeddedObjectIdentifierIsNotCheckedInStrictMode(testCase)
        % An embedded object sits inside the node that holds it, and the
        % openMINDS schemas accept any string as its @id. Only the @id of
        % a node of the graph must be an IRI.

            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:circle-1", "@type": "%sCircle", ', ...
                 '"radius": {"@id": "radius 1", "@type": "%sQuantitativeValue", "value": 2}}'], ...
                DeserializerTest.TypeIRI, DeserializerTest.TypeIRI));

            instances = testCase.verifyWarningFree(@() DeserializerTest.deserializeStrictly(document));

            testCase.verifyNumElements(instances, 1)
        end

        function testMalformedIdentifierIsReadByDefault(testCase)
        % The identifier check belongs to the strict read. A default read
        % keeps the node and its identifier.

            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode("person 1", "Ada"));

            instances = testCase.deserialize(document);

            testCase.assertNumElements(instances, 1)
            testCase.verifyEqual(string(instances{1}.id), "person 1")
        end
    end

    methods (Test) % Required properties

        function testMissingRequiredPropertyIsAnErrorInStrictMode(testCase)
        % Under the error policy a node that lacks a property its schema
        % requires is unreadable, and the error names the node and the
        % property.

            document = DeserializerTest.collectionDocument(sprintf( ...
                '{"@id": "_:person-1", "@type": "%sPerson", "givenName": "Ada"}', ...
                DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                "_:person-1: required properties are missing: preferredName")
        end

        function testMissingRequiredPropertyIsReadByDefault(testCase)
        % Under the default policy a node that lacks a required property is
        % read as it is.

            document = DeserializerTest.collectionDocument(sprintf( ...
                '{"@id": "_:person-1", "@type": "%sPerson", "givenName": "Ada"}', ...
                DeserializerTest.TypeIRI));

            instances = testCase.verifyWarningFree(@() testCase.deserialize(document));

            testCase.assertNumElements(instances, 1)
            testCase.verifyEqual(instances{1}.givenName, "Ada")
        end

        function testNodeWithRequiredPropertiesIsReadInStrictMode(testCase)
            document = DeserializerTest.collectionDocument(sprintf( ...
                '{"@id": "_:person-1", "@type": "%sPerson", "preferredName": "Ada"}', ...
                DeserializerTest.TypeIRI));

            instances = testCase.verifyWarningFree( ...
                @() DeserializerTest.deserializeStrictly(document));

            testCase.verifyNumElements(instances, 1)
        end

        function testMissingRequiredPropertyOfEmbeddedValueIsNamedInStrictMode(testCase)
        % An embedded value is checked against the schema of its own
        % type. The error gives the path from the node to the property,
        % with the position of the value when the property holds a list.

            quantitativeValue = DeserializerTest.TypeIRI + "QuantitativeValue";
            document = DeserializerTest.collectionDocument( ...
                sprintf(['{"@id": "_:circle-1", "@type": "%sCircle", ', ...
                    '"radius": {"@type": "%s"}}'], ...
                    DeserializerTest.TypeIRI, quantitativeValue), ...
                sprintf(['{"@id": "_:ellipse-1", "@type": "%sEllipse", "diameters": [', ...
                    '{"@type": "%s", "value": 2}, {"@type": "%s"}]}'], ...
                    DeserializerTest.TypeIRI, quantitativeValue, quantitativeValue));

            DeserializerTest.verifyStrictReadFails(testCase, document, [ ...
                "_:circle-1: required properties are missing: radius.value", ...
                "_:ellipse-1: required properties are missing: diameters(2).value"])
        end

        function testValueInListOfOneHasPositionInStrictMode(testCase)
        % A list of one decodes like a single value. The path still gives
        % the position, because the property holds a list.

            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:list-1", "@type": "%sPropertyValueList", ', ...
                 '"propertyValuePair": [{"@type": "%sStringProperty", "name": "colour"}]}'], ...
                DeserializerTest.TypeIRI, DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                "_:list-1: required properties are missing: propertyValuePair(1).value")
        end

        function testEmbeddedValueWithOnlyIdIsCheckedInStrictMode(testCase)
        % A property with one embedded type builds that type from any
        % value, so a value with an @id and no @type is checked as it.

            document = DeserializerTest.collectionDocument(sprintf( ...
                '{"@id": "_:circle-1", "@type": "%sCircle", "radius": {"@id": "_:radius-1"}}', ...
                DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                "_:circle-1: required properties are missing: radius.value")
        end

        function testEmbeddedValueIsCheckedAgainstDeclaredTypeInStrictMode(testCase)
        % A property with one embedded type builds that type whatever
        % @type the value carries, so the value is checked against it.

            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:circle-1", "@type": "%sCircle", ', ...
                 '"radius": {"@type": "%sQuantitativeValueRange", "minValue": 1}}'], ...
                DeserializerTest.TypeIRI, DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                "_:circle-1: required properties are missing: radius.value")
        end

        function testNestedEmbeddedValueIsCheckedInStrictMode(testCase)
        % A value embedded in an embedded value is checked too, and named
        % by its full path from the node.

            quantitativeValue = DeserializerTest.TypeIRI + "QuantitativeValue";
            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:viewer-1", "@type": "%sViewerSpecification", ', ...
                 '"anchorPoint": [{"@type": "%s", "value": 1}, {"@type": "%s", "value": 2}], ', ...
                 '"cameraPosition": {"@type": "%sCoordinatePoint", ', ...
                 '"coordinateFramework": {"@id": "https://example.org/frameworks/1"}, ', ...
                 '"coordinates": [{"@type": "%s", "value": 1}, {"@type": "%s"}]}}'], ...
                DeserializerTest.TypeIRI, quantitativeValue, quantitativeValue, ...
                DeserializerTest.TypeIRI, quantitativeValue, quantitativeValue));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                "_:viewer-1: required properties are missing: cameraPosition.coordinates(2).value")
        end

        function testMissingPropertyIsNamedBySchemaNameInStrictMode(testCase)
        % A property whose schema name is not a valid MATLAB identifier is
        % reported under its schema name, which is the key the document
        % lacks, also as part of a path.

            quantitativeValue = DeserializerTest.TypeIRI + "QuantitativeValue";
            sharedProperties = sprintf( ...
                ['"dataLocation": {"@id": "https://example.org/files/stack.tif"}, ', ...
                 '"dimension": [512, 512], ', ...
                 '"pixelSize": [{"@type": "%s", "value": 1}, {"@type": "%s", "value": 1}]'], ...
                quantitativeValue, quantitativeValue);
            document = DeserializerTest.collectionDocument( ...
                sprintf('{"@id": "_:stack-1", "@type": "%sGridImageStack", %s}', ...
                    DeserializerTest.TypeIRI, sharedProperties), ...
                sprintf('{"@id": "_:stack-2", "@type": "%sGridImageStack", %s, "z-stepSize": {"@type": "%s"}}', ...
                    DeserializerTest.TypeIRI, sharedProperties, quantitativeValue));

            DeserializerTest.verifyStrictReadFails(testCase, document, [ ...
                "_:stack-1: required properties are missing: z-stepSize", ...
                "_:stack-2: required properties are missing: z-stepSize.value"])
        end

        function testEmbeddedValueIsCheckedAgainstItsOwnTypeInStrictMode(testCase)
        % A property that accepts several embedded types is checked
        % against the type the value names, not the first one declared.

            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:state-1", "@type": "%sTissueSampleState", ', ...
                 '"relativeTimeIndication": {"@type": "%sQuantitativeValueRange", "minValue": 1}}'], ...
                DeserializerTest.TypeIRI, DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                "_:state-1: required properties are missing: relativeTimeIndication.maxValue")
        end

        function testRequiredPropertyUnderSchemaNameIsFoundInStrictMode(testCase)
        % A required property whose schema name is not a valid MATLAB
        % identifier is present under the spelling decoding gives it.

            quantitativeValue = DeserializerTest.TypeIRI + "QuantitativeValue";
            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:stack-1", "@type": "%sGridImageStack", ', ...
                 '"dataLocation": {"@id": "https://example.org/files/stack.tif"}, ', ...
                 '"dimension": [512, 512], ', ...
                 '"pixelSize": [{"@type": "%s", "value": 1}, {"@type": "%s", "value": 1}], ', ...
                 '"z-stepSize": {"@type": "%s", "value": 2}}'], ...
                DeserializerTest.TypeIRI, quantitativeValue, quantitativeValue, quantitativeValue));

            instances = testCase.verifyWarningFree( ...
                @() DeserializerTest.deserializeStrictly(document));

            testCase.assertNumElements(instances, 1)
            testCase.verifyNotEmpty(instances{1}.zStepSize)
        end
    end

    methods (Test) % Values of the wrong JSON type

        function testNumberForStringIsAnErrorInStrictMode(testCase)
        % Assigning a number to a string property converts it, so the
        % value is checked before the instance is built.

            document = DeserializerTest.collectionDocument(sprintf( ...
                '{"@id": "_:person-1", "@type": "%sPerson", "preferredName": "Ada", "givenName": 42}', ...
                DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                '_:person-1: property "givenName" holds a number where the schema expects a string')
        end

        function testStringForNumberIsAnErrorInStrictMode(testCase)
            document = DeserializerTest.collectionDocument(sprintf( ...
                '{"@id": "_:value-1", "@type": "%sQuantitativeValue", "value": "2"}', ...
                DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                'property "value" holds a string where the schema expects a number')
        end

        function testNumberForArrayOfStringsIsAnErrorInStrictMode(testCase)
            document = DeserializerTest.collectionDocument(sprintf( ...
                '{"@id": "_:person-1", "@type": "%sPerson", "preferredName": "Ada", "alternateName": 42}', ...
                DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                'property "alternateName" holds a number where the schema expects an array of strings')
        end

        function testArrayItemOfWrongTypeIsAnErrorInStrictMode(testCase)
            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:person-1", "@type": "%sPerson", "preferredName": "Ada", ', ...
                 '"alternateName": ["Ada", 42]}'], DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                'property "alternateName" holds an array with a number where the schema expects an array of strings')
        end

        function testArrayForStringIsAnErrorInStrictMode(testCase)
            document = DeserializerTest.collectionDocument(sprintf( ...
                '{"@id": "_:person-1", "@type": "%sPerson", "preferredName": "Ada", "givenName": ["Ada"]}', ...
                DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                'property "givenName" holds an array where the schema expects a string')
        end

        function testNumberForLinkIsAnErrorInStrictMode(testCase)
            document = DeserializerTest.collectionDocument(sprintf( ...
                '{"@id": "_:person-1", "@type": "%sPerson", "preferredName": "Ada", "contactInformation": 42}', ...
                DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                'property "contactInformation" holds a number where the schema expects an object')
        end

        function testWrongTypeInEmbeddedNodeIsAnErrorInStrictMode(testCase)
        % An embedded node is checked with the class of its type and its
        % property is named by its path from the node.

            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode("_:person-1", "Ada"), ...
                DeserializerTest.bookNode(sprintf( ...
                    '"copyright": {"@type": "%sCopyright", "holder": [{"@id": "_:person-1"}], "year": 2024}', ...
                    DeserializerTest.TypeIRI)));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                'property "copyright.year" holds a number where the schema expects an array of strings')
        end

        function testEmbeddedNodeWithOtherTypeIsCheckedInStrictMode(testCase)
        % A property with one embedded type is checked against that type,
        % whatever the @type of the embedded node says.

            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode("_:person-1", "Ada"), ...
                DeserializerTest.bookNode(sprintf( ...
                    '"copyright": {"@type": "%sCopyrights", "holder": [{"@id": "_:person-1"}], "year": 2024}', ...
                    DeserializerTest.TypeIRI)));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                'property "copyright.year" holds a number where the schema expects an array of strings')
        end

        function testEmbeddedNodeIsMatchedByTypeInStrictMode(testCase)
        % A property with several embedded types checks an embedded node
        % with the type its @type names.

            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode("_:person-1", "Ada"), ...
                sprintf(['{"@id": "_:source-1", "@type": "%sProductSource", "productName": "Saline", ', ...
                    '"provider": {"@id": "_:person-1"}, ', ...
                    '"purity": {"@type": "%sQuantitativeValue", "value": "2"}}'], ...
                    DeserializerTest.TypeIRI, DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                'property "purity.value" holds a string where the schema expects a number')
        end

        function testListOfEmbeddedNodesIsNamedByIndexInStrictMode(testCase)
            contributionType = "https://openminds.om-i.org/instances/contributionType/acquisition";
            contribution = sprintf(['{"@type": "%sContribution", ', ...
                '"contributor": [{"@id": "_:person-1"}], "type": %%s}'], DeserializerTest.TypeIRI);
            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode("_:person-1", "Ada"), ...
                DeserializerTest.bookNode(sprintf('"contribution": [%s, %s]', ...
                    sprintf(contribution, sprintf('{"@id": "%s"}', contributionType)), ...
                    sprintf(contribution, '42'))));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                'property "contribution(2).type" holds a number where the schema expects an object')
        end

        function testListOfOneEmbeddedNodeIsNamedByIndexInStrictMode(testCase)
        % A list of one embedded node decodes to the node itself, so the
        % index is given by what the schema allows for the property.

            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode("_:person-1", "Ada"), ...
                DeserializerTest.bookNode(sprintf(['"contribution": [{"@type": "%sContribution", ', ...
                    '"contributor": [{"@id": "_:person-1"}], "type": 42}]'], DeserializerTest.TypeIRI)));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                'property "contribution(1).type" holds a number where the schema expects an object')
        end

        function testRenamedPropertyIsNamedAsInTheSchemaInStrictMode(testCase)
        % A property whose schema name is not a valid MATLAB identifier is
        % reported under the schema name, which is the name the document
        % carries.

            quantitativeValue = DeserializerTest.TypeIRI + "QuantitativeValue";
            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:stack-1", "@type": "%sGridImageStack", ', ...
                 '"dataLocation": {"@id": "https://example.org/files/stack.tif"}, ', ...
                 '"dimension": [512, 512], ', ...
                 '"pixelSize": [{"@type": "%s", "value": 1}, {"@type": "%s", "value": 1}], ', ...
                 '"z-stepSize": {"@type": "%s", "value": "2"}}'], ...
                DeserializerTest.TypeIRI, quantitativeValue, quantitativeValue, quantitativeValue));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                'property "z-stepSize.value" holds a string where the schema expects a number')
        end

        function testFractionInListOfIntegersIsAnErrorInStrictMode(testCase)
            document = DeserializerTest.collectionDocument( ...
                sprintf(['{"@id": "_:file-1", "@type": "%sFile", ', ...
                    '"IRI": "https://example.org/image.tif", "name": "image.tif"}'], DeserializerTest.TypeIRI), ...
                sprintf(['{"@id": "_:image-1", "@type": "%sGridImage", ', ...
                    '"dataLocation": {"@id": "_:file-1"}, "dimension": [512, 4.5], ', ...
                    '"pixelSize": [{"@type": "%sQuantitativeValue", "value": 1}, ', ...
                    '{"@type": "%sQuantitativeValue", "value": 2}]}'], ...
                    DeserializerTest.TypeIRI, DeserializerTest.TypeIRI, DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                'property "dimension" holds an array with a number where the schema expects an array of integers')
        end

        function testFractionForIntegerIsAnErrorInStrictMode(testCase)
            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:polygon-1", "@type": "%sRegularPolygon", "numberOfSides": 4.5, ', ...
                 '"circumradius": {"@type": "%sQuantitativeValue", "value": 2}}'], ...
                DeserializerTest.TypeIRI, DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                'property "numberOfSides" holds a number where the schema expects an integer')
        end

        function testValuesOfTheRightTypeAreReadInStrictMode(testCase)
        % Arrays of one or more items, embedded nodes, links and whole
        % numbers for integers are of the type their properties expect,
        % and the nodes are read.

            document = DeserializerTest.collectionDocument( ...
                sprintf(['{"@id": "_:contact-1", "@type": "%sContactInformation", ', ...
                    '"email": ["ada@example.org"]}'], DeserializerTest.TypeIRI), ...
                sprintf(['{"@id": "_:person-1", "@type": "%sPerson", "preferredName": "Ada", ', ...
                    '"givenName": "Ada", "alternateName": ["A. L.", "Ada"], ', ...
                    '"contactInformation": {"@id": "_:contact-1"}}'], DeserializerTest.TypeIRI), ...
                DeserializerTest.bookNode(sprintf( ...
                    '"copyright": {"@type": "%sCopyright", "holder": [{"@id": "_:person-1"}], "year": ["2024"]}', ...
                    DeserializerTest.TypeIRI)), ...
                sprintf(['{"@id": "_:value-1", "@type": "%sQuantitativeValue", ', ...
                    '"value": 2, "uncertainty": [1, 3]}'], DeserializerTest.TypeIRI), ...
                sprintf(['{"@id": "_:polygon-1", "@type": "%sRegularPolygon", "numberOfSides": 4, ', ...
                    '"circumradius": {"@type": "%sQuantitativeValue", "value": 2}}'], ...
                    DeserializerTest.TypeIRI, DeserializerTest.TypeIRI));

            instances = DeserializerTest.deserializeStrictly(document);

            testCase.verifyNumElements(instances, 5)
        end

        function testStringForArrayOfStringsIsAnErrorInStrictMode(testCase)
        % A single string decodes differently from an array of one
        % string, so it is reported.

            document = DeserializerTest.collectionDocument(sprintf( ...
                '{"@id": "_:person-1", "@type": "%sPerson", "preferredName": "Ada", "alternateName": "A. L."}', ...
                DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                'property "alternateName" holds a string where the schema expects an array of strings')
        end

        function testEmptyStringForArrayOfStringsIsAnErrorInStrictMode(testCase)
        % An empty string is assigned to a text property, so it is checked
        % as any other string.

            document = DeserializerTest.collectionDocument(sprintf( ...
                '{"@id": "_:person-1", "@type": "%sPerson", "preferredName": "Ada", "alternateName": ""}', ...
                DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                'property "alternateName" holds a string where the schema expects an array of strings')
        end

        function testEmptyStringForNumberIsAnErrorInStrictMode(testCase)
            document = DeserializerTest.collectionDocument(sprintf( ...
                '{"@id": "_:value-1", "@type": "%sQuantitativeValue", "value": ""}', ...
                DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                'property "value" holds a string where the schema expects a number')
        end

        function testEmptyStringForLinkIsAnErrorInStrictMode(testCase)
            document = DeserializerTest.collectionDocument(sprintf( ...
                '{"@id": "_:person-1", "@type": "%sPerson", "preferredName": "Ada", "contactInformation": ""}', ...
                DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                'property "contactInformation" holds a string where the schema expects an object')
        end

        function testEmptyStringForStringIsReadInStrictMode(testCase)
            document = DeserializerTest.collectionDocument(sprintf( ...
                '{"@id": "_:person-1", "@type": "%sPerson", "preferredName": "Ada", "givenName": ""}', ...
                DeserializerTest.TypeIRI));

            instances = DeserializerTest.deserializeStrictly(document);

            testCase.assertNumElements(instances, 1)
            testCase.verifyEqual(instances{1}.givenName, "")
        end

        function testNullAndEmptyArrayAreReadInStrictMode(testCase)
        % null and [] are not assigned, so the property keeps no value
        % whatever type it expects.

            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:person-1", "@type": "%sPerson", "preferredName": "Ada", ', ...
                 '"givenName": [], "alternateName": null, "contactInformation": null}'], ...
                DeserializerTest.TypeIRI));

            instances = DeserializerTest.deserializeStrictly(document);

            testCase.assertNumElements(instances, 1)
            testCase.verifyEmpty(instances{1}.givenName)
            testCase.verifyEmpty(instances{1}.alternateName)
            testCase.verifyEmpty(instances{1}.contactInformation)
        end

        function testSerializedListOfOneValueIsReadInStrictMode(testCase)
        % A document the serializer writes is read in strict mode, also
        % when a list property holds one value.

            person = openminds.core.Person(preferredName="Ada", alternateName="A. L.");
            document = string(person.serialize());

            instances = DeserializerTest.deserializeStrictly(document);

            testCase.assertNumElements(instances, 1)
            testCase.verifyEqual(instances{1}.alternateName, "A. L.")
        end

        function testWrongTypeIsReadUnderDefaultPolicy(testCase)
        % Values are checked only in strict mode. Under the default policy
        % the value is converted to the type of the property.

            document = DeserializerTest.collectionDocument(sprintf( ...
                '{"@id": "_:person-1", "@type": "%sPerson", "preferredName": "Ada", "givenName": 42}', ...
                DeserializerTest.TypeIRI));

            instances = testCase.verifyWarningFree(@() testCase.deserialize(document));

            testCase.assertNumElements(instances, 1)
            testCase.verifyEqual(instances{1}.givenName, "42")
        end
    end

    methods (Test) % Types and links the model does not accept, read strictly

        function testUnknownTypeIsUnreadableNodeInStrictMode(testCase)
        % A @type in the openMINDS namespace that names no type of the
        % model makes that node unreadable. A strict read reports it, by
        % identifier, with the other unreadable nodes.

            document = DeserializerTest.collectionDocument( ...
                sprintf('{"@id": "_:unknown-1", "@type": "%sNotAType"}', DeserializerTest.TypeIRI), ...
                DeserializerTest.personNode("_:person-1", "Ada"));

            DeserializerTest.verifyStrictReadFails(testCase, document, ["_:unknown-1", "NotAType"])
        end

        function testLinkToDisallowedTypeIsUnreadableNodeInStrictMode(testCase)
        % contactInformation accepts only ContactInformation. A link from
        % it to a Person node is reported for the node holding the link,
        % naming the property, rather than raised by the property setter.

            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode("_:person-2", "Grace"), ...
                sprintf(['{"@id": "_:person-1", "@type": "%sPerson", "preferredName": "Ada", ', ...
                    '"contactInformation": {"@id": "_:person-2"}}'], ...
                    DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                ["_:person-1", "contactInformation", "openminds.core.actors.Person"])
        end

        function testNodeWithSeveralDisallowedLinksIsOneNodeInStrictMode(testCase)
        % Each link is named, but the node holding them is counted once.

            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode("_:person-2", "Grace"), ...
                DeserializerTest.personNode("_:person-3", "Alan"), ...
                sprintf(['{"@id": "_:person-1", "@type": "%sPerson", "preferredName": "Ada", ', ...
                    '"contactInformation": {"@id": "_:person-2"}, ', ...
                    '"digitalIdentifier": [{"@id": "_:person-3"}]}'], ...
                    DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                ["1 of the nodes", "_:person-1", "ContactInformation; the property", ...
                "digitalIdentifier"])
        end

        function testDisallowedLinkOfNodeWithoutIdentifierInStrictMode(testCase)
        % A node written without an @id is given a generated identifier
        % that is not in the document. It is reported as a node without
        % an identifier, as when it cannot be built.

            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode("_:person-2", "Grace"), ...
                sprintf(['{"@type": "%sPerson", "preferredName": "Ada", ', ...
                    '"contactInformation": {"@id": "_:person-2"}}'], ...
                    DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                ["<node without an identifier>", "contactInformation"])
        end

        function testDisallowedLinkIsReportedUnderLinkingNodeInStrictMode(testCase)
        % The funder of _:funding-1 is _:person-1, an accepted link. The
        % contactInformation of _:person-1 links to another Person. The
        % node holding that link is _:person-1, reached through the
        % funder link, not _:funding-1.

            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode("_:person-2", "Grace"), ...
                sprintf(['{"@id": "_:person-1", "@type": "%sPerson", "preferredName": "Ada", ', ...
                    '"contactInformation": {"@id": "_:person-2"}}'], ...
                    DeserializerTest.TypeIRI), ...
                sprintf(['{"@id": "_:funding-1", "@type": "%sFunding", ', ...
                    '"funder": {"@id": "_:person-1"}}'], DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                ["_:person-1", "contactInformation"])

            try
                DeserializerTest.deserializeStrictly(document);
            catch exception
                testCase.verifyFalse(contains(exception.message, "_:funding-1"), ...
                    "The accepted link of _:funding-1 is not reported: " + exception.message)
            end
        end

        function testLinkToDisallowedTypeInMixedTypePropertyInStrictMode(testCase)
        % funder accepts an Organization or a Person.

            document = DeserializerTest.collectionDocument( ...
                sprintf(['{"@id": "_:contact-1", "@type": "%sContactInformation", ', ...
                    '"email": ["ada@example.org"]}'], DeserializerTest.TypeIRI), ...
                sprintf(['{"@id": "_:funding-1", "@type": "%sFunding", ', ...
                    '"funder": {"@id": "_:contact-1"}}'], DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ["_:funding-1", "funder"])
        end

        function testInstanceIriOfDisallowedTypeInMixedTypePropertyInStrictMode(testCase)
        % A link to a controlled instance of the library that the
        % property does not accept is reported for the node holding it.

            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:funding-1", "@type": "%sFunding", ', ...
                '"funder": {"@id": "https://openminds.om-i.org/instances/unitOfMeasurement/second"}}'], ...
                DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, "_:funding-1")
        end

        function testDisallowedLinkIsNamedAsWrittenInStrictMode(testCase)
        % The report names the target of a disallowed link by the
        % identifier the link has in the document. This link uses the
        % pre-v4 namespace, so the instance taken from the library has
        % another identifier.

            termIRI = "https://openminds.ebrains.eu/instances/unitOfMeasurement/second";
            document = DeserializerTest.collectionDocument(sprintf( ...
                '{"@id": "_:funding-1", "@type": "%sFunding", "funder": {"@id": "%s"}}', ...
                DeserializerTest.TypeIRI, termIRI));

            testCase.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture( ...
                ["openMINDS:ControlledTerm:UnknownInstanceName", ...
                "openMINDS:MixedTypeSet:ControlledInstanceNotFound"]))

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                ["_:funding-1", "links to """ + termIRI + """"])
        end

        function testLinkToTermMissingFromLibraryInStrictMode(testCase)
        % A link to a controlled term the library lacks, in a property
        % that allows one type, names a node the reader cannot resolve.

            termIRI = "https://openminds.om-i.org/instances/subjectAttribute/notInLibrary";
            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:state-1", "@type": "%sSubjectGroupState", ', ...
                '"ageCategory": [{"@id": "https://openminds.om-i.org/instances/ageCategory/adult"}], ', ...
                '"attribute": [{"@id": "%s"}]}'], ...
                DeserializerTest.TypeIRI, termIRI));
            testCase.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture( ...
                "openMINDS:ControlledTerm:UnknownInstanceName"))

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                ["_:state-1", "attribute", termIRI])

            instances = testCase.verifyWarning(@() testCase.deserialize(document), ...
                "openMINDS:Deserializer:UnresolvedLinks");
            testCase.assertNumElements(instances, 1)
            attribute = instances{1}.attribute;
            testCase.verifyEqual(attribute.id, termIRI)
            testCase.verifyTrue(attribute.IsReference)
        end

        function testControlledTermLinkToDisallowedTypeInStrictMode(testCase)
        % countryOfFormation accepts only a SovereignState, a controlled
        % term. A link from it to an IRI that is not an openMINDS
        % instance IRI is read as a reference that keeps the IRI, and is
        % checked against the document node with that identifier.

            personId = "https://example.org/person-1";
            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode(personId, "Ada"), ...
                sprintf(['{"@id": "_:organization-1", "@type": "%sOrganization", ', ...
                    '"name": "Example Org", ', ...
                    '"type": {"@id": "https://openminds.om-i.org/instances/organizationType/legalEntity"}, ', ...
                    '"countryOfFormation": {"@id": "%s"}}'], ...
                    DeserializerTest.TypeIRI, personId));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                ["_:organization-1", "countryOfFormation"])
        end

        function testLinkToDisallowedTypeFromEmbeddedInstanceInStrictMode(testCase)
        % An embedded instance holds links of its own. The chemical
        % product of an embedded amount of chemical accepts a chemical
        % mixture, a chemical substance or a molecular entity. The
        % embedded instance is not a node of the document, so the link
        % is reported under the node it is embedded in.

            document = DeserializerTest.collectionDocument( ...
                sprintf(['{"@id": "_:contact-1", "@type": "%sContactInformation", ', ...
                    '"email": ["ada@example.org"]}'], DeserializerTest.TypeIRI), ...
                sprintf(['{"@id": "_:contact-2", "@type": "%sContactInformation", ', ...
                    '"email": ["grace@example.org"]}'], DeserializerTest.TypeIRI), ...
                sprintf(['{"@id": "_:mixture-1", "@type": "%sChemicalMixture", ', ...
                    '"type": {"@id": "https://openminds.om-i.org/instances/chemicalMixtureType/solution"}, ', ...
                    '"hasPart": [', ...
                    '{"@type": "%sAmountOfChemical", "chemicalProduct": {"@id": "_:contact-1"}}, ', ...
                    '{"@type": "%sAmountOfChemical", "chemicalProduct": {"@id": "_:contact-2"}}]}'], ...
                    DeserializerTest.TypeIRI, DeserializerTest.TypeIRI, DeserializerTest.TypeIRI));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                ["_:mixture-1", "chemicalProduct", "openminds.chemicals.AmountOfChemical"])
        end

        function testUnresolvableInstanceIriIsKeptAsReference(testCase, UnresolvableInstanceIri)
        % A link to an openMINDS instance IRI that the instance library
        % cannot resolve is kept as a reference, so it is written back as
        % it was, and the link is reported.

            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode("_:person-2", "Grace"), ...
                sprintf(['{"@id": "_:person-1", "@type": "%sPerson", "givenName": "Ada", ', ...
                    '"contactInformation": {"@id": "%s"}}'], ...
                    DeserializerTest.TypeIRI, UnresolvableInstanceIri));

            instances = testCase.verifyWarning( ...
                @() testCase.deserialize(document), ...
                'openMINDS:Deserializer:UnresolvedLinks');

            testCase.assertNumElements(instances, 2)
            person = DeserializerTest.findById(instances, "_:person-1");
            testCase.verifyTrue(person.contactInformation.isReference())
            testCase.verifyEqual(person.contactInformation.id, UnresolvableInstanceIri)
        end

        function testUnresolvableInstanceIriIsUnreadableNodeInStrictMode(testCase, UnresolvableInstanceIri)
            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode("_:person-2", "Grace"), ...
                sprintf(['{"@id": "_:person-1", "@type": "%sPerson", "givenName": "Ada", ', ...
                    '"preferredName": "Ada", "contactInformation": {"@id": "%s"}}'], ...
                    DeserializerTest.TypeIRI, UnresolvableInstanceIri));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                ["1 of the nodes", "_:person-1", "contactInformation", UnresolvableInstanceIri])
        end

        function testUnresolvableLinksOfNodesWithoutIdentifierInStrictMode(testCase)
        % Two nodes without an @id share one label in the report, and are
        % still counted as two nodes.

            node = sprintf(['{"@type": "%sPerson", "givenName": "Ada", "preferredName": "Ada", ', ...
                '"contactInformation": {"@id": "%s"}}'], ...
                DeserializerTest.TypeIRI, "https://openminds.om-i.org/instances/notAType/foo");
            document = DeserializerTest.collectionDocument(node, node);

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                ["2 of the nodes", "<node without an identifier>"])
        end

        function testAcceptedLinksAreWiredInStrictMode(testCase)
        % A strict read wires a link to a node of an accepted type, here
        % one of the types of a mixed-type property, and keeps a
        % controlled term that was taken from the instance library when
        % its node was built.

            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode("_:person-1", "Ada"), ...
                sprintf(['{"@id": "_:funding-1", "@type": "%sFunding", ', ...
                    '"funder": {"@id": "_:person-1"}}'], DeserializerTest.TypeIRI), ...
                sprintf(['{"@id": "_:square-1", "@type": "%sSquare", ', ...
                    '"sideLength": {"@type": "%sQuantitativeValue", "value": 2, ', ...
                    '"unit": {"@id": "https://openminds.om-i.org/instances/unitOfMeasurement/second"}}}'], ...
                    DeserializerTest.TypeIRI, DeserializerTest.TypeIRI));

            instances = testCase.verifyWarningFree( ...
                @() DeserializerTest.deserializeStrictly(document));

            funding = DeserializerTest.findById(instances, "_:funding-1");
            testCase.assertNotEmpty(funding)
            testCase.verifyEqual(funding.funder.preferredName, "Ada")

            square = DeserializerTest.findById(instances, "_:square-1");
            testCase.assertNotEmpty(square)
            testCase.verifyEqual(square.sideLength.unit.name, "second", ...
                'The controlled term from the instance library is kept.')
        end

        function testTypeOutsideTheNamespacesRaisesInStrictMode(testCase)
        % A type outside the openMINDS namespaces means the document was
        % written for another model. That is a document-level error, not
        % an unreadable node, under either policy.

            document = DeserializerTest.collectionDocument( ...
                '{"@id": "_:other-1", "@type": "https://example.org/types/Person"}');

            testCase.verifyError(@() DeserializerTest.deserializeStrictly(document), ...
                'OPENMINDS_MATLAB:Types:InvalidAtType')
        end
    end

    methods (Test) % Types and links the model does not accept, default policy

        function testUnknownTypeRaisesTypeErrorByDefault(testCase)
        % Only a strict read reports an unknown type name as an
        % unreadable node. The default policy raises the error of the
        % type lookup rather than return a partial result.

            document = DeserializerTest.collectionDocument( ...
                sprintf('{"@id": "_:unknown-1", "@type": "%sNotAType"}', DeserializerTest.TypeIRI), ...
                DeserializerTest.personNode("_:person-1", "Ada"));

            testCase.verifyError(@() testCase.deserialize(document), ...
                'OPENMINDS_MATLAB:Types:UnknownAtType')
        end

        function testLinkToDisallowedTypeIsKeptAsReferenceByDefault(testCase)
        % The default policy reads the node, keeps the link as the
        % reference it was read as, and reports it.

            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode("_:person-2", "Grace"), ...
                sprintf(['{"@id": "_:person-1", "@type": "%sPerson", ', ...
                    '"givenName": "Ada", "contactInformation": [{"@id": "_:person-2"}]}'], ...
                    DeserializerTest.TypeIRI));

            instances = testCase.verifyWarning(@() testCase.deserialize(document), ...
                "openMINDS:Deserializer:DisallowedLinks");

            testCase.verifyLength(instances, 2)
            person = DeserializerTest.findById(instances, "_:person-1");
            contactInformation = person.contactInformation;
            testCase.verifyTrue(contactInformation.isReference())
            testCase.verifyEqual(contactInformation.id, "_:person-2")
        end

        function testInstanceIriOfDisallowedTypeIsKeptAsReferenceByDefault(testCase)
        % usageCondition accepts a License or a UsageAgreement. A link to
        % a library instance of another type stays the reference it was
        % read as.

            speciesIRI = "https://openminds.om-i.org/instances/species/homoSapiens";
            document = DeserializerTest.collectionDocument(sprintf( ...
                ['{"@id": "_:atlas-version-1", "@type": "%sAnatomicalAtlasVersion", ', ...
                '"shortName": "x", "usageCondition": {"@id": "%s"}}'], ...
                DeserializerTest.TypeIRI, speciesIRI));

            testCase.applyFixture(matlab.unittest.fixtures.SuppressedWarningsFixture( ...
                "openMINDS:MixedTypeSet:ControlledInstanceNotFound"))

            instances = testCase.verifyWarning(@() testCase.deserialize(document), ...
                "openMINDS:Deserializer:DisallowedLinks");

            testCase.verifyLength(instances, 1)
            usageCondition = instances{1}.usageCondition(1);
            testCase.verifyClass(usageCondition, "openminds.internal.MixedTypeReference")
            testCase.verifyEqual(usageCondition.id, speciesIRI)
        end
    end

    methods (Test) % List values that break minItems or uniqueItems

        function testLinkedListBreakingMinItemsIsReadByDefault(testCase)
        % Project.hasPart has minItems 2. A project with one part is read,
        % its part is wired to the document node, and the violation is
        % recorded on the project.

            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.projectNode('[{"@id": "_:dataset-1"}]'), ...
                DeserializerTest.datasetNode("_:dataset-1"));

            instances = testCase.deserialize(document);

            testCase.verifyLength(instances, 2)
            project = DeserializerTest.findByClass(instances, "openminds.core.products.Project");
            dataset = DeserializerTest.findByClass(instances, "openminds.core.products.Dataset");
            testCase.verifySameHandle(project.hasPart.Instances{1}, dataset)
            testCase.verifyEqual([project.SchemaViolations.Property], "hasPart")
            testCase.verifyEqual([project.SchemaViolations.Identifier], ...
                "OPENMINDS_MATLAB:PropertyValidators:ListIsTooShort")
        end

        function testLinkedListBreakingUniqueItemsIsReadByDefault(testCase)
            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.projectNode( ...
                    '[{"@id": "_:dataset-1"}, {"@id": "_:dataset-1"}]'), ...
                DeserializerTest.datasetNode("_:dataset-1"));

            instances = testCase.deserialize(document);

            testCase.verifyLength(instances, 2)
            project = DeserializerTest.findByClass(instances, "openminds.core.products.Project");
            testCase.verifyEqual([project.SchemaViolations.Identifier], ...
                "OPENMINDS_MATLAB:PropertyValidator:InstancesMustBeUnique")
        end

        function testLinkedListBreakingMinItemsIsUnreadableInStrictMode(testCase)
            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.projectNode('[{"@id": "_:dataset-1"}]'), ...
                DeserializerTest.datasetNode("_:dataset-1"));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                ["_:project-1", "minimum 2 items"])
        end

        function testListRulesAreCheckedAfterADefaultRead(testCase)
        % The values are kept only while the document is read. Assigning
        % the property afterwards validates as usual.

            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.projectNode('[{"@id": "_:dataset-1"}]'), ...
                DeserializerTest.datasetNode("_:dataset-1"));
            instances = testCase.deserialize(document);
            project = DeserializerTest.findByClass(instances, "openminds.core.products.Project");

            testCase.verifyError(@() set(project, "hasPart", project.hasPart), ...
                "OPENMINDS_MATLAB:PropertyValidators:ListIsTooShort")
        end
    end

    methods (Test) % Links to nodes outside the document

        function testLinksToOneOutsideNodeFromTwoPropertiesKeepTheirClasses(testCase)
        % A link without @type in a property of several types is held as
        % a MixedTypeReference, and in a property of one type as a
        % reference of that type. Two links to one node outside the
        % document, one of each kind, both stay as they were read.

            outsideIRI = "https://example.org/workflow-recipe-version-0";
            nodeA = sprintf(['{"@id": "https://example.org/wrv-a", ', ...
                '"@type": "%sWorkflowRecipeVersion", "hasPart": [{"@id": "%s"}]}'], ...
                DeserializerTest.TypeIRI, outsideIRI);
            nodeB = sprintf(['{"@id": "https://example.org/wrv-b", ', ...
                '"@type": "%sWorkflowRecipeVersion", "isPrecededBy": {"@id": "%s"}}'], ...
                DeserializerTest.TypeIRI, outsideIRI);
            document = DeserializerTest.collectionDocument(nodeA, nodeB);

            instances = testCase.deserialize(document);

            testCase.verifyLength(instances, 2)
            versionB = DeserializerTest.findById(instances, "https://example.org/wrv-b");
            precededBy = versionB.isPrecededBy;
            testCase.verifyClass(precededBy, "openminds.computation.WorkflowRecipeVersion")
            testCase.verifyTrue(precededBy.isReference())
            testCase.verifyEqual(string(precededBy.id), outsideIRI)
        end
    end

    methods (Test) % A link where an embedded value is expected

        function testLinkInEmbeddedPropertyIsReadInEitherOrder(testCase, ThreeNodeOrder)
        % Project.contribution is embedded. A document that writes a link
        % to a Person there is read the same whatever the order of the
        % nodes: the contribution stays the reference it was read as, the
        % link is reported, and the Person is read and wired as its own
        % node.

            projectNode = sprintf(['{"@id": "_:project-1", "@type": "%sProject", ', ...
                '"shortName": "p", "contribution": [{"@id": "_:person-1"}]}'], ...
                DeserializerTest.TypeIRI);
            personNode = sprintf(['{"@id": "_:person-1", "@type": "%sPerson", ', ...
                '"givenName": "Ada", "contactInformation": {"@id": "_:contact-1"}}'], ...
                DeserializerTest.TypeIRI);
            contactNode = sprintf(['{"@id": "_:contact-1", "@type": "%sContactInformation", ', ...
                '"email": "ada@example.org"}'], DeserializerTest.TypeIRI);
            nodes = {projectNode, personNode, contactNode};
            document = DeserializerTest.collectionDocument(nodes{ThreeNodeOrder});

            instances = testCase.verifyWarning(@() testCase.deserialize(document), ...
                "openMINDS:Deserializer:LinksInEmbeddedProperties");

            testCase.verifyLength(instances, 3)
            project = DeserializerTest.findById(instances, "_:project-1");
            person = DeserializerTest.findById(instances, "_:person-1");
            contact = DeserializerTest.findById(instances, "_:contact-1");
            testCase.verifyClass(project.contribution, "openminds.core.actors.Contribution")
            testCase.verifyTrue(project.contribution.isReference())
            testCase.verifySameHandle(person.contactInformation, contact)
        end
    end

    methods (Test) % Order of the nodes

        function testInstancesKeepDocumentOrderAcrossTypes(testCase)
        % Nodes are built grouped by type. The instances come back in the
        % order of the document.

            orcidNode = @(identifier) sprintf(['{"@id": "%s", "@type": "%sORCID", ', ...
                '"identifier": "https://orcid.org/0000-0002-1825-0097"}'], ...
                identifier, DeserializerTest.TypeIRI);
            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode("_:person-1", "Ada"), orcidNode("_:orcid-1"), ...
                DeserializerTest.personNode("_:person-2", "Grace"), orcidNode("_:orcid-2"));

            instances = testCase.deserialize(document);

            identifiers = cellfun(@(instance) string(instance.id), instances);
            testCase.verifyEqual(identifiers, ...
                ["_:person-1", "_:orcid-1", "_:person-2", "_:orcid-2"])
        end

        function testUnreadableNodesAreReportedInDocumentOrder(testCase)
            twoTypesNode = sprintf('{"@id": "_:node-1", "@type": ["%sPerson", "%sORCID"]}', ...
                DeserializerTest.TypeIRI, DeserializerTest.TypeIRI);
            noTypeNode = '{"@id": "_:node-2", "givenName": "Ada"}';
            document = DeserializerTest.collectionDocument(twoTypesNode, noTypeNode);

            message = "";
            try
                DeserializerTest.deserializeStrictly(document);
            catch exception
                message = string(exception.message);
            end

            testCase.verifyLessThan(strfind(message, "_:node-1"), strfind(message, "_:node-2"))
        end
    end

    methods (Test) % A link where an embedded value is expected, reported

        function testLinkInEmbeddedPropertyIsListedByTheVisitor(testCase)
            project = openminds.core.products.Project( ...
                struct("at_id", "_:project-1", ...
                "contribution", struct("at_id", "_:person-1")));

            visitor = openminds.internal.serializer.LinkWiringVisitor({project});
            visitor.visit(project);

            testCase.verifyEqual(string({visitor.LinksInEmbeddedProperties.Identifier}), "_:project-1")
            testCase.verifySubstring(visitor.LinksInEmbeddedProperties.Reason, '"contribution"')
            testCase.verifySubstring(visitor.LinksInEmbeddedProperties.Reason, '"_:person-1"')
        end

        function testLinkInEmbeddedPropertyIsUnreadableInStrictMode(testCase)
            squareNode = sprintf(['{"@id": "_:square-1", "@type": "%sSquare", ', ...
                '"sideLength": {"@id": "_:value-1"}}'], DeserializerTest.TypeIRI);
            document = DeserializerTest.collectionDocument(squareNode);

            % The required check of the first round finds the embedded
            % value without its required properties.
            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                ["_:square-1", "sideLength"])
        end
    end

    methods (Test) % Text that does not match the pattern of its property

        function testTextThatBreaksAPatternIsReadWithAWarning(testCase)
        % The pattern of RORID.identifier does not allow "www.".

            identifier = "https://www.ror.org/01xtthb56";
            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.rorNode("_:ror-1", identifier));

            instances = testCase.verifyWarning(@() testCase.deserialize(document), ...
                "openMINDS:Deserializer:PatternMismatches");

            testCase.assertNumElements(instances, 1)
            testCase.verifyEqual(instances{1}.identifier, identifier)
            testCase.verifyEqual([instances{1}.SchemaViolations.Property], "identifier")

            message = DeserializerTest.warningMessage( ...
                @() testCase.deserialize(document), "openMINDS:Deserializer:PatternMismatches");
            testCase.verifySubstring(message, "_:ror-1")
            testCase.verifySubstring(message, identifier)
        end

        function testTextThatBreaksAPatternIsUnreadableInStrictMode(testCase)
            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.rorNode("_:ror-1", "https://www.ror.org/01xtthb56"));

            DeserializerTest.verifyStrictReadFails(testCase, document, ...
                ["_:ror-1", "must match the following pattern"])
        end

        function testPatternIsCheckedAfterADefaultRead(testCase)
            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.rorNode("_:ror-1", "https://www.ror.org/01xtthb56"));
            instances = testCase.verifyWarning(@() testCase.deserialize(document), ...
                "openMINDS:Deserializer:PatternMismatches");

            testCase.verifyError(@() set(instances{1}, "identifier", "https://www.ror.org/01xtthb56"), ...
                "OPENMINDS_MATLAB:PropertyValidators:TextDoesNotMatchPattern")
        end
    end

    methods (Test) % Links of library instances that the library cannot resolve

        function testUnresolvedLinkOfLibraryInstanceIsReportedOnce(testCase)
        % The parcellation entity version links to a SingleColor, a type
        % the library holds no instances of. The document has no such
        % link, so the one warning names the library instance.

            import matlab.unittest.constraints.IssuesWarnings

            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.tissueSampleNode("_:sample-1"));

            testCase.verifyThat(@() testCase.deserialize(document), IssuesWarnings( ...
                "openMINDS:Deserializer:UnresolvedLibraryLinks", ...
                "RespectingSet", true, "RespectingCount", true))

            message = DeserializerTest.warningMessage( ...
                @() testCase.deserialize(document), "openMINDS:Deserializer:UnresolvedLibraryLinks");
            testCase.verifySubstring(message, DeserializerTest.ParcellationEntityVersionIRI)
            testCase.verifySubstring(message, "/instances/singleColor/")
            testCase.verifyFalse(contains(message, "_:sample-1"))
        end

        function testUnresolvedLinkOfLibraryInstanceIsReadInStrictMode(testCase)
            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.tissueSampleNode("_:sample-1"));

            instances = testCase.verifyWarning( ...
                @() DeserializerTest.deserializeStrictly(document), ...
                "openMINDS:Deserializer:UnresolvedLibraryLinks");

            testCase.assertNumElements(instances, 1)
            testCase.verifyEqual(instances{1}.anatomicalLocation(1).id, ...
                DeserializerTest.ParcellationEntityVersionIRI)
        end

        function testUnresolvedLinksOfDocumentAndLibraryAreReportedApart(testCase)
            missingIRI = "https://openminds.om-i.org/instances/licenses/notALicense";
            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.tissueSampleNode("_:sample-1"), ...
                sprintf(['{"@id": "_:person-1", "@type": "%sPerson", "givenName": "Ada", ', ...
                    '"contactInformation": {"@id": "%s"}}'], ...
                    DeserializerTest.TypeIRI, missingIRI));

            testCase.verifyWarning(@() testCase.deserialize(document), ...
                "openMINDS:Deserializer:UnresolvedLibraryLinks");
            message = DeserializerTest.warningMessage( ...
                @() testCase.deserialize(document), "openMINDS:Deserializer:UnresolvedLinks");
            testCase.verifySubstring(message, "_:person-1")
            testCase.verifySubstring(message, missingIRI)
            testCase.verifyFalse(contains(message, "singleColor"))
        end
    end

    methods (Test) % Library instances shared within a read

        function testLinksToOneLibraryTermShareOneObject(testCase)
            maleIRI = "https://openminds.om-i.org/instances/biologicalSex/male";
            subjectNode = @(identifier) sprintf(['{"@id": "%s", "@type": "%sSubject", ', ...
                '"lookupLabel": "%s", "biologicalSex": {"@id": "%s"}}'], ...
                identifier, DeserializerTest.TypeIRI, identifier, maleIRI);
            document = DeserializerTest.collectionDocument( ...
                subjectNode("_:subject-1"), subjectNode("_:subject-2"));

            instances = testCase.deserialize(document);

            testCase.verifyEqual(instances{1}.biologicalSex.name, "male")
            testCase.verifySameHandle(instances{1}.biologicalSex, instances{2}.biologicalSex)
        end

        function testTermsCreatedOutsideAReadAreSeparateObjects(testCase)
            document = DeserializerTest.collectionDocument( ...
                DeserializerTest.personNode("_:person-1", "Ada"));
            testCase.deserialize(document);

            first = openminds.controlledterms.BiologicalSex("male");
            second = openminds.controlledterms.BiologicalSex("male");
            testCase.verifyNotSameHandle(first, second)
        end
    end

    methods (Access = private)
        function instances = deserialize(~, documents)
            deserializer = openminds.internal.serializer.JsonLdDeserializer();
            instances = deserializer.deserialize(documents);
        end
    end

    methods (Static, Access = private)
        function instances = deserializeStrictly(documents)
        % Read JSON-LD text with UnreadableNodePolicy="error".

            deserializer = openminds.internal.serializer.JsonLdDeserializer( ...
                UnreadableNodePolicy="error");
            instances = deserializer.deserialize(documents);
        end

        function verifyStrictReadFails(testCase, documents, expectedText)
        % Verify that a strict read raises openMINDS:Deserializer:UnreadableNodes and that the
        % message contains expectedText (string array: every element must appear).

            exception = MException.empty();
            try
                DeserializerTest.deserializeStrictly(documents);
            catch exception
                % Checked below.
            end

            testCase.assertNotEmpty(exception, 'Reading under the error policy should fail.')
            testCase.verifyEqual(string(exception.identifier), ...
                "openMINDS:Deserializer:UnreadableNodes")
            for expectedPart = reshape(string(expectedText), 1, [])
                testCase.verifySubstring(exception.message, char(expectedPart))
            end
        end

        function document = collectionDocument(varargin)
        % Wrap node documents in a collection document with an @graph.

            document = sprintf( ...
                '{"@context": {"@vocab": "https://openminds.om-i.org/props/"}, "@graph": [%s]}', ...
                strjoin(varargin, ', '));
            document = string(document);
        end

        function node = personNode(identifier, givenName)
            node = sprintf(['{"@id": "%s", "@type": "%sPerson", "givenName": "%s", ', ...
                '"preferredName": "%s"}'], identifier, DeserializerTest.TypeIRI, givenName, givenName);
        end

        function message = warningMessage(readFunction, warningId)
        % Message of a warning with the given identifier, "" if it is not raised.
        % The warning is raised as an error, so the read ends there.

            message = "";
            previousState = warning("error", warningId);
            restoreState = onCleanup(@() warning(previousState));
            try
                readFunction();
            catch exception
                if string(exception.identifier) ~= warningId
                    rethrow(exception)
                end
                message = string(exception.message);
            end
        end

        function node = rorNode(identifier, value)
            node = sprintf('{"@id": "%s", "@type": "%sRORID", "identifier": "%s"}', ...
                identifier, DeserializerTest.TypeIRI, value);
        end

        function node = tissueSampleNode(identifier)
        % A TissueSample with its required properties, located in a library instance.
            node = sprintf(['{"@id": "%s", "@type": "%sTissueSample", ', ...
                '"origin": {"@id": "https://example.org/origin-1"}, ', ...
                '"species": {"@id": "https://openminds.om-i.org/instances/species/homoSapiens"}, ', ...
                '"studiedState": [{"@id": "https://example.org/state-1"}], ', ...
                '"type": {"@id": "https://openminds.om-i.org/instances/tissueSampleType/tissueSlice"}, ', ...
                '"anatomicalLocation": [{"@id": "%s"}]}'], ...
                identifier, DeserializerTest.TypeIRI, DeserializerTest.ParcellationEntityVersionIRI);
        end

        function node = projectNode(hasPart)
        % A Project node with the given JSON list as hasPart.
            node = sprintf(['{"@id": "_:project-1", "@type": "%sProject", ', ...
                '"shortName": "p", "fullName": "A project", "description": "d", ', ...
                '"hasPart": %s}'], DeserializerTest.TypeIRI, hasPart);
        end

        function node = datasetNode(identifier)
            node = sprintf(['{"@id": "%s", "@type": "%sDataset", ', ...
                '"shortName": "d", "fullName": "A dataset", "description": "d"}'], ...
                identifier, DeserializerTest.TypeIRI);
        end

        function node = bookNode(properties)
        % A Book node with its required properties and the given JSON properties.
            node = sprintf(['{"@id": "_:book-1", "@type": "%sBook", "name": "A book", ', ...
                '"publicationDate": "2024-01-01", %s}'], DeserializerTest.TypeIRI, properties);
        end

        function instance = findByClass(instances, className)
            instance = [];
            for i = 1:numel(instances)
                if isa(instances{i}, className)
                    instance = instances{i};
                    return
                end
            end
        end

        function instance = findById(instances, identifier)
            instance = [];
            for i = 1:numel(instances)
                if string(instances{i}.id) == identifier
                    instance = instances{i};
                    return
                end
            end
        end
    end
end
