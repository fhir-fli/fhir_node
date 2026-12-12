## 0.6.3

- `JsonNode.getChildrenByName` finds a choice element by its typed key
  (`value` → `valueQuantity`) only where the element is a choice and the
  rest of the key is a FHIR type's name (R5 formats.html#choice: the
  "[x]" "is replaced with the title-cased name of the type that is
  actually used"). Before, any key that went on with a capital answered:
  an ElementDefinition's `maxValueInteger` was its `max`, a
  DiagnosticReport's `conclusionCode` its `conclusion`, a Coverage's
  `subscriberId` its `subscriber`, and two `modifierExtension`s made
  `getChildByName('modifier')` throw. The choice elements, each element's
  type and the type names come from the published definitions of R4
  (4.0.1), R4B, R5 and R6 (`tool/choice_tables.py` writes
  `lib/src/choice_tables.dart`). A child node carries the definition
  paths its own children are named under (`namedUnder`): its type for a
  complex element (a StructureDefinition's `snapshot.element` is an
  ElementDefinition), its path for a backbone element, the named element
  for a contentReference (`Questionnaire.item.item`). Where no definition
  knows the path (a logical model, an element left untyped, a node typed
  only by an abstract base such as `BackboneElement`), the old reading
  holds. A choice's `_name` partner is found by the choice's name too
  (`_fixed` finds `_fixedCode`). The choice elements are every version's,
  since JSON does not say its version; a typed key holding an array is
  never a choice (of the 933 choice elements in the definitions, only the
  FiveWs logical model's where[x] and why[x] repeat; none of a resource or
  data type does), so R4 `Device.property.valueCode` does not answer for
  `value`. A single typed key that is an element of its own in one version
  and a choice in another answers the choice's name, which that version
  has no element by.

## 0.6.2

- `ResourceModel` gains `fromJsonText(String)` and `toJsonText(R)`, so a
  package can hand a version the JSON text instead of a decoded map. A
  Dart map holds a decimal as a `double` (`1.50` becomes `1.5`), and FHIR
  requires decimal precision be kept
  (https://hl7.org/fhir/R4B/datatypes.html#decimal). Both have default
  bodies (`dart:convert` around `fromJson`/`toJson`), so existing models
  still compile; the fhir_r4/r5/r6 bindings override them with their
  lossless `fromJsonString`/`toJsonString`.
- `fhirJsonDecode`, `fhirJsonEncode`, `FhirJsonNumber`,
  `fhirJsonKeepsNumberText` and `isJsonNumberText`: JSON text in and out
  that keeps a decimal's exact text. Moved here from fhir_r4/r5/r6 (which
  re-export them), so every version and every model-independent package
  uses one copy. `fhirJsonEncode` now keeps the text of an object met
  inside the value it writes, not only of what `buildJson` returns.

## 0.6.1

- Alongside the `FhirNode` contract (unchanged), the pieces every
  model-independent package in the family had started to copy:
  `ResourceModel<R>` (what a version supplies to a package that reads
  resources through `FhirNode` and builds them only from JSON: version,
  resource type names, from/to JSON), `errorOperationOutcomeJson` (the one
  error-issue OperationOutcome, as JSON, with optional contained
  resources), and `JsonNode` (a `FhirNode` over plain JSON, for tests and
  tools without a model; a child's type is its `resourceType`, an
  optional element-type table entry, a choice suffix, the JSON scalar's
  primitive type, or else its element name).

## 0.6.0

> Versioned 0.6.0 (not 0.1.0) to ship on the same release train as
> the fhir_r4/r5/r6 family — the fhir-fli packages version in
> lockstep (ucum excepted, which is independent).

- Initial release: the read-only `FhirNode` model-reflection interface —
  `fhirType`, `isPrimitive`, `isResource`, `primitiveValue`, `hasType`,
  `isEmpty`, `getChildrenByName`, `listChildrenNames`, `getChildByName`,
  `equalsDeep`, `isMetadataBased`.
- Implemented by the `fhir_r4`/`fhir_r5`/`fhir_r6` `FhirBase` classes;
  consumed by the standalone `fhirpath` and `cql` engines.
- Scope commitment: this interface is read-only navigation, permanently.
  Mutation support will be a separate `MutableFhirNode` interface so that
  adding it never breaks implementers (see the compatibility policy in the
  README).
