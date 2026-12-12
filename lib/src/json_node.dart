import 'dart:convert';

import 'package:fhir_node/src/choice_tables.dart';
import 'package:fhir_node/src/fhir_node.dart';

/// A [FhirNode] over plain JSON, with no FHIR version linked: for tests of
/// model-independent code, and for tools that read a resource by element
/// name without a model to hand.
///
/// A map is an element, a list is a repeat, anything else is a primitive
/// whose [primitiveValue] is its text. JSON carries no type names, so the
/// [fhirType] of a child is found in this order: a resource's
/// `resourceType`; an [elementTypes] entry for `Parent.child` or `*.child`
/// (`'Patient.name': 'HumanName'`), handed down to every descendant; a
/// choice element's suffix (`value` finds `valueQuantity`, typed
/// `Quantity`; `valueString` is typed `string`); a primitive's JSON type
/// (`boolean`, `integer`, `decimal`, `string`); else the **element name**
/// the node hangs under. Code that needs real element types gives a table
/// or uses a version's model.
///
/// The choice elements are those of every FHIR version (R4, R4B, R5, R6),
/// since JSON does not say its version. A typed key holding an array is
/// never taken for a choice (no choice element of a resource or data type
/// repeats), so R4 `Device.property.valueCode`, a list of its own, does
/// not answer for `value`. A single typed key can: asked for `definition`
/// on R5 `EvidenceVariable.characteristic`, which has no such element,
/// `definitionReference` (an element of its own there; R4's
/// definition[x]) answers, typed by its suffix.
class JsonNode implements FhirNode {
  /// Creates a node over [value] with the given [fhirType].
  const JsonNode(
    this.value,
    this.fhirType, {
    this.elementTypes = const {},
    this.namedUnder = const [],
  });

  /// A resource from its JSON map; throws [FormatException] without a
  /// `resourceType`.
  factory JsonNode.resource(
    Map<String, dynamic> json, {
    Map<String, String> elementTypes = const {},
  }) {
    final type = json['resourceType'];
    if (type is! String) {
      throw FormatException('A resource needs a resourceType', json);
    }
    return JsonNode(json, type, elementTypes: elementTypes);
  }

  /// The JSON this node is over: a map, a list, or a primitive.
  final Object? value;

  @override
  final String fhirType;

  /// Element → FHIR type (`'Patient.name': 'HumanName'`, `'*.id': 'id'`),
  /// for the children this node and its descendants hand out.
  final Map<String, String> elementTypes;

  /// The definition paths this node's children are named under, when the
  /// core definitions know them and [fhirType] does not say:
  /// `ElementDefinition` for a StructureDefinition's `snapshot.element`,
  /// `Observation.component` for that backbone element, `Questionnaire.item`
  /// for `item.item`. Two when FHIR versions type the element differently.
  final List<String> namedUnder;

  /// The paths this node's children are named under: [namedUnder], else
  /// [fhirType] when it is a concrete complex type or resource; empty when
  /// the core definitions do not know this node.
  List<String> get _known => namedUnder.isNotEmpty
      ? namedUnder
      : typeRoots.contains(fhirType)
          ? [fhirType]
          : const [];

  /// The map this node is, for a resource or a complex element.
  Map<String, dynamic> get json => value! as Map<String, dynamic>;

  @override
  bool get isPrimitive => value is! Map && value is! List;

  @override
  bool get isResource => value is Map && json.containsKey('resourceType');

  @override
  String? get primitiveValue => isPrimitive ? value?.toString() : null;

  @override
  bool hasType(List<String> names) =>
      names.any((n) => n.toLowerCase() == fhirType.toLowerCase());

  @override
  bool isEmpty() => value == null;

  @override
  bool get isMetadataBased => false;

  @override
  bool equalsDeep(covariant FhirNode? other) =>
      other is JsonNode && jsonEncode(value) == jsonEncode(other.value);

  @override
  List<String> listChildrenNames() =>
      value is Map ? json.keys.toList() : const [];

  @override
  FhirNode? getChildByName(String name) {
    final all = getChildrenByName(name);
    if (all.length > 1) throw StateError('more than one child for $name');
    return all.isEmpty ? null : all.first;
  }

  @override
  List<FhirNode> getChildrenByName(String name, [bool checkValid = false]) {
    if (value is! Map) return const [];
    var key = name;
    var v = json[name];
    String? choiceType;
    if (v == null) {
      // R5 formats.html#choice (read 2026-12-11): the "[x]" of a choice
      // element "is replaced with the title-cased name of the type that is
      // actually used". Where the core definitions know this node's
      // path, only a choice element is matched so (an ElementDefinition's
      // maxValueInteger is maxValue[x], never max; a DiagnosticReport's
      // conclusionCode is not conclusion), and only by a type's name.
      // Elsewhere (a logical model, an element untyped here) any key
      // that goes on with a capital is taken.
      // A choice's `_name` partner (R4B json.html 2.6.2.3: "_" prefixed to
      // the element's JSON name) is found the same way: `_value` finds
      // `_valueCode`.
      final element = name.startsWith('_') ? name.substring(1) : name;
      final known = _known;
      if (known.isEmpty ||
          known.any((k) => choicePaths.contains('$k.$element'))) {
        for (final k in json.keys) {
          if (!k.startsWith(name) || k.length <= name.length) continue;
          final suffix = k.substring(name.length);
          if (suffix[0].toUpperCase() != suffix[0] ||
              suffix[0].toLowerCase() == suffix[0]) {
            continue;
          }
          final primitive = suffix[0].toLowerCase() + suffix.substring(1);
          if (known.isNotEmpty &&
              !primitiveTypeNames.contains(primitive) &&
              !complexTypeNames.contains(suffix)) {
            continue;
          }
          // No choice element of a resource or data type repeats (of the
          // 933 in the definitions, only the FiveWs logical model's
          // where[x] and why[x]), so an array is an element of its own
          // (R4 Device.property.valueCode), not the choice.
          if (known.isNotEmpty && json[k] is List) continue;
          key = k;
          v = json[k];
          choiceType =
              primitiveTypeNames.contains(primitive) ? primitive : suffix;
          break;
        }
      }
    }
    if (v == null) return const [];
    final tabled = elementTypes['$fhirType.$key'] ?? elementTypes['*.$key'];
    // A choice child is named under its type, which its fhirType says.
    final under = choiceType != null
        ? const <String>[]
        : <String>{
            for (final k in _known) ...?elementRoots['$k.$key'],
          }.toList();
    JsonNode node(Object? e) {
      final type = e is Map<String, dynamic> && e['resourceType'] is String
          ? e['resourceType'] as String
          : tabled ?? choiceType ?? _jsonType(e) ?? key;
      return JsonNode(
        e,
        type,
        elementTypes: elementTypes,
        namedUnder: under,
      );
    }

    if (v is List) return [for (final e in v) node(e)];
    return [node(v)];
  }

  /// The FHIR primitive type a JSON scalar implies, or null for a map or a
  /// list.
  static String? _jsonType(Object? e) => switch (e) {
        bool _ => 'boolean',
        int _ => 'integer',
        num _ => 'decimal',
        String _ => 'string',
        _ => null,
      };
}
