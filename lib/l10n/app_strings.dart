import 'package:flutter/material.dart';
import '../data/app_settings.dart';
import 'translations_de.dart';
import 'translations_en_us.dart';
import 'translations_es.dart';
import 'translations_extra_de.dart';
import 'translations_extra_en_us.dart';
import 'translations_extra_es.dart';
import 'translations_skills.dart';
import 'translations_extra_fr.dart';
import 'translations_extra_sv.dart';
import 'translations_fr.dart';
import 'translations_internal_de.dart';
import 'translations_internal_en_us.dart';
import 'translations_internal_es.dart';
import 'translations_internal_fr.dart';
import 'translations_internal_sv.dart';
import 'translations_sv.dart';

/// Subscribes descendant widgets to live language updates triggered by
/// [AppSettings.instance].
class AppStringsScope extends InheritedWidget {
  final String langCode;

  const AppStringsScope({
    super.key,
    required this.langCode,
    required super.child,
  });

  @override
  bool updateShouldNotify(AppStringsScope oldWidget) => oldWidget.langCode != langCode;
}

class AppStrings {
  AppStrings._();

  static const Map<String, Map<String, String>> _tables = {
    'en_US': translationsEnUs,
    'de': translationsDe,
    'es': translationsEs,
    'fr': translationsFr,
    'sv': translationsSv,
  };

  static const Map<String, Map<String, String>> _internalTables = {
    'en_US': translationsInternalEnUs,
    'de': translationsInternalDe,
    'es': translationsInternalEs,
    'fr': translationsInternalFr,
    'sv': translationsInternalSv,
  };

  static final Map<String, Map<String, String>> _extraTables = {
    'en_US': translationsExtraEnUs,
    'de': {...translationsExtraDe, ...translationsSkillsDe},
    'es': {...translationsExtraEs, ...translationsSkillsEs},
    'fr': {...translationsExtraFr, ...translationsSkillsFr},
    'sv': {...translationsExtraSv, ...translationsSkillsSv},
  };

  static const Map<String, List<String>> _shortMonths = {
    'en_GB': ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'],
    'en_US': ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'],
    'de': ['Jan', 'Feb', 'Mär', 'Apr', 'Mai', 'Jun', 'Jul', 'Aug', 'Sep', 'Okt', 'Nov', 'Dez'],
    'es': ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'],
    'fr': ['Jan', 'Fév', 'Mar', 'Avr', 'Mai', 'Juin', 'Juil', 'Août', 'Sep', 'Oct', 'Nov', 'Déc'],
    'sv': ['Jan', 'Feb', 'Mar', 'Apr', 'Maj', 'Jun', 'Jul', 'Aug', 'Sep', 'Okt', 'Nov', 'Dec'],
  };

  static const Map<String, List<String>> _longMonths = {
    'en_GB': [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ],
    'en_US': [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ],
    'de': [
      'Januar', 'Februar', 'März', 'April', 'Mai', 'Juni',
      'Juli', 'August', 'September', 'Oktober', 'November', 'Dezember',
    ],
    'es': [
      'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio',
      'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
    ],
    'fr': [
      'Janvier', 'Février', 'Mars', 'Avril', 'Mai', 'Juin',
      'Juillet', 'Août', 'Septembre', 'Octobre', 'Novembre', 'Décembre',
    ],
    'sv': [
      'Januari', 'Februari', 'Mars', 'April', 'Maj', 'Juni',
      'Juli', 'Augusti', 'September', 'Oktober', 'November', 'December',
    ],
  };

  static const Map<String, List<String>> _weekdays = {
    'en_GB': ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'],
    'en_US': ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'],
    'de': ['Montag', 'Dienstag', 'Mittwoch', 'Donnerstag', 'Freitag', 'Samstag', 'Sonntag'],
    'es': ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'],
    'fr': ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'],
    'sv': ['Måndag', 'Tisdag', 'Onsdag', 'Torsdag', 'Fredag', 'Lördag', 'Söndag'],
  };

  static String codeOf([BuildContext? context]) {
    if (context != null) {
      final scope = context.dependOnInheritedWidgetOfExactType<AppStringsScope>();
      if (scope != null) return scope.langCode;
    }
    return AppSettings.instance.resolvedLanguageCode;
  }

  static String monthShort(int month, [BuildContext? context]) {
    final code = codeOf(context);
    final list = _shortMonths[code] ?? _shortMonths['en_GB']!;
    return list[(month - 1).clamp(0, 11)];
  }

  static String monthLong(int month, [BuildContext? context]) {
    final code = codeOf(context);
    final list = _longMonths[code] ?? _longMonths['en_GB']!;
    return list[(month - 1).clamp(0, 11)];
  }

  static String weekdayLong(int weekday, [BuildContext? context]) {
    final code = codeOf(context);
    final list = _weekdays[code] ?? _weekdays['en_GB']!;
    return list[(weekday - 1).clamp(0, 6)];
  }

