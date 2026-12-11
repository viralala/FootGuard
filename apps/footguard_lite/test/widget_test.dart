import 'package:flutter_test/flutter_test.dart';
import 'package:footguard_lite/data.dart';

void main() {
  Flag f({double score = 0, bool pain = false, bool fever = false, bool pus = false, double heat = 0}) =>
      triage(score: score, pain: pain, fever: fever, pus: pus, heat: heat);

  test('red-flag symptoms are urgent whatever the photo says', () {
    expect(f(fever: true), Flag.urgent);
    expect(f(pus: true), Flag.urgent);
  });

  test('model score, pain and heat raise the flag', () {
    expect(f(), Flag.ok);
    expect(f(score: 0.5), Flag.check);
    expect(f(score: 0.9), Flag.urgent);
    expect(f(pain: true), Flag.check);
    expect(f(heat: 2.4), Flag.check);
  });
}
