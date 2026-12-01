import 'package:fhir_node/fhir_node.dart';
import 'package:test/test.dart';

/// A model that supplies only the four required members, so the text
/// methods are ResourceModel's defaults.
class _MapOnlyModel extends ResourceModel<JsonNode> {
  const _MapOnlyModel();

  @override
  String get fhirVersion => '4.3.0';

  @override
  Set<String> get resourceTypeNames => const {'Observation'};

  @override
  JsonNode fromJson(Map<String, dynamic> json) => JsonNode.resource(json);

  @override
  Map<String, dynamic> toJson(JsonNode resource) => resource.json;
}

/// A binding that overrides the text methods; a caller over ResourceModel
/// reaches the override.
class _TextModel extends _MapOnlyModel {
  const _TextModel();

  @override
  JsonNode fromJsonText(String json) =>
      JsonNode({'resourceType': 'Observation', 'text': json}, 'Observation');

  @override
  String toJsonText(JsonNode resource) => resource.json['text'] as String;
}

void main() {
  const text = '{"resourceType":"Observation","status":"final"}';

  test('default fromJsonText decodes and calls fromJson', () {
    final node = const _MapOnlyModel().fromJsonText(text);
    expect(node.fhirType, 'Observation');
    expect(node.json['status'], 'final');
  });

  test('default toJsonText encodes toJson', () {
    const model = _MapOnlyModel();
    expect(model.toJsonText(model.fromJsonText(text)), text);
  });

  test('default fromJsonText throws on text that is not JSON', () {
    expect(
      () => const _MapOnlyModel().fromJsonText('{'),
      throwsFormatException,
    );
  });

  test('a binding override is what a ResourceModel caller gets', () {
    const ResourceModel<JsonNode> model = _TextModel();
    const exact = '{"value":1.50}';
    expect(model.toJsonText(model.fromJsonText(exact)), exact);
  });
}