  static String tr(
    String text, {
    BuildContext? context,
    Map<String, String>? args,
  }) {
    final code = codeOf(context);
    var resolved = _lookup(text, code);
    if (args != null && args.isNotEmpty) {
      args.forEach((k, v) {
        resolved = resolved.replaceAll('{$k}', v);
      });
    }
    return resolved;
  }

  static final Map<String, Map<String, String>> _lowerTables = {
    for (final code in _tables.keys)
      code: {
        for (final kv in _extraTables[code]!.entries) kv.key.toLowerCase(): kv.value,
        for (final kv in _internalTables[code]!.entries) kv.key.toLowerCase(): kv.value,
        for (final kv in _tables[code]!.entries) kv.key.toLowerCase(): kv.value,
      },
  };

  static String _matchCase(String source, String translated) {
    final letters = source.replaceAll(RegExp(r'[^A-Za-zÀ-ÖØ-öø-ÿ]'), '');
    if (letters.isNotEmpty && letters == letters.toUpperCase()) {
      return translated.toUpperCase();
    }
    return translated;
  }

  static String? _directLookup(String text, String code) {
    final exact = _tables[code]?[text] ??
        _internalTables[code]?[text] ??
        _extraTables[code]?[text];
    if (exact != null) return exact;
    final lower = _lowerTables[code]?[text.toLowerCase()];
    if (lower != null) return _matchCase(text, lower);
    final norm = text
        .replaceAll('’', "'")
        .replaceAll('‘', "'")
        .replaceAll('“', '"')
        .replaceAll('”', '"');
    if (norm != text) {
      final normExact = _tables[code]?[norm] ??
          _internalTables[code]?[norm] ??
          _extraTables[code]?[norm];
      if (normExact != null) return normExact;
      final normLower = _lowerTables[code]?[norm.toLowerCase()];
      if (normLower != null) return _matchCase(text, normLower);
    }
    return null;
  }

  static String _lookup(String text, String code) {
    if (code == 'en_GB' || text.isEmpty) return text;
    final hit = _directLookup(text, code);
    if (hit != null) return hit;
    if (code == 'en_US') return _translateUsSpelling(text);
    return _translateDynamic(text, code);
  }

  static const Map<String, String> _usSpellings = {
    'organisation': 'organization',
    'organisations': 'organizations',
    'organise': 'organize',
    'organised': 'organized',
    'organising': 'organizing',
    'colour': 'color',
    'colours': 'colors',
    'coloured': 'colored',
    'favourite': 'favorite',
    'favourites': 'favorites',
    'unfavourite': 'unfavorite',
    'centre': 'center',
    'centres': 'centers',
    'programme': 'program',
    'programmes': 'programs',
    'behaviour': 'behavior',
    'behaviours': 'behaviors',
    'behavioural': 'behavioral',
    'practised': 'practiced',
    'licence': 'license',
    'licences': 'licenses',
    'kilometre': 'kilometer',
    'kilometres': 'kilometers',
    'metre': 'meter',
    'metres': 'meters',
    'customise': 'customize',
    'customised': 'customized',
    'personalise': 'personalize',
    'personalised': 'personalized',
    'visualise': 'visualize',
    'synchronise': 'synchronize',
    'synchronised': 'synchronized',
    'synchronisation': 'synchronization',
    'recognise': 'recognize',
    'recognised': 'recognized',
    'unrecognised': 'unrecognized',
    'categorise': 'categorize',
    'prioritise': 'prioritize',
    'minimise': 'minimize',
    'maximise': 'maximize',
    'specialised': 'specialized',
    'normalised': 'normalized',
    'utilised': 'utilized',
    'utilise': 'utilize',
    'analyse': 'analyze',
    'finalise': 'finalize',
    'initialise': 'initialize',
    'cancelled': 'canceled',
    'cancelling': 'canceling',
    'labelled': 'labeled',
    'labelling': 'labeling',
    'grey': 'gray',
    'orthopaedic': 'orthopedic',
    'honour': 'honor',
    'honours': 'honors',
    'enquiries': 'inquiries',
    'enquiry': 'inquiry',
    'defence': 'defense',
    'offence': 'offense',
    'catalogue': 'catalog',
  };

  static final RegExp _wordRegex = RegExp(r'\b[A-Za-z]+\b');

  static String _translateUsSpelling(String text) {
    return text.replaceAllMapped(_wordRegex, (m) {
      final w = m.group(0)!;
      final repl = _usSpellings[w.toLowerCase()];
      if (repl == null) return w;
      if (w == w.toUpperCase()) return repl.toUpperCase();
      if (w[0] == w[0].toUpperCase()) {
        return repl[0].toUpperCase() + repl.substring(1);
      }
      return repl;
    });
  }

