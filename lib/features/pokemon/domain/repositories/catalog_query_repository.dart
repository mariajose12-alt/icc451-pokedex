import 'package:pokedex/features/pokemon/domain/entities/catalogo_query.dart';

/// Contrato para recordar el último criterio del catálogo: búsqueda, filtros
/// y orden (RF-FIL-04).
///
/// Vive en domain para que el Bloc no conozca dónde se guarda. Hoy lo
/// implementa `CatalogQueryStore` con SharedPreferences (capa data), pero
/// el Bloc funcionaría igual con cualquier otra implementación (RNF-MAN-03).
abstract interface class CatalogQueryRepository {
  /// Criterio guardado, o el criterio por defecto si no hay ninguno.
  CatalogoQuery load();

  /// Guarda [query] para la próxima vez que se abra la app.
  Future<void> save(CatalogoQuery query);
}
