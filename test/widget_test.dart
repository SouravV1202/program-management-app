
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:program_management_app/main.dart';

void main() {
  testWidgets('ProgramManagementApp builds', (WidgetTester tester) async {
    expect(ProgramManagementApp(), isA<StatelessWidget>());
  });
}