  static const Map<String, Map<String, List<String>>> _pluralNouns = {
    'exercise': {
      'de': ['Übung', 'Übungen'],
      'es': ['Ejercicio', 'Ejercicios'],
      'fr': ['Exercice', 'Exercices'],
      'sv': ['Övning', 'Övningar'],
    },
    'skill': {
      'de': ['Fähigkeit', 'Fähigkeiten'],
      'es': ['Habilidad', 'Habilidades'],
      'fr': ['Compétence', 'Compétences'],
      'sv': ['Färdighet', 'Färdigheter'],
    },
    'session': {
      'de': ['Einheit', 'Einheiten'],
      'es': ['Sesión', 'Sesiones'],
      'fr': ['Séance', 'Séances'],
      'sv': ['Pass', 'Pass'],
    },
    'goal': {
      'de': ['Ziel', 'Ziele'],
      'es': ['Objetivo', 'Objetivos'],
      'fr': ['Objectif', 'Objectifs'],
      'sv': ['Mål', 'Mål'],
    },
    'active goal': {
      'de': ['aktives Ziel', 'aktive Ziele'],
      'es': ['objetivo activo', 'objetivos activos'],
      'fr': ['objectif actif', 'objectifs actifs'],
      'sv': ['aktivt mål', 'aktiva mål'],
    },
    'photo': {
      'de': ['Foto', 'Fotos'],
      'es': ['Foto', 'Fotos'],
      'fr': ['Photo', 'Photos'],
      'sv': ['Foto', 'Foton'],
    },
    'video': {
      'de': ['Video', 'Videos'],
      'es': ['Vídeo', 'Vídeos'],
      'fr': ['Vidéo', 'Vidéos'],
      'sv': ['Video', 'Videor'],
    },
    'document': {
      'de': ['Dokument', 'Dokumente'],
      'es': ['Documento', 'Documentos'],
      'fr': ['Document', 'Documents'],
      'sv': ['Dokument', 'Dokument'],
    },
    'file': {
      'de': ['Datei', 'Dateien'],
      'es': ['Archivo', 'Archivos'],
      'fr': ['Fichier', 'Fichiers'],
      'sv': ['Fil', 'Filer'],
    },
    'record': {
      'de': ['Eintrag', 'Einträge'],
      'es': ['Registro', 'Registros'],
      'fr': ['Dossier', 'Dossiers'],
      'sv': ['Post', 'Poster'],
    },
    'entry': {
      'de': ['Eintrag', 'Einträge'],
      'es': ['Registro', 'Registros'],
      'fr': ['Entrée', 'Entrées'],
      'sv': ['Post', 'Poster'],
    },
    'client': {
      'de': ['Kunde', 'Kunden'],
      'es': ['Cliente', 'Clientes'],
      'fr': ['Client', 'Clients'],
      'sv': ['Klient', 'Klienter'],
    },
    'dog': {
      'de': ['Hund', 'Hunde'],
      'es': ['Perro', 'Perros'],
      'fr': ['Chien', 'Chiens'],
      'sv': ['Hund', 'Hundar'],
    },
    'reminder': {
      'de': ['Erinnerung', 'Erinnerungen'],
      'es': ['Recordatorio', 'Recordatorios'],
      'fr': ['Rappel', 'Rappels'],
      'sv': ['Påminnelse', 'Påminnelser'],
    },
    'item': {
      'de': ['Element', 'Elemente'],
      'es': ['Elemento', 'Elementos'],
      'fr': ['Élément', 'Éléments'],
      'sv': ['Objekt', 'Objekt'],
    },
    'result': {
      'de': ['Ergebnis', 'Ergebnisse'],
      'es': ['Resultado', 'Resultados'],
      'fr': ['Résultat', 'Résultats'],
      'sv': ['Resultat', 'Resultat'],
    },
    'event': {
      'de': ['Ereignis', 'Ereignisse'],
      'es': ['Evento', 'Eventos'],
      'fr': ['Événement', 'Événements'],
      'sv': ['Händelse', 'Händelser'],
    },
    'competition': {
      'de': ['Wettkampf', 'Wettkämpfe'],
      'es': ['Competición', 'Competiciones'],
      'fr': ['Compétition', 'Compétitions'],
      'sv': ['Tävling', 'Tävlingar'],
    },
    'activity': {
      'de': ['Aktivität', 'Aktivitäten'],
      'es': ['Actividad', 'Actividades'],
      'fr': ['Activité', 'Activités'],
      'sv': ['Aktivitet', 'Aktiviteter'],
    },
    'template': {
      'de': ['Vorlage', 'Vorlagen'],
      'es': ['Plantilla', 'Plantillas'],
      'fr': ['Modèle', 'Modèles'],
      'sv': ['Mall', 'Mallar'],
    },
    'note': {
      'de': ['Notiz', 'Notizen'],
      'es': ['Nota', 'Notas'],
      'fr': ['Note', 'Notes'],
      'sv': ['Anteckning', 'Anteckningar'],
    },
    'milestone': {
      'de': ['Meilenstein', 'Meilensteine'],
      'es': ['Hito', 'Hitos'],
      'fr': ['Étape', 'Étapes'],
      'sv': ['Milstolpe', 'Milstolpar'],
    },
    'day': {
      'de': ['Tag', 'Tage'],
      'es': ['día', 'días'],
      'fr': ['jour', 'jours'],
      'sv': ['dag', 'dagar'],
    },
    'week': {
      'de': ['Woche', 'Wochen'],
      'es': ['semana', 'semanas'],
      'fr': ['semaine', 'semaines'],
      'sv': ['vecka', 'veckor'],
    },
    'month': {
      'de': ['Monat', 'Monate'],
      'es': ['mes', 'meses'],
      'fr': ['mois', 'mois'],
      'sv': ['månad', 'månader'],
    },
    'year': {
      'de': ['Jahr', 'Jahre'],
      'es': ['año', 'años'],
      'fr': ['an', 'ans'],
      'sv': ['år', 'år'],
    },
    'hour': {
      'de': ['Stunde', 'Stunden'],
      'es': ['hora', 'horas'],
      'fr': ['heure', 'heures'],
      'sv': ['timme', 'timmar'],
    },
    'hr': {
      'de': ['Std.', 'Std.'],
      'es': ['h', 'h'],
      'fr': ['h', 'h'],
      'sv': ['tim', 'tim'],
    },
    'minute': {
      'de': ['Minute', 'Minuten'],
      'es': ['minuto', 'minutos'],
      'fr': ['minute', 'minutes'],
      'sv': ['minut', 'minuter'],
    },
    'min': {
      'de': ['Min.', 'Min.'],
      'es': ['min', 'min'],
      'fr': ['min', 'min'],
      'sv': ['min', 'min'],
    },
    'completed': {
      'de': ['abgeschlossen', 'abgeschlossen'],
      'es': ['completados', 'completados'],
      'fr': ['terminés', 'terminés'],
      'sv': ['slutförda', 'slutförda'],
    },
    'overdue': {
      'de': ['überfällig', 'überfällig'],
      'es': ['atrasados', 'atrasados'],
      'fr': ['en retard', 'en retard'],
      'sv': ['försenade', 'försenade'],
    },
    'awaiting review': {
      'de': ['ausstehend', 'ausstehend'],
      'es': ['pendientes de revisión', 'pendientes de revisión'],
      'fr': ['en attente de révision', 'en attente de révision'],
      'sv': ['väntar på granskning', 'väntar på granskning'],
    },
    'total assigned': {
      'de': ['insgesamt zugewiesen', 'insgesamt zugewiesen'],
      'es': ['asignados en total', 'asignados en total'],
      'fr': ['attribués au total', 'attribués au total'],
      'sv': ['totalt tilldelade', 'totalt tilldelade'],
    },
    'recorded': {
      'de': ['erfasst', 'erfasst'],
      'es': ['registrados', 'registrados'],
      'fr': ['enregistrés', 'enregistrés'],
      'sv': ['registrerade', 'registrerade'],
    },
  };

