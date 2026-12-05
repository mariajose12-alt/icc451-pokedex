import 'package:drift/drift.dart';

import 'connection.dart';
import 'daos/trivia_dao.dart';
import 'tables/pokemon_stats_table.dart';
import 'tables/type_efficacies_table.dart';
import 'tables/abilities_table.dart';
import 'tables/poke_types_table.dart';
import 'tables/pokemon_abilities_table.dart';
import 'tables/pokemon_table.dart';
import 'tables/pokemon_types_table.dart';
import 'tables/favorites_table.dart';
import 'tables/trivia_results_table.dart';
import 'tables/trivia_answers_table.dart';
import 'tables/sync_metadata_table.dart';
import 'tables/evolution_nodes_table.dart';
import 'tables/moves_table.dart';
import 'tables/pokemon_egg_groups_table.dart';
import 'tables/pokemon_form_types_table.dart';
import 'tables/pokemon_forms_table.dart';
import 'tables/pokemon_moves_table.dart';
import 'tables/version_groups_table.dart';
import 'tables/trivia_achievements_table.dart';
import 'daos/favorites_dao.dart';
import 'daos/catalogo_dao.dart';
import 'daos/detalle_dao.dart';
part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Pokemons,
    PokeTypes,
    Abilities,
    PokemonTypes,
    PokemonAbilities,
    PokemonStats,
    TypeEfficacies,
    Moves,
    VersionGroups,
    PokemonMoves,
    PokemonEggGroups,
    EvolutionNodes,
    PokemonForms,
    PokemonFormTypes,
    Favorites,
    TriviaResults,
    TriviaAnswers,
    TriviaAchievements,
    SyncMetadata,
  ],
  daos: [CatalogoDao, DetalleDao, FavoritesDao, TriviaDao],
)
class AppDatabase extends _$AppDatabase {
  // Constructor principal
  AppDatabase(super.executor);

  // Constructor para la app real, abre el archivo del telefono
  AppDatabase.archivo() : super(openConnection());

  // Versión del esquema. Cada vez que cambian las tablas, se sube en 1 y se
  //  1: esquema inicial.
  //  2: stats base y efectividades entre tipos (detalle del Pokémon).
  //  3: datos del detalle bajo demanda: habilidades con nombre es/en,
  //     movimientos, egg groups, evoluciones y formas.
  //  4: trivia: datos por respuesta (tiempo, pistas, puntos) y logros.
  //  5: índices para las consultas de filtro, orden y ranking (RNF-REN-02).
  @override
  int get schemaVersion => 5;

  /// Índices propios de la app (RNF-REN-02). Se crean con SQL porque así no
  /// dependen de regenerar el código de Drift. `IF NOT EXISTS` hace que sea
  /// seguro ejecutarlos más de una vez.
  ///
  /// No se indexa lo que SQLite ya indexa solo: las claves primarias
  /// (por ejemplo pokemon_types.pokemon_id, pokemon_stats.pokemon_id,
  /// favorites.pokemon_id) y la columna UNIQUE national_dex_number.
  /// Tampoco la búsqueda por nombre con LIKE '%texto%': un comodín al inicio
  /// no puede usar índice, y son solo ~1025 filas.
  static const List<String> indexStatements = <String>[
    // Filtro por generación: WHERE generation_id IN (...).
    'CREATE INDEX IF NOT EXISTS idx_pokemons_generation_id '
        'ON pokemons (generation_id)',
    // Orden por nombre: ORDER BY name evita ordenar en memoria.
    'CREATE INDEX IF NOT EXISTS idx_pokemons_name ON pokemons (name)',
    // Filtro por tipo: WHERE type_id IN (...) sobre la tabla de unión.
    'CREATE INDEX IF NOT EXISTS idx_pokemon_types_type_id '
        'ON pokemon_types (type_id)',
    // Ranking de la trivia: ORDER BY score DESC.
    'CREATE INDEX IF NOT EXISTS idx_trivia_results_score '
        'ON trivia_results (score)',
  ];

  Future<void> _createIndexes() async {
    for (final statement in indexStatements) {
      await customStatement(statement);
    }
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
    // Base nueva: crea todas las tablas y sus índices.
    onCreate: (m) async {
      await m.createAll();
      await _createIndexes();
    },

    // Base que ya existía en una versión anterior: solo se añade lo nuevo.
    // No se borra nada, así que favoritos y catálogo se conservan.
    onUpgrade: (m, from, to) async {
      if (from < 3) {
        // Solo se crean tablas y se agregan dos columnas nulas. No hace falta
        // forzar una nueva sincronización: estos datos se descargan al abrir
        // cada Pokémon, y los favoritos y el catálogo no se tocan.
        await m.addColumn(abilities, abilities.nameEs);
        await m.addColumn(abilities, abilities.nameEn);
        await m.createTable(moves);
        await m.createTable(versionGroups);
        await m.createTable(pokemonMoves);
        await m.createTable(pokemonEggGroups);
        await m.createTable(evolutionNodes);
        await m.createTable(pokemonForms);
        await m.createTable(pokemonFormTypes);
      }

      if (from < 4) {
        // Solo se agregan columnas con valor por defecto y una tabla nueva.
        // Los favoritos, el catálogo y las partidas viejas no se tocan.
        await m.addColumn(triviaResults, triviaResults.totalQuestions);
        await m.addColumn(triviaResults, triviaResults.hintsUsed);
        await m.addColumn(triviaAnswers, triviaAnswers.millisecondsUsed);
        await m.addColumn(triviaAnswers, triviaAnswers.hintsUsed);
        await m.addColumn(triviaAnswers, triviaAnswers.points);
        await m.createTable(triviaAchievements);
      }

      if (from < 5) {
        // Solo se crean índices: no cambia ningún dato.
        await _createIndexes();
      }
    },

    // Se ejecuta cada vez que se abre la base de datos.
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
