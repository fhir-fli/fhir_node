import 'dart:convert';

import 'package:fhir_node/fhir_node.dart';
import 'package:test/test.dart';

/// Stands in for a model decimal: exact text inside fhirJsonEncode, a plain
/// number outside it.
class _Decimal {
  const _Decimal(this.text);
  final String text;
  Object toJson() =>
      fhirJsonKeepsNumberText ? FhirJsonNumber(text) : num.parse(text);
}

void main() {
  test('decode gives every fraction or exponent as its exact text', () {
    expect(
      fhirJsonDecode('{"a":1.50,"b":[0.010,-0.5,1.0e3],"c":100,"d":2}'),
      {
        'a': '1.50',
        'b': ['0.010', '-0.5', '1.0e3'],
        'c': 100,
        'd': 2,
      },
    );
  });

  test('decode leaves numbers inside strings alone', () {
    expect(fhirJsonDecode(r'{"s":"1.50 \"2.0\""}'), {'s': '1.50 "2.0"'});
  });

  test('decode still rejects a malformed number', () {
    expect(() => fhirJsonDecode('{"a":1.2.3}'), throwsFormatException);
  });

  test('encode writes a FhirJsonNumber as its text', () {
    expect(
      fhirJsonEncode(() => {'v': const FhirJsonNumber('0.010'), 'n': null}),
      '{"v":0.010,"n":null}',
    );
  });

  test('encode with indent matches JsonEncoder.withIndent', () {
    final value = {
      'a': [1, 'x', true, <String, dynamic>{}, <dynamic>[]],
      'b': {'c': 2.5},
    };
    expect(
      fhirJsonEncode(() => value, indent: '  '),
      const JsonEncoder.withIndent('  ').convert(value),
    );
  });

  test('an object met inside the result is encoded with text kept', () {
    expect(
      fhirJsonEncode(() => {'v': const _Decimal('1.50')}),
      '{"v":1.50}',
    );
  });

  test('outside fhirJsonEncode a decimal is a plain number', () {
    expect(fhirJsonKeepsNumberText, isFalse);
    expect(jsonEncode({'v': const _Decimal('1.50')}), '{"v":1.5}');
    expect(jsonEncode({'v': const FhirJsonNumber('1.50')}), '{"v":1.5}');
  });
}