  static String? _canonicalPluralKey(String rawLower) {
    if (_pluralNouns.containsKey(rawLower)) return rawLower;
    if (rawLower == 'exercises') return 'exercise';
    if (rawLower == 'skills') return 'skill';
    if (rawLower == 'sessions') return 'session';
    if (rawLower == 'goals') return 'goal';
    if (rawLower == 'active goals') return 'active goal';
    if (rawLower == 'photos') return 'photo';
    if (rawLower == 'videos') return 'video';
    if (rawLower == 'documents') return 'document';
    if (rawLower == 'files') return 'file';
    if (rawLower == 'records') return 'record';
    if (rawLower == 'entries') return 'entry';
    if (rawLower == 'clients') return 'client';
    if (rawLower == 'dogs') return 'dog';
    if (rawLower == 'reminders') return 'reminder';
    if (rawLower == 'items') return 'item';
    if (rawLower == 'results') return 'result';
    if (rawLower == 'events') return 'event';
    if (rawLower == 'competitions') return 'competition';
    if (rawLower == 'activities') return 'activity';
    if (rawLower == 'templates') return 'template';
    if (rawLower == 'notes') return 'note';
    if (rawLower == 'milestones') return 'milestone';
    if (rawLower == 'days') return 'day';
    if (rawLower == 'weeks') return 'week';
    if (rawLower == 'months') return 'month';
    if (rawLower == 'years') return 'year';
    if (rawLower == 'hours') return 'hour';
    if (rawLower == 'hrs') return 'hr';
    if (rawLower == 'minutes') return 'minute';
    if (rawLower == 'mins') return 'min';
    return null;
  }

