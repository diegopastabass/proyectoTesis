import '../../l10n/l10n.dart';
import '../common/normalize.dart';

enum Unit {
  g,
  ml,
  unidad,
  porcion,
  taza,
  vaso,
  cda,
  cdta,
  rebanada,
  lata,
  scoop;

  String get label => l10n.terms.unit(this);
}

enum PortionSize {
  pequeno('pequeño'),
  mediano('mediano'),
  grande('grande');

  const PortionSize(this.stored);

  /// Nombre con que está guardada la porción en el catálogo.
  final String stored;
}

class UnitAlias {
  const UnitAlias(this.unit, this.factor);

  final Unit unit;

  /// Multiplicador hacia la unidad base (kg → g = 1000).
  final double factor;
}

/// Cómo se escriben las medidas, en español y en inglés: la lista entiende los dos.
final Map<String, UnitAlias> _unitAliases = () {
  final map = <String, UnitAlias>{};
  void alias(Unit unit, double factor, List<String> words) {
    for (final w in words) {
      map[w] = UnitAlias(unit, factor);
    }
  }

  alias(Unit.g, 1, ['g', 'gr', 'grs', 'gramo', 'gramos', 'gram', 'grams']);
  alias(Unit.g, 1000, ['kg', 'kgs', 'kilo', 'kilos', 'kilogramo', 'kilogramos', 'kilogram', 'kilograms']);
  // Etiquetas y recetas en unidades de EE. UU. ("8 oz de pechuga", "1 lb de carne molida").
  alias(Unit.g, 28.349523125, ['oz', 'onza', 'onzas', 'ounce', 'ounces']);
  alias(Unit.g, 453.59237, ['lb', 'lbs', 'libra', 'libras', 'pound', 'pounds']);
  alias(Unit.ml, 1, ['ml', 'cc', 'mililitro', 'mililitros', 'milliliter', 'milliliters', 'millilitre', 'millilitres']);
  alias(Unit.ml, 1000, ['l', 'lt', 'lts', 'litro', 'litros', 'liter', 'liters', 'litre', 'litres']);
  alias(Unit.unidad, 1, ['unidad', 'unidades', 'u', 'ud', 'uds', 'und', 'pieza', 'piezas', 'unit', 'units', 'piece', 'pieces', 'pc', 'pcs']);
  alias(Unit.porcion, 1, ['porcion', 'porciones', 'plato', 'platos', 'serving', 'servings', 'portion', 'portions', 'plate', 'plates', 'bowl', 'bowls']);
  alias(Unit.taza, 1, ['taza', 'tazas', 'cup', 'cups']);
  alias(Unit.vaso, 1, ['vaso', 'vasos', 'glass', 'glasses']);
  alias(Unit.cda, 1, ['cda', 'cdas', 'cucharada', 'cucharadas', 'tbsp', 'tbsps', 'tablespoon', 'tablespoons']);
  alias(Unit.cdta, 1, ['cdta', 'cdtas', 'cdita', 'cditas', 'cucharadita', 'cucharaditas', 'tsp', 'tsps', 'teaspoon', 'teaspoons']);
  alias(Unit.rebanada, 1, ['rebanada', 'rebanadas', 'lamina', 'laminas', 'lonja', 'lonjas', 'tajada', 'tajadas', 'rodaja', 'rodajas', 'slice', 'slices']);
  alias(Unit.lata, 1, ['lata', 'latas', 'can', 'cans', 'tin', 'tins']);
  alias(Unit.scoop, 1, ['scoop', 'scoops', 'medida', 'medidas']);
  return map;
}();

UnitAlias? lookupUnit(String token) => _unitAliases[token];

const _sizeAliases = {
  'pequeno': PortionSize.pequeno,
  'pequena': PortionSize.pequeno,
  'chico': PortionSize.pequeno,
  'chica': PortionSize.pequeno,
  'mediano': PortionSize.mediano,
  'mediana': PortionSize.mediano,
  'grande': PortionSize.grande,
  'grandes': PortionSize.grande,
  'small': PortionSize.pequeno,
  'medium': PortionSize.mediano,
  'large': PortionSize.grande,
  'big': PortionSize.grande,
};

PortionSize? lookupSize(String token) => _sizeAliases[token];

/// Volúmenes genéricos (ml) cuando el alimento no define la porción.
const genericMl = {Unit.taza: 240.0, Unit.vaso: 200.0, Unit.cda: 15.0, Unit.cdta: 5.0};

/// Pesos genéricos (g) cuando el alimento no define la porción.
const genericG = {Unit.scoop: 30.0};

bool samePortionName(String a, String b) => normalize(a) == normalize(b);
