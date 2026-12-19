part of 'main.dart';

/// Personal edition typography and spacing. Leave platform text scaling intact.
abstract final class Compact {
  static const gutter = 16.0, row = 48.0, symbol = 18.0, arrow = 16.0;
  static const heading = TextStyle(
      color: ink, fontSize: 16, fontWeight: FontWeight.w600, height: 1.35);
  static const body = TextStyle(color: ink, fontSize: 14, height: 1.4);
  static const detail =
      TextStyle(color: Color(0xff74767f), fontSize: 12, height: 1.45);
  static const label = TextStyle(fontSize: 13, fontWeight: FontWeight.w500);
  static const chevron =
      Icon(Icons.chevron_right, size: arrow, color: Color(0xffacafb8));
  static const sectionGap = SizedBox(height: 12);
  static const divider =
      Divider(height: 1, thickness: .6, color: Color(0xfff0f1f4));
  static const corners = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(16)));
  static const field = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
      borderSide: BorderSide.none);
  static ThemeData theme() {
    final base = ThemeData(
        colorScheme: ColorScheme.fromSeed(
            seedColor: blue, primary: blue, surface: Colors.white),
        scaffoldBackgroundColor: bg,
        visualDensity: VisualDensity.standard);
    return base.copyWith(
      textTheme: base.textTheme.copyWith(
          titleLarge: heading,
          titleMedium: body,
          titleSmall: label,
          bodyLarge: body,
          bodyMedium: body,
          bodySmall: detail,
          labelLarge: label,
          headlineSmall: heading),
      iconTheme: const IconThemeData(size: symbol, color: ink),
      iconButtonTheme: const IconButtonThemeData(
          style: ButtonStyle(iconSize: WidgetStatePropertyAll(20))),
      navigationBarTheme: const NavigationBarThemeData(
          iconTheme: WidgetStatePropertyAll(IconThemeData(size: 21))),
      listTileTheme: const ListTileThemeData(
          minTileHeight: row,
          minLeadingWidth: 20,
          horizontalTitleGap: 10,
          minVerticalPadding: 6,
          contentPadding: EdgeInsets.symmetric(horizontal: gutter),
          titleTextStyle: body,
          subtitleTextStyle: detail,
          iconColor: gray),
      appBarTheme: const AppBarTheme(
          backgroundColor: bg,
          surfaceTintColor: Colors.transparent,
          toolbarHeight: row,
          titleTextStyle: heading,
          centerTitle: true,
          iconTheme: IconThemeData(size: 20, color: ink)),
      dividerColor: bg,
      dialogTheme: const DialogTheme(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: corners,
          titleTextStyle: heading,
          contentTextStyle: body),
      bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          dragHandleColor: Color(0xffdcdde2),
          dragHandleSize: Size(32, 4),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)))),
      expansionTileTheme: const ExpansionTileThemeData(
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          shape: Border(),
          collapsedShape: Border(),
          iconColor: gray,
          collapsedIconColor: gray),
      inputDecorationTheme: const InputDecorationTheme(
          isDense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          hintStyle: detail,
          labelStyle: TextStyle(fontSize: 14, color: Color(0xff74767f)),
          floatingLabelStyle: TextStyle(fontSize: 16, color: blue),
          counterStyle: detail),
      filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
              textStyle: label,
              minimumSize: const Size(64, 40),
              padding: const EdgeInsets.symmetric(horizontal: 18))),
      textButtonTheme:
          TextButtonThemeData(style: TextButton.styleFrom(textStyle: label)),
      snackBarTheme: const SnackBarThemeData(
          contentTextStyle: TextStyle(fontSize: 13, color: Colors.white)),
      datePickerTheme: const DatePickerThemeData(
          headerHeadlineStyle:
              TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          rangePickerHeaderHeadlineStyle: heading,
          headerHelpStyle: label,
          rangePickerHeaderHelpStyle: label,
          dayStyle: TextStyle(fontSize: 13),
          yearStyle: TextStyle(fontSize: 13),
          weekdayStyle: detail,
          shape: corners),
      timePickerTheme: const TimePickerThemeData(
          hourMinuteTextStyle: TextStyle(fontSize: 28),
          dialTextStyle: TextStyle(fontSize: 13),
          dayPeriodTextStyle: label,
          helpTextStyle: label,
          shape: corners),
    );
  }

  static Widget menu(IconData icon, String title, VoidCallback action,
      {String? note}) {
    return ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14),
        leading: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
                color: const Color(0xffeff4ff),
                borderRadius: BorderRadius.circular(8)),
            alignment: Alignment.center,
            child: Icon(icon, color: blue, size: symbol)),
        title: Text(title),
        subtitle: note == null ? null : Text(note),
        trailing: note == null
            ? chevron
            : const Icon(Icons.open_in_new, size: arrow, color: gray),
        onTap: action);
  }

  static Widget group(List<Widget> rows) => card(
      Column(children: [
        for (final (i, child) in rows.indexed) ...[
          if (i > 0)
            const Padding(
                padding: EdgeInsets.only(left: 52, right: 14), child: divider),
          child
        ]
      ]),
      p: 4);
  static AlertDialog dialog(
          String title, Widget content, List<Widget> actions) =>
      AlertDialog(
          scrollable: true,
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
          contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          actionsPadding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          title: Text(title),
          content: content,
          actions: actions);
}
