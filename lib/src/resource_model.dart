import 'dart:convert';

import 'package:fhir_node/src/fhir_node.dart';

/// What a package that reads resources through [FhirNode] needs from a
/// FHIR version, supplied by that version's binding (`fhir_r4_bulk`,
/// `fhir_r4_at_rest`, ...).
///
/// [R] is the binding's resource type (a [FhirNode]: `fhir_r4`'s
/// `Resource`). Code over this model reads a resource by element name
/// through [FhirNode] and never constructs one: a resource comes from JSON
/// through [fromJson] or [fromJsonText] and goes back through [toJson] or
/// [toJsonText], and that is all a version has to say about itself.
abstract class ResourceModel<R extends FhirNode> {
  /// Creates a model.
  const ResourceModel();

  /// The version's FHIR version string, `4.3.0`.
  String get fhirVersion;

  /// The resource type names of this version.
  Set<String> get resourceTypeNames;

  /// Parses a resource from its JSON. Throws (whatever the model throws)
  /// when [json] is not a resource of this version.
  R fromJson(Map<String, dynamic> json);

  /// The JSON of [resource].
  Map<String, dynamic> toJson(R resource);

  /// Parses a resource from its JSON text. Throws (whatever the decoder or
  /// the model throws) when [json] is not a resource of this version.
  ///
  /// Prefer this to decoding the text yourself and calling [fromJson]: a
  /// Dart map holds a decimal as a `double`, so `1.50` arrives as `1.5`.
  /// The FHIR spec requires that precision be kept
  /// (https://hl7.org/fhir/R4B/datatypes.html#decimal, read 2026-11-29:
  /// "Implementations SHALL handle decimal values in ways that preserve and
  /// respect the precision of the value as represented for presentation
  /// purposes"). This default decodes with `dart:convert` and loses it; a
  /// binding overrides it with its model's own text parser.
  R fromJsonText(String json) =>
      fromJson(jsonDecode(json) as Map<String, dynamic>);

  /// The JSON text of [resource]. This default encodes [toJson] with
  /// `dart:convert`, which writes `1.50` as `1.5`; a binding overrides it
  /// with its model's own writer, which keeps the text (see
  /// [fromJsonText]).
  String toJsonText(R resource) => jsonEncode(toJson(resource));
}
