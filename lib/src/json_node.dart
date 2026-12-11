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
class JsonNode implements FhirNode {
  /// Creates a node over [value] with the given [fhirType].
  const JsonNode(
    this.value,
    this.fhirType, {
    this.elementTypes = const {},
    this.elementPath,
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

  /// The element path of a backbone element (`Observation.component`),
  /// whose [fhirType] is only its element name.
  final String? elementPath;

  /// The path this node's children are named under, when the core
  /// definitions know it: a complex type, a resource or a backbone element.
  String? get _knownPath {
    final path = elementPath ?? fhirType;
    return typeRoots.contains(path) || backbonePaths.contains(path)
        ? path
        : null;
  }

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
      final known = _knownPath;
      if (known == null || choicePaths.contains('$known.$name')) {
        for (final k in json.keys) {
          if (!k.startsWith(name) || k.length <= name.length) continue;
          final suffix = k.substring(name.length);
          if (suffix[0].toUpperCase() != suffix[0] ||
              suffix[0].toLowerCase() == suffix[0]) {
            continue;
          }
          final primitive = suffix[0].toLowerCase() + suffix.substring(1);
          if (known != null &&
              !primitiveTypeNames.contains(primitive) &&
              !complexTypeNames.contains(suffix)) {
            continue;
          }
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
    JsonNode node(Object? e) {
      final type = e is Map<String, dynamic> && e['resourceType'] is String
          ? e['resourceType'] as String
          : tabled ?? choiceType ?? _jsonType(e) ?? key;
      final known = _knownPath;
      final childPath = known == null ? null : '$known.$key';
      return JsonNode(
        e,
        type,
        elementTypes: elementTypes,
        elementPath: childPath != null && backbonePaths.contains(childPath)
            ? childPath
            : null,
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
