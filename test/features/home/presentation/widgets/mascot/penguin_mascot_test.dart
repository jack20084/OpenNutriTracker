import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:opennutritracker/core/utils/energy_unit_provider.dart';
import 'package:opennutritracker/features/home/presentation/widgets/dashboard_widget.dart';
import 'package:opennutritracker/features/home/presentation/widgets/mascot/home_mascot_setting.dart';
import 'package:opennutritracker/features/home/presentation/widgets/mascot/penguin_mascot.dart';
import 'package:opennutritracker/generated/l10n.dart';
import 'package:percent_indicator/circular_percent_indicator.dart';
import 'package:provider/provider.dart';

Widget _wrap(Widget child) {
  return ChangeNotifierProvider(
    create: (_) => EnergyUnitProvider(usesKilojoules: false),
    child: MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: const [
        S.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: S.supportedLocales,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

DashboardWidget _dashboard({required double kcalLeft, bool breakfast = true}) {
  return DashboardWidget(
    totalKcalSupplied: 2500 - kcalLeft,
    totalKcalBurned: 0,
    totalKcalDaily: 2500,
    totalKcalLeft: kcalLeft,
    totalCarbsIntake: 100,
    totalFatsIntake: 30,
    totalProteinsIntake: 60,
    totalCarbsGoal: 375,
    totalFatsGoal: 69,
    totalProteinsGoal: 93,
    hasBreakfast: breakfast,
  );
}

void main() {
  setUp(HomeMascotSetting.reset);
  tearDown(() {
    HomeMascotSetting.reset();
    GetIt.instance.reset();
  });

  testWidgets('the calorie ring stays the default', (tester) async {
    await tester.pumpWidget(_wrap(_dashboard(kcalLeft: 1000)));
    await tester.pump();

    expect(find.byType(CircularPercentIndicator), findsOneWidget);
    expect(find.byType(PenguinMascot), findsNothing);
  });

  testWidgets('the setting swaps the ring for the penguin and back', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(_dashboard(kcalLeft: 1000)));
    await tester.pump();

    await HomeMascotSetting.set(true);
    await tester.pump();
    expect(find.byType(PenguinMascot), findsOneWidget);
    expect(find.byType(CircularPercentIndicator), findsNothing);
    expect(find.bySemanticsIdentifier('home-mascot'), findsOneWidget);

    await HomeMascotSetting.set(false);
    await tester.pump();
    expect(find.byType(CircularPercentIndicator), findsOneWidget);
  });

  testWidgets('the bubble says full once the ring is closed', (tester) async {
    await tester.pumpWidget(
      _wrap(
        PenguinMascot(
          kcalProgress: 1,
          hasBreakfast: true,
          clock: () => DateTime(2026, 7, 1, 13),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text("Mmh, I'm full!"), findsOneWidget);
  });

  testWidgets('the bubble begs when breakfast is missing at 11:00', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        PenguinMascot(
          kcalProgress: 0,
          clock: () => DateTime(2026, 12, 6, 11, 5),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.text('No breakfast yet? My tummy is rumbling!'),
      findsOneWidget,
    );
  });
}