  static String _translateTimePhrase(String when, String code) {
    final trimmed = when.trim();
    final low = trimmed.toLowerCase();
    switch (low) {
      case 'today':
        return _directLookup('Today', code)?.toLowerCase() ?? trimmed;
      case 'yesterday':
        return switch (code) {
          'de' => 'gestern',
          'es' => 'ayer',
          'fr' => 'hier',
          'sv' => 'igår',
          _ => trimmed,
        };
      case 'just now':
        return switch (code) {
          'de' => 'gerade eben',
          'es' => 'ahora mismo',
          'fr' => 'à l’instant',
          'sv' => 'just nu',
          _ => trimmed,
        };
      case 'last week':
        return switch (code) {
          'de' => 'letzte Woche',
          'es' => 'la semana pasada',
          'fr' => 'la semaine dernière',
          'sv' => 'förra veckan',
          _ => trimmed,
        };
      case 'last month':
        return switch (code) {
          'de' => 'letzten Monat',
          'es' => 'el mes pasado',
          'fr' => 'le mois dernier',
          'sv' => 'förra månaden',
          _ => trimmed,
        };
      case 'never':
        return _directLookup('Never', code)?.toLowerCase() ?? trimmed;
    }
    final agoMatch = RegExp(
      r'^(\d+(?:\.\d+)?)\s+(day|days|week|weeks|month|months|year|years|hour|hours|hr|hrs|minute|minutes|min|mins)\s+ago$',
      caseSensitive: false,
    ).firstMatch(trimmed);
    if (agoMatch != null) {
      final n = agoMatch.group(1)!;
      final unitKey = _canonicalPluralKey(agoMatch.group(2)!.toLowerCase());
      if (unitKey != null) {
        final pair = _pluralNouns[unitKey]?[code];
        if (pair != null) {
          final isOne = n == '1';
          final unitWord = isOne ? pair[0] : pair[1];
          return switch (code) {
            'de' => 'vor $n $unitWord',
            'es' => 'hace $n $unitWord',
            'fr' => 'il y a $n $unitWord',
            'sv' => 'för $n $unitWord sedan',
            _ => trimmed,
          };
        }
      }
    }
    final direct = _directLookup(trimmed, code);
    return direct ?? trimmed;
  }

  static String _translateDateTokens(String text, String code) {
    final fullDate = RegExp(
      r'^(\d{1,2})\s+(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec|January|February|March|April|June|July|August|September|October|November|December)\s+(\d{4})$',
      caseSensitive: false,
    ).firstMatch(text.trim());
    if (fullDate != null) {
      final d = fullDate.group(1)!;
      final monRaw = fullDate.group(2)!;
      final y = fullDate.group(3)!;
      final mIdx = _monthIndex(monRaw);
      if (mIdx != null) {
        final mapM = monRaw.length <= 3 ? _shortMonths[code] : _longMonths[code];
        final mName = mapM != null ? mapM[mIdx - 1] : monRaw;
        final res = '$d $mName $y';
        return _matchCase(text, res);
      }
    }
    return text;
  }

  static int? _monthIndex(String raw) {
    switch (raw.toLowerCase()) {
      case 'jan':
      case 'january':
        return 1;
      case 'feb':
      case 'february':
        return 2;
      case 'mar':
      case 'march':
        return 3;
      case 'apr':
      case 'april':
        return 4;
      case 'may':
        return 5;
      case 'jun':
      case 'june':
        return 6;
      case 'jul':
      case 'july':
        return 7;
      case 'aug':
      case 'august':
        return 8;
      case 'sep':
      case 'september':
        return 9;
      case 'oct':
      case 'october':
        return 10;
      case 'nov':
      case 'november':
        return 11;
      case 'dec':
      case 'december':
        return 12;
      default:
        return null;
    }
  }

