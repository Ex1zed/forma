import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path_provider/path_provider.dart';

import 'src/common.dart';
import 'src/diary_store.dart';
import 'src/home.dart';
import 'src/models.dart';
import 'src/rules.dart';

Future<Catalog> loadCatalog() async {
  final raw = await rootBundle.loadString('assets/exercises.json');
  return Catalog(objects(jsonDecode(raw)).map(Exercise.fromJson));
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ru');
  final catalog = await loadCatalog();
  final support = await getApplicationSupportDirectory();
  final database = DiaryDatabase(File('${support.path}/forma.sqlite'));
  runApp(formaApp(database, catalog));
}

Widget formaApp(
  DiaryDatabase database,
  Catalog catalog, {
  DateTime Function()? clock,
}) => ProviderScope(
  overrides: [
    databaseProvider.overrideWithValue(database),
    catalogProvider.overrideWithValue(catalog),
    if (clock != null) clockProvider.overrideWithValue(clock),
  ],
  child: MaterialApp(
    title: 'Форма',
    debugShowCheckedModeBanner: false,
    theme: formaTheme(),
    locale: const Locale('ru'),
    supportedLocales: const [Locale('ru')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: const HomePage(),
  ),
);
