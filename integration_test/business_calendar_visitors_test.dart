import 'package:integration_test/integration_test.dart';
import '../test/modules/calendar/business_calendar_visitors_flow_test.dart'
    as flow;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  flow.main();
}
