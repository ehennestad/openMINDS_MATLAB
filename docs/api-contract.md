# Public API contract

This file states which names in the toolbox are public, what is promised about them from v1.0.0, and what may change in any release.

## Which names are public

A name is internal if reaching it means writing `internal`. Every other name under `openminds` is public.

The `internal` segment can be at any depth. `openminds.internal.serializer.JsonLdSerializer` is internal, and so is everything under `openminds.introspection.internal`.

The test applies to the name a caller writes, not to where a member is declared:

- A public class may inherit from an internal class. `openminds.Node` inherits from `openminds.internal.mixin.CustomInstanceDisplay`, and `openminds.base.Visitor` from `openminds.internal.graph.TraversalCore`. The members they inherit are public members of the public class, and the help of the public class documents them.
- A public method may return or accept an object of an internal class. The caller may use its documented members but should not name its class, test it with `isa`, or construct it. Examples: the event data of `Node.InstanceChanged`, and the class names returned by `MetaType.getMixedTypeForProperty`.

`Hidden` members of public classes are public. `Hidden` keeps a member out of tab completion and `methods` listings, nothing more. `Node.id`, `Node.getLinkedInstances` and `Node.getEmbeddedInstances` are examples.

## What is promised from v1.0.0

For every public name, within a major version:

- A function or class is not removed or renamed without a replacement that warns once per session and keeps working for at least one minor release.
- A function does not lose an input or an output, and the meaning of an input or output does not change.
- A class does not lose a public property, method or event, and its signature does not change.
- For a class listed under [Classes you may subclass](#classes-you-may-subclass), the same holds for the protected members listed there and for the abstract members a subclass implements.
- New functions, new optional name-value arguments, new properties and new methods can be added in any minor release.

Nothing is promised for internal names. They can change in a patch release.

Two parts of the public surface follow the openMINDS metadata model and change when it changes:

- The generated metadata types, `openminds.<module>.<Type>`, and their properties.
- The generated enumerations `openminds.enum.Types` and `openminds.enum.Modules`.

The toolbox ships every published model version. Select one with `openminds.selectModelVersion` to pin the types a program uses.

## The public surface

### Metadata types and collections

| Name | What it is |
|---|---|
| `openminds.<module>.<Type>` | A generated metadata type, for example `openminds.core.Person` |
| `openminds.Node` | Base class of every metadata type |
| `openminds.Collection` | A set of linked nodes, saved to and loaded from JSON-LD |
| `openminds.fromTypeName` | Create a blank instance from a type name or type IRI |
| `openminds.instanceFromIRI` | Return a controlled term instance from its IRI |
| `openminds.enum.Types`, `openminds.enum.Modules` | Enumerations of the types and modules of the selected model version |
| `openminds.store.FileMetadataStore` | A store that saves nodes to one JSON-LD file and loads them from it |
| `openminds.store.FolderMetadataStore` | A store that saves each node to its own JSON-LD file in a folder and loads them from it |

The promise for the two stores covers their constructor options except `Serializer`, which takes a serializer, and the serializers are internal.

### Type introspection

| Name | What it is |
|---|---|
| `openminds.introspection.MetaType` | Describes the properties of a type: which are linked, embedded or of mixed type, and which types each accepts |
| `openminds.introspection.fromInstance` | Return the cached `MetaType` of an instance |
| `openminds.introspection.fromClassName` | Return the cached `MetaType` of a type class name |

### Toolbox and model version

`openminds.startup`, `openminds.selectModelVersion`, `openminds.getModelVersion`, `openminds.toolboxdir`, `openminds.toolboxversion`, `openminds.getpref`, `openminds.setpref`, `openminds.utility.Preferences`, and `setup` in the `code` folder.

### Extension points

| Name | What it is |
|---|---|
| `openminds.interface.MetadataStore` | Abstract class for a store that saves and loads nodes |
| `openminds.interface.LinkResolver` | Abstract class for resolving links to instances outside a collection |
| `openminds.registerLinkResolver` | Register a `LinkResolver` for the identifier prefix it declares |
| `openminds.base.Visitor` | Walk a node graph and change nodes in place |
| `openminds.base.Transformer` | Walk a node graph and build a new value from it |
| `openminds.base.Serializer`, `openminds.base.Deserializer` | Abstract classes for writing and reading a serialization format |

`openminds.base.ControlledTerm`, `openminds.base.MixedTypeSet`, `openminds.base.TypesEnumeration` and `openminds.base.ModulesEnumeration` are the base classes of generated classes. They are public so that a caller can name them in `isa` and in `arguments` blocks. They are not meant to be subclassed outside the generated code.

### Helpers

- `openminds.utility.*`: predicates such as `isInstance`, `isMixedInstance`, `isControlledInstance` and `isIRI`, and IRI parsing with `parseInstanceIRI`.
- `openminds.constant.BaseIRI` and `openminds.constant.PropertyIRIPrefix`.
- `openminds.mustBeOpenMINDSIRI` and `openminds.mustBeValidModelVersion`, for `arguments` blocks.

## Classes you may subclass

The promise covers the protected members listed here, and the abstract members each class declares, because a subclass depends on their names and signatures.

| Class | Abstract members to implement | Protected members a subclass may call or override |
|---|---|---|
| `openminds.Collection` | none | `addNode`, `addSubNodes`, `getBlankNodeIdentifier` |
| `openminds.base.Visitor` | `doForLinkedEdge`, `doForEmbeddedEdge` | the traversal helpers inherited from `TraversalCore`: `getLinkedEdges`, `getEmbeddedEdges`, `setEdgeChildren`, `wasVisited`, `markVisited`, `visitedNode`, `unmarkVisited`, `nodeKey` |
| `openminds.base.Transformer` | `beginNode`, `doForLinkedEdge`, `doForEmbeddedEdge` | the same traversal helpers |
| `openminds.base.Serializer` | `formatOutput` | none |
| `openminds.base.Deserializer` | `parseToStructs` | none |
| `openminds.interface.MetadataStore` | `save`, `load` | none |
| `openminds.interface.LinkResolver` | `resolveNode`, `canResolve` | none; the static `isTypeKnown` is public |

A class not in this table is not designed to be subclassed, even where MATLAB allows it.
