import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ulvenik/data/skill_library.dart';
import 'package:ulvenik/screens/add_skill_screen.dart';
import 'package:ulvenik/screens/edit_exercise_screen.dart';
import 'package:ulvenik/screens/exercise_details_screen.dart';
import 'package:ulvenik/screens/skill_details_screen.dart';
import 'package:ulvenik/screens/skills_list_screen.dart';
import 'package:ulvenik/screens/training_screen.dart';

void main() {
  const dog = 'Rex';

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TrainingSessionStore.resetForTesting();
    TrainingSessionStore.skillCatalogNotifier.value = [];
    TrainingSessionStore.registerCustomExercise('Heelwork', 'Left Turns', dogName: dog);
  });

  Future<void> pump(WidgetTester t, Widget w) async {
    t.view.physicalSize = const Size(1200, 4000);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: w));
    await t.pumpAndSettle();
  }

  test('details, archive and restore survive a reload', () async {
    final key = SkillLibrary.exerciseKey('Heelwork', 'Left Turns', dog);
    SkillLibrary.update(key, description: 'Tight turns', notes: 'Use a toy', archived: true);
    expect(SkillLibrary.exercises('Heelwork', dog), isEmpty);
    expect(SkillLibrary.exercises('Heelwork', dog, archived: true), ['Left Turns']);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    SkillLibrary.reset();
    await SkillLibrary.load();
    expect(SkillLibrary.info(key).description, 'Tight turns');
    expect(SkillLibrary.info(key).notes, 'Use a toy');
    expect(SkillLibrary.info(key).archived, isTrue);

    // Adding the same name again brings it back.
    TrainingSessionStore.registerCustomExercise('Heelwork', 'Left Turns', dogName: dog);
    expect(SkillLibrary.exercises('Heelwork', dog), ['Left Turns']);
  });

  test('archiving a skill hides it; deleting removes it and its exercises', () {
    final key = SkillLibrary.skillKey('Heelwork', dog);
    SkillLibrary.update(key, archived: true);
    expect(TrainingSessionStore.catalogForDog(dog), isEmpty);
    expect(TrainingSessionStore.catalogForDog(dog, includeArchived: true), hasLength(1));
    SkillLibrary.update(key, archived: false);
    SkillLibrary.deleteExercise('Heelwork', 'Left Turns', dog);
    expect(SkillLibrary.exercises('Heelwork', dog), isEmpty);
    SkillLibrary.deleteSkill('Heelwork', dog);
    expect(TrainingSessionStore.catalogForDog(dog, includeArchived: true), isEmpty);
  });

  testWidgets('skill page shows only real content', (t) async {
    await pump(t, const SkillDetailsScreen(skillName: 'Heelwork', dogName: dog));
    for (final text in [
      'Add a description',
      'No goal set',
      'Add Goal',
      'No media added yet.',
      'Add notes...',
      'No sessions logged for this skill yet.',
      'Skill added',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('Update Progress'), findsNothing);
    expect(find.textContaining('Off-Lead'), findsNothing);
  });

  testWidgets('exercise page shows saved description and notes, no samples', (t) async {
    SkillLibrary.update(SkillLibrary.exerciseKey('Heelwork', 'Left Turns', dog),
        description: 'Tight turns', notes: 'Use a toy');
    await pump(t, const ExerciseDetailsScreen(exerciseName: 'Left Turns', skillName: 'Heelwork', dogName: dog));
    expect(find.text('Tight turns'), findsOneWidget);
    expect(find.text('Use a toy'), findsOneWidget);
    expect(find.text('No goal set'), findsOneWidget);
    expect(find.text('No sessions recorded yet.'), findsOneWidget);
    expect(find.text('Update Progress'), findsNothing);
  });

  testWidgets('edit exercise saves name, description and notes together', (t) async {
    await pump(t, const EditExerciseScreen(exerciseName: 'Left Turns', skillName: 'Heelwork', dogName: dog));
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), 'Right Turns');
    await t.enterText(fields.at(1), 'Wide');
    await t.enterText(fields.at(2), 'Slow down');
    await t.tap(find.text('Save Changes').last);
    await t.pumpAndSettle();
    expect(SkillLibrary.exercises('Heelwork', dog), ['Right Turns']);
    final info = SkillLibrary.exerciseInfo('Heelwork', 'Right Turns', dog);
    expect(info.description, 'Wide');
    expect(info.notes, 'Slow down');
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('add skill keeps description and notes', (t) async {
    await pump(t, const AddSkillScreen(dogName: dog));
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), 'Retrieve');
    await t.enterText(fields.at(1), 'Bring it back');
    await t.enterText(fields.at(2), 'Dumbbell');
    await t.ensureVisible(find.text('Save Skill').last);
    await t.tap(find.text('Save Skill').last);
    await t.pumpAndSettle();
    final info = SkillLibrary.skillInfo('Retrieve', dog);
    expect(info.description, 'Bring it back');
    expect(info.notes, 'Dumbbell');
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('search finds exercises and shows an empty message', (t) async {
    await pump(t, const SkillsListScreen(dogName: dog));
    await t.enterText(find.byType(TextField).first, 'left');
    await t.pumpAndSettle();
    expect(find.text('Left Turns'), findsOneWidget);
    expect(find.text('Heelwork'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'zzz');
    await t.pumpAndSettle();
    expect(find.textContaining('No matching skills or exercises'), findsOneWidget);
  });
}
