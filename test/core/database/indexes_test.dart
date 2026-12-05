import 'package:drift/drift.dart' show Variable;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pokedex/core/database/app_database.dart';

// RNF-REN-02: los índices que usan las consultas de filtro, orden y ranking
// existen de verdad en la base, no solo en la documentación.
void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  // Nombres de los índices que SQLite tiene guardados para una tabla.
  Future<Set<String>> indicesDe(String tabla) async {
    final rows = await db
        .customSelect(
          'SELECT name FROM sqlite_master '
          "WHERE type = 'index' AND tbl_name = ? AND name LIKE 'idx_%'",
          variables: [Variable.withString(tabla)],
        )
        .get();
    return rows.map((row) => row.read<String>('name')).toSet();
  }

  test('una base nueva crea los índices de la app', () async {
    expect(await indicesDe('pokemons'), {
      'idx_pokemons_generation_id',
      'idx_pokemons_name',
    });
    expect(await indicesDe('pokemon_types'), {'idx_pokemon_types_type_id'});
    expect(await indicesDe('trivia_results'), {'idx_trivia_results_score'});
  });

  test('crear los índices dos veces no falla (IF NOT EXISTS)', () async {
    for (final statement in AppDatabase.indexStatements) {
      await db.customStatement(statement);
    }

    expect(await indicesDe('pokemons'), hasLength(2));
  });

  test('el filtro por tipo usa el índice de pokemon_types', () async {
    final plan = await db
        .customSelect(
          'EXPLAIN QUERY PLAN SELECT pokemon_id FROM pokemon_types '
          'WHERE type_id IN (1, 2)',
        )
        .get();

    final detalle = plan.map((row) => row.read<String>('detail')).join(' ');
    expect(detalle, contains('idx_pokemon_types_type_id'));
  });
}
