import 'package:fhir_node/fhir_node.dart';
import 'package:test/test.dart';

void main() {
  final patient = JsonNode.resource({
    'resourceType': 'Patient',
    'id': 'p1',
    'active': true,
    'name': [
      {
        'family': 'Smith',
        'given': ['John', 'Q'],
      },
    ],
    'deceasedBoolean': false,
    'contained': [
      {'resourceType': 'Observation', 'id': 'o1'},
    ],
  });

  test('a resource is typed by its resourceType', () {
    expect(patient.fhirType, 'Patient');
    expect(patient.isResource, isTrue);
    expect(patient.isPrimitive, isFalse);
    expect(patient.hasType(['patient']), isTrue);
    expect(
      () => JsonNode.resource({'id': 'x'}),
      throwsFormatException,
    );
  });

  test('children by name: primitives, repeats, nested maps', () {
    expect(patient.getChildByName('id')?.primitiveValue, 'p1');
    expect(patient.getChildByName('active')?.primitiveValue, 'true');
    expect(patient.getChildByName('active')?.isPrimitive, isTrue);
    final name = patient.getChildrenByName('name').single;
    expect(name.fhirType, 'name', reason: 'no table: the element name');
    expect(name.getChildByName('family')?.fhirType, 'string');
    expect(patient.getChildByName('active')?.fhirType, 'boolean');
    expect(name.getChildByName('family')?.primitiveValue, 'Smith');
    expect(
      name.getChildrenByName('given').map((g) => g.primitiveValue),
      ['John', 'Q'],
    );
    expect(() => name.getChildByName('given'), throwsStateError);
    expect(patient.getChildrenByName('missing'), isEmpty);
    expect(patient.getChildByName('missing'), isNull);
  });

  test('a choice element is found by its prefix and typed by its suffix', () {
    final deceased = patient.getChildByName('deceased');
    expect(deceased?.fhirType, 'boolean');
    expect(deceased?.primitiveValue, 'false');
    final obs = JsonNode.resource({
      'resourceType': 'Observation',
      'valueQuantity': {'value': 1.5, 'unit': 'kg'},
    });
    final quantity = obs.getChildByName('value');
    expect(quantity?.fhirType, 'Quantity');
    expect(quantity?.getChildByName('value')?.fhirType, 'decimal');
    expect(quantity?.getChildByName('unit')?.fhirType, 'string');
  });

  // R5 formats.html#choice: a choice element's "[x]" "is replaced with
  // the title-cased name of the type that is actually used". Choice
  // elements and types from the published definitions
  // (lib/src/choice_tables.dart).
  group('a key that only starts with the name', () {
    test('is not an element that is no choice', () {
      // ElementDefinition.maxValue[x] beside an absent max.
      const element = JsonNode(
        {
          'path': 'Observation.value[x]',
          'minValueInteger': 10,
          'maxValueInteger': 20,
        },
        'ElementDefinition',
        // Even when a table types the key.
        elementTypes: {'ElementDefinition.maxValueInteger': 'integer'},
      );
      expect(element.getChildByName('max'), isNull);
      expect(element.getChildByName('min'), isNull);
      expect(element.getChildByName('maxValue')?.primitiveValue, '20');
      expect(element.getChildByName('maxValue')?.fhirType, 'integer');
      expect(
        JsonNode.resource({
          'resourceType': 'DiagnosticReport',
          'conclusionCode': [
            {'text': 'a'},
          ],
        }).getChildByName('conclusion'),
        isNull,
      );
      expect(
        JsonNode.resource({
          'resourceType': 'Coverage',
          'subscriberId': 'A123',
        }).getChildByName('subscriber'),
        isNull,
      );
      // Two of them threw: "more than one child".
      expect(
        JsonNode.resource({
          'resourceType': 'SearchParameter',
          'modifierExtension': [
            {'url': 'a'},
            {'url': 'b'},
          ],
        }).getChildByName('modifier'),
        isNull,
      );
    });
    test('is a choice only by a type name, spelt with a capital', () {
      final obs = JsonNode.resource({
        'resourceType': 'Observation',
        'valueinteger': 5,
        'effectiveSomething': 'x',
      });
      expect(obs.getChildByName('value'), isNull);
      expect(obs.getChildByName('effective'), isNull);
    });
    test('in a backbone element, by its path', () {
      final obs = JsonNode.resource({
        'resourceType': 'Observation',
        'component': [
          {
            'valueQuantity': {'value': 1},
          },
        ],
      });
      final component = obs.getChildByName('component');
      expect(component?.getChildByName('value')?.fhirType, 'Quantity');
      final op = JsonNode.resource({
        'resourceType': 'OperationDefinition',
        'parameter': [
          {
            'referencedFrom': [
              {'sourceId': 'a'},
            ],
          },
        ],
      });
      final from =
          op.getChildByName('parameter')?.getChildByName('referencedFrom');
      expect(from?.getChildByName('source'), isNull);
      expect(from?.getChildByName('sourceId')?.primitiveValue, 'a');
    });
    test('under a complex type, by the type', () {
      // StructureDefinition.snapshot.element is an ElementDefinition, whose
      // max is no choice.
      final sd = JsonNode.resource({
        'resourceType': 'StructureDefinition',
        'snapshot': {
          'element': [
            {'path': 'Observation.value[x]', 'maxValueInteger': 20},
          ],
        },
        'extension': [
          {
            'url': 'a',
            'extension': [
              {'url': 'b', 'valueCode': 'c'},
            ],
          },
        ],
      });
      final element = sd.getChildByName('snapshot')?.getChildByName('element');
      expect(element?.getChildByName('max'), isNull);
      expect(element?.getChildByName('maxValue')?.primitiveValue, '20');
      // A choice's `_name` partner, by the choice's name.
      final fixed = JsonNode.resource({
        'resourceType': 'StructureDefinition',
        'differential': {
          'element': [
            {
              'fixedCode': 'female',
              '_fixedCode': {
                'extension': [
                  {'url': 'a', 'valueCode': 'b'},
                ],
              },
            },
          ],
        },
      }).getChildByName('differential')?.getChildByName('element');
      expect(
        fixed?.getChildByName('_fixed')?.getChildrenByName('extension'),
        hasLength(1),
      );
      expect(fixed?.getChildByName('_max'), isNull);
      // Extension.value[x], two levels down.
      final inner = sd
          .getChildByName('extension')
          ?.getChildByName('extension')
          ?.getChildByName('value');
      expect(inner?.fhirType, 'code');
      expect(inner?.primitiveValue, 'c');
    });
    test('under a contentReference, by the element it names', () {
      // Questionnaire.item.item is #Questionnaire.item; Consent's
      // provision.provision is #Consent.provision, which has no data[x].
      final q = JsonNode.resource({
        'resourceType': 'Questionnaire',
        'item': [
          {
            'item': [
              {
                'enableWhen': [
                  {'answerBoolean': true},
                ],
              },
            ],
          },
        ],
      });
      final when = q
          .getChildByName('item')
          ?.getChildByName('item')
          ?.getChildByName('enableWhen');
      expect(when?.getChildByName('answer')?.fhirType, 'boolean');
      final consent = JsonNode.resource({
        'resourceType': 'Consent',
        'provision': {
          'provision': [
            {
              'dataPeriod': {'start': '2020'},
            },
          ],
        },
      });
      final inner =
          consent.getChildByName('provision')?.getChildByName('provision');
      expect(inner?.getChildByName('data'), isNull);
      expect(inner?.getChildByName('dataPeriod'), isNotNull);
    });
    test('under an abstract type, is taken on a capital', () {
      // BackboneElement and Element are bases other definitions add
      // elements to, so a node typed only so has no known children.
      const backbone = JsonNode(
        {
          'valueQuantity': {'value': 1},
        },
        'BackboneElement',
      );
      expect(backbone.getChildByName('value')?.fhirType, 'Quantity');
      const element = JsonNode(
        {
          'boundsDuration': {'value': 1},
        },
        'Element',
      );
      expect(element.getChildByName('bounds')?.fhirType, 'Duration');
    });
    test('where versions differ, as the version that has the choice', () {
      // R5 Device.property.value[x] and R4B Consent.source[x] are choices;
      // R4 Device.property.valueQuantity and R5 Consent.sourceReference
      // are elements of their own. JSON does not say its version, so a
      // query valid in the version that has the choice is answered (the
      // other version's has no element by the choice's name to ask for).
      final device = JsonNode.resource({
        'resourceType': 'Device',
        'property': [
          {
            'valueQuantity': {'value': 1},
          },
        ],
      });
      final value = device.getChildByName('property')?.getChildByName('value');
      expect(value?.fhirType, 'Quantity');
      final consent = JsonNode.resource({
        'resourceType': 'Consent',
        'sourceReference': {'reference': 'a'},
      });
      expect(consent.getChildByName('source')?.fhirType, 'Reference');
      expect(consent.getChildByName('sourceReference'), isNotNull);
      // R4 Device.property.valueCode and valueQuantity are lists of their
      // own: no choice repeats, so neither answers for `value`.
      final r4 = JsonNode.resource({
        'resourceType': 'Device',
        'property': [
          {
            'valueCode': [
              {'text': 'a'},
            ],
            'valueQuantity': [
              {'value': 1},
              {'value': 2},
            ],
          },
        ],
      }).getChildByName('property');
      expect(r4?.getChildrenByName('value'), isEmpty);
      expect(r4?.getChildByName('value'), isNull);
      expect(r4?.getChildrenByName('valueQuantity'), hasLength(2));
    });
    test('where no definition is known, is taken on a capital', () {
      // A logical model's own types.
      const logical = JsonNode({'thingCustom': 'a'}, 'Logical');
      expect(logical.getChildByName('thing')?.primitiveValue, 'a');
      expect(logical.getChildByName('thing')?.fhirType, 'Custom');
    });
  });

  test('an element table names complex types and is handed down', () {
    final typed = JsonNode.resource(
      patient.json,
      elementTypes: const {
        'Patient.name': 'HumanName',
        'HumanName.family': 'string',
        '*.id': 'id',
      },
    );
    final name = typed.getChildrenByName('name').single;
    expect(name.fhirType, 'HumanName');
    expect(name.getChildByName('family')?.fhirType, 'string');
    expect(typed.getChildByName('id')?.fhirType, 'id');
    expect(name.hasType(['humanname']), isTrue);
  });

  test('a nested resource is typed by its own resourceType', () {
    final contained = patient.getChildrenByName('contained').single;
    expect(contained.fhirType, 'Observation');
    expect(contained.isResource, isTrue);
  });

  test('listChildrenNames, isEmpty and equalsDeep', () {
    expect(patient.listChildrenNames(), contains('name'));
    expect(const JsonNode(null, 'string').isEmpty(), isTrue);
    expect(patient.isEmpty(), isFalse);
    expect(
      patient.equalsDeep(JsonNode.resource(patient.json)),
      isTrue,
    );
    expect(
      patient.equalsDeep(JsonNode.resource({'resourceType': 'Patient'})),
      isFalse,
    );
    expect(patient.isMetadataBased, isFalse);
  });
}
