import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _name = 'Ферма 2007';

/// Packages add their licences themselves; a font has to be added by hand.
void registerLicenses() => LicenseRegistry.addLicense(() async* {
      yield LicenseEntryWithLineBreaks(['Nunito'], await rootBundle.loadString('assets/fonts/Nunito-OFL.txt'));
    });

void showLicenses(BuildContext context) => showLicensePage(context: context, applicationName: _name);

Future<void> showAbout(BuildContext context) => showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true, // large system text on a small phone
        title: const Text(_name, textAlign: TextAlign.center),
        content: const Text('Здесь лицензии шрифта и программ, из которых собрана игра.', textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(onPressed: () => showLicenses(c), child: const Text('Лицензии')),
          FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Закрыть')),
        ],
      ),
    );