  static String _translateDynamic(String text, String code) {
    if (text.startsWith('Text size ')) {
      final size = text.substring('Text size '.length);
      final prefix = switch (code) {
        'de' => 'Textgröße',
        'es' => 'Tamaño de texto',
        'fr' => 'Taille du texte',
        'sv' => 'Textstorlek',
        _ => 'Text size',
      };
      return '$prefix ${_lookup(size, code)}';
    }
    if (text.startsWith('Version ')) {
      final v = text.substring('Version '.length);
      final prefix = switch (code) {
        'es' => 'Versión',
        _ => 'Version',
      };
      return '$prefix $v';
    }
    if (text.startsWith('Date Range · ')) {
      final p = text.substring('Date Range · '.length);
      final prefix = switch (code) {
        'de' => 'Zeitraum',
        'es' => 'Rango de fechas',
        'fr' => 'Période',
        'sv' => 'Tidsperiod',
        _ => 'Date Range',
      };
      return '$prefix · ${_lookup(p, code)}';
    }
    if (text.startsWith('Dog: ')) {
      final d = text.substring('Dog: '.length);
      final prefix = switch (code) {
        'de' => 'Hund',
        'es' => 'Perro',
        'fr' => 'Chien',
        'sv' => 'Hund',
        _ => 'Dog',
      };
      return '$prefix: $d';
    }
    if (text.startsWith('Scope: ')) {
      final s = text.substring('Scope: '.length);
      final prefix = switch (code) {
        'de' => 'Bereich',
        'es' => 'Alcance',
        'fr' => 'Portée',
        'sv' => 'Omfång',
        _ => 'Scope',
      };
      return '$prefix: ${_lookup(s, code)}';
    }
    if (text.startsWith('Today · ')) {
      final rest = text.substring('Today · '.length);
      return '${_lookup('Today', code)} · $rest';
    }
    if (text.startsWith('Preview · ')) {
      final rest = text.substring('Preview · '.length);
      final prefix = switch (code) {
        'de' => 'Vorschau',
        'es' => 'Vista previa',
        'fr' => 'Aperçu',
        'sv' => 'Förhandsvisning',
        _ => 'Preview',
      };
      return '$prefix · $rest';
    }
    if (text.startsWith('Last Active: Just Now')) {
      return switch (code) {
        'de' => 'Zuletzt aktiv: Gerade eben',
        'es' => 'Última actividad: Ahora mismo',
        'fr' => 'Dernière activité : À l’instant',
        'sv' => 'Senast aktiv: Just nu',
        _ => text,
      };
    }
    if (text.startsWith('Last Active: ')) {
      final rest = text.substring('Last Active: '.length);
      final prefix = switch (code) {
        'de' => 'Zuletzt aktiv',
        'es' => 'Última actividad',
        'fr' => 'Dernière activité',
        'sv' => 'Senast aktiv',
        _ => 'Last Active',
      };
      return '$prefix: $rest';
    }
    if (text.startsWith('Cloud Storage: ') && text.endsWith(' used')) {
      final val = text.substring('Cloud Storage: '.length, text.length - ' used'.length);
      return switch (code) {
        'de' => 'Cloud-Speicher: $val belegt',
        'es' => 'Nube: $val usados',
        'fr' => 'Stockage cloud : $val utilisés',
        'sv' => 'Molnlagring: $val använt',
        _ => text,
      };
    }
    if (text.startsWith('of ') && text.endsWith(' GB')) {
      final val = text.substring(3);
      return switch (code) {
        'de' => 'von $val',
        'es' => 'de $val',
        'fr' => 'sur $val',
        'sv' => 'av $val',
        _ => text,
      };
    }
    if (text.endsWith(' Active')) {
      final num = text.substring(0, text.length - ' Active'.length);
      return '$num ${_lookup('Active', code)}';
    }
    if (text.endsWith(' is already active.')) {
      final name = text.substring(0, text.length - ' is already active.'.length);
      return switch (code) {
        'de' => '$name ist bereits aktiv.',
        'es' => '$name ya está activo.',
        'fr' => '$name est déjà actif.',
        'sv' => '$name är redan aktivt.',
        _ => text,
      };
    }
    if (text.endsWith(' min read')) {
      final n = text.substring(0, text.length - ' min read'.length);
      return switch (code) {
        'de' => '$n Min. Lesezeit',
        'es' => '$n min de lectura',
        'fr' => '$n min de lecture',
        'sv' => '$n min lästid',
        _ => text,
      };
    }
    if (text.startsWith('e.g. ')) {
      final rest = text.substring('e.g. '.length);
      final prefix = switch (code) {
        'de' => 'z. B.',
        'es' => 'p. ej.',
        'fr' => 'ex.',
        'sv' => 't.ex.',
        _ => 'e.g.',
      };
      return '$prefix $rest';
    }
    if (text.endsWith(' (optional)')) {
      final base = text.substring(0, text.length - ' (optional)'.length);
      return '${_lookup(base, code)} (${_lookup('optional', code)})';
    }
    if (text.endsWith(' *') && text.length > 2) {
      final base = text.substring(0, text.length - 2);
      return '${_lookup(base, code)} *';
    }
    final countBracket = RegExp(r'^([A-Za-z &/]+)\s+\((\d+)\)$').firstMatch(text);
    if (countBracket != null) {
      final head = countBracket.group(1)!;
      final num = countBracket.group(2)!;
      return '${_lookup(head, code)} ($num)';
    }
    final noMatching = RegExp(r'^No ([A-Za-z ]+) matching "(.+)"$').firstMatch(text);
    if (noMatching != null) {
      final q = noMatching.group(2)!;
      return switch (code) {
        'de' => 'Keine Treffer für „$q“',
        'es' => 'Sin resultados para "$q"',
        'fr' => 'Aucun résultat pour « $q »',
        'sv' => 'Inga träffar för "$q"',
        _ => text,
      };
    }
    if (text.endsWith(' ›')) {
      final inner = text.substring(0, text.length - 2);
      return '${_lookup(inner, code)} ›';
    }
    if (text.endsWith(' →')) {
      final inner = text.substring(0, text.length - 2);
      return '${_lookup(inner, code)} →';
    }
    if (text.endsWith(' copied to clipboard.')) {
      final head = text.substring(0, text.length - ' copied to clipboard.'.length);
      final h = _directLookup(head, code) ?? head;
      return switch (code) {
        'de' => '$h in die Zwischenablage kopiert.',
        'es' => '$h copiado al portapapeles.',
        'fr' => '$h copié dans le presse-papiers.',
        'sv' => '$h kopierat till urklipp.',
        _ => text,
      };
    }
    if (text.endsWith(' copied to clipboard')) {
      final head = text.substring(0, text.length - ' copied to clipboard'.length);
      final h = _directLookup(head, code) ?? head;
      return switch (code) {
        'de' => '$h in die Zwischenablage kopiert',
        'es' => '$h copiado al portapapeles',
        'fr' => '$h copié dans le presse-papiers',
        'sv' => '$h kopierat till urklipp',
        _ => text,
      };
    }
    if (text.startsWith('Last trained ')) {
      final rest = text.substring('Last trained '.length);
      final translatedWhen = _translateTimePhrase(rest, code);
      return switch (code) {
        'de' => 'Zuletzt trainiert: $translatedWhen',
        'es' => 'Último entreno: $translatedWhen',
        'fr' => 'Dernier entraînement : $translatedWhen',
        'sv' => 'Senast tränad: $translatedWhen',
        _ => text,
      };
    }
    if (text.startsWith('Target: ')) {
      final rest = text.substring('Target: '.length);
      final prefix = switch (code) {
        'de' => 'Ziel',
        'es' => 'Objetivo',
        'fr' => 'Objectif',
        'sv' => 'Mål',
        _ => 'Target',
      };
      if (rest.endsWith('% success')) {
        final pct = rest.substring(0, rest.length - '% success'.length);
        final suffix = switch (code) {
          'de' => '% Erfolg',
          'es' => '% de éxito',
          'fr' => '% de réussite',
          'sv' => '% framgång',
          _ => '% success',
        };
        return '$prefix: $pct$suffix';
      }
      final dateRest = _translateDateTokens(rest, code);
      if (dateRest != rest) return '$prefix: $dateRest';
      final directRest = _directLookup(rest, code);
      return '$prefix: ${directRest ?? rest}';
    }
    if (text.startsWith('Open ')) {
      final rest = text.substring('Open '.length);
      final cat = _directLookup(rest, code);
      if (cat != null) {
        return switch (code) {
          'de' => '$cat öffnen',
          'es' => 'Abrir $cat',
          'fr' => 'Ouvrir $cat',
          'sv' => 'Öppna $cat',
          _ => text,
        };
      }
    }
    if (text.startsWith('Schedule ')) {
      final rest = text.substring('Schedule '.length);
      final cat = _directLookup(rest, code);
      if (cat != null) {
        return switch (code) {
          'de' => '$cat planen',
          'es' => 'Programar $cat',
          'fr' => 'Planifier $cat',
          'sv' => 'Schemalägg $cat',
          _ => text,
        };
      }
    }
    // Standalone relative time "<N> days ago" / "2 weeks ago"
    final standaloneAgo = _translateTimePhrase(text, code);
    if (standaloneAgo != text) return standaloneAgo;

    // "<N> min/days/hours before"
    final beforeMatch = RegExp(
      r'^(\d+)\s+(min|mins|minute|minutes|hr|hrs|hour|hours|day|days|week|weeks)\s+before$',
      caseSensitive: false,
    ).firstMatch(text);
    if (beforeMatch != null) {
      final n = beforeMatch.group(1)!;
      final uk = _canonicalPluralKey(beforeMatch.group(2)!.toLowerCase());
      if (uk != null) {
        final pair = _pluralNouns[uk]?[code];
        if (pair != null) {
          final word = n == '1' ? pair[0] : pair[1];
          return switch (code) {
            'de' => '$n $word vorher',
            'es' => '$n $word antes',
            'fr' => '$n $word avant',
            'sv' => '$n $word före',
            _ => text,
          };
        }
      }
    }

    // Pluralized counts e.g. "4 Exercises", "1 active goal", "3 Photos added", "0 completed"
    final countMatch = RegExp(r'^(\d+(?:\.\d+)?)\s+([A-Za-zÀ-ÖØ-öø-ÿ &/-]+)$').firstMatch(text);
    if (countMatch != null) {
      final n = countMatch.group(1)!;
      final tail = countMatch.group(2)!.trim();
      final tailLow = tail.toLowerCase();
      final uk = _canonicalPluralKey(tailLow);
      if (uk != null) {
        final pair = _pluralNouns[uk]?[code];
        if (pair != null) {
          final word = n == '1' ? pair[0] : pair[1];
          return _matchCase(text, '$n $word');
        }
      }
      if (tailLow.endsWith(' added')) {
        final nounRaw = tailLow.substring(0, tailLow.length - ' added'.length);
        final nounUk = _canonicalPluralKey(nounRaw);
        final pair = nounUk == null ? null : (_pluralNouns[nounUk]?[code]);
        if (pair != null) {
          final word = n == '1' ? pair[0] : pair[1];
          return switch (code) {
            'de' => '$n $word hinzugefügt',
            'es' => '$n $word añadidos',
            'fr' => '$n $word ajoutés',
            'sv' => '$n $word tillagda',
            _ => text,
          };
        }
      }
      final directTail = _directLookup(tail, code);
      if (directTail != null) return '$n $directTail';
    }

    // Date strings like "1 September 2026" or "12 Jul 2026"
    final dateHit = _translateDateTokens(text, code);
    if (dateHit != text) return dateHit;

    // "Wk 1" .. "Wk 12"
    final wkMatch = RegExp(r'^Wk\s+(\d+)$', caseSensitive: false).firstMatch(text);
    if (wkMatch != null) {
      final n = wkMatch.group(1)!;
      return switch (code) {
        'de' => 'KW $n',
        'es' => 'Sem $n',
        'fr' => 'S$n',
        'sv' => 'V.$n',
        _ => text,
      };
    }

    // " · "-joined metadata lines (e.g. "Version 1.0.0 · What's New · Legal")
    if (text.contains(' · ')) {
      final parts = text.split(' · ');
      var anyChanged = false;
      final outParts = <String>[];
      for (final p in parts) {
        final tp = _lookup(p, code);
        if (tp != p) anyChanged = true;
        outParts.add(tp);
      }
      if (anyChanged) return outParts.join(' · ');
    }

    // Compositional UI action fallback when the noun is known
    const actionPrefixes = [
      'Add ', 'Edit ', 'Create ', 'New ', 'Save ', 'Delete ', 'Remove ',
      'Archive ', 'Restore ', 'Update ', 'View All ', 'View ', 'Search ',
      'Sort ', 'Clear ', 'Reset ', 'Export ', 'Select ', 'Manage ', 'Filter by ',
    ];
    for (final verbSpaced in actionPrefixes) {
      if (text.startsWith(verbSpaced)) {
        final rest = text.substring(verbSpaced.length);
        final noun = _directLookup(rest, code);
        if (noun != null) {
          final verb = verbSpaced.trimRight();
          final locVerb = _directLookup(verb, code);
          if (locVerb != null) return '$locVerb $noun';
        }
      }
    }

    if (text.startsWith('+ Add ')) {
      final rest = text.substring('+ Add '.length);
      return '+ ${_directLookup('Add', code) ?? 'Add'} ${_lookup(rest, code)}';
    }
    if (text.startsWith('+ ') && text.length > 2) {
      final rest = text.substring(2);
      return '+ ${_lookup(rest, code)}';
    }
    return text;
  }
}

extension UlvenikTrContext on BuildContext {
  String tr(String text, [Map<String, String>? args]) =>
      AppStrings.tr(text, context: this, args: args);
}

/// Drop-in `const`-friendly [Text] replacement that resolves translations via
/// [BuildContext.tr] inside [build], allowing `const` widget trees to react
/// immediately to runtime language changes.
class UText extends StatelessWidget {
  final String data;
  final TextStyle? style;
  final StrutStyle? strutStyle;
  final TextAlign? textAlign;
  final TextDirection? textDirection;
  final Locale? locale;
  final bool? softWrap;
  final TextOverflow? overflow;
  final TextScaler? textScaler;
  final int? maxLines;
  final String? semanticsLabel;
  final TextWidthBasis? textWidthBasis;
  final TextHeightBehavior? textHeightBehavior;
  final Color? selectionColor;

  const UText(
    this.data, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.locale,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
    this.textWidthBasis,
    this.textHeightBehavior,
    this.selectionColor,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      context.tr(data),
      style: style,
      strutStyle: strutStyle,
      textAlign: textAlign,
      textDirection: textDirection,
      locale: locale,
      softWrap: softWrap,
      overflow: overflow,
      textScaler: textScaler,
      maxLines: maxLines,
      semanticsLabel: semanticsLabel,
      textWidthBasis: textWidthBasis,
      textHeightBehavior: textHeightBehavior,
      selectionColor: selectionColor,
    );
  }
}
