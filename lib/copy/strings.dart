// User-facing text (Spanish, Colombia), approved in
// claude/app-v2-phase3-copy.md. Decisions: "usted"; decimal comma; no
// severity labels; only sourced, non-dosed management notes.
//
// Keep every string the user can read in this file or in
// lib/content/leaf_classes.dart, so the copy can be reviewed in one place.

/// Model confidence with a decimal comma: 0.873 → "0,87".
String fmtConf(double v) => v.toStringAsFixed(2).replaceFirst('.', ',');

/// Test metrics, three decimals: 0.929 → "0,929".
String fmtMetric(double v) => v.toStringAsFixed(3).replaceFirst('.', ',');

/// Milliseconds as seconds with one decimal: 2140 → "2,1".
String fmtSeconds(int ms) => (ms / 1000).toStringAsFixed(1).replaceFirst('.', ',');

abstract final class S {
  // ── General ────────────────────────────────────────────────────────────
  static const appName = 'DECAF IA';
  static const tagline = 'Detección de Enfermedades en el Café con Inteligencia Artificial';
  static const navHome = 'Inicio';
  static const navHistory = 'Historial';
  static const navMap = 'Mapa';
  static const navGuide = 'Guía';
  static const ctaAnalyze = 'Analizar hoja';
  static const cancel = 'Cancelar';
  static const disclaimerShort = 'Herramienta de apoyo. No reemplaza la revisión de un técnico.';
  static const disclaimerLong =
      'DECAF IA le ayuda a revisar hojas de café, pero puede equivocarse. Antes de aplicar '
      'cualquier producto, consulte al Servicio de Extensión del Comité de Cafeteros de su municipio.';
  static const noneName = 'Sin detecciones';

  // ── Onboarding ─────────────────────────────────────────────────────────
  static const onb1Title = 'Qué detecta';
  static const onb1Body = 'Roya, picudo y minador en hojas de café. Si no encuentra nada, se lo dice.';
  static const onb2Title = 'Cómo tomar la foto';
  static const onb2Body = 'Una sola hoja, llenando el cuadro, con luz natural y sin sombra.';
  static const onb3Title = 'Todo queda en su teléfono';
  static const onb3Body = 'Las fotos se analizan en su teléfono. No se envían a ningún lado.';
  static const onbSkip = 'Saltar';
  static const onbNext = 'Siguiente';
  static const onbStart = 'Empezar';

  // ── Inicio ─────────────────────────────────────────────────────────────
  static const homeHeroTitle = 'Revise sus hojas de café';
  static const homeHeroBody = 'Detecta roya, picudo y minador en una foto. Funciona sin internet.';
  static const homeStatsTitle = 'Últimos 30 días';
  static String homeStatsNone(int n) => 'Sin detecciones: $n';
  static const homeStatsEmpty = 'Aún no hay análisis en los últimos 30 días.';
  static const homeRecentTitle = 'Recientes';
  static const homeRecentAll = 'Ver todo';
  static const homeEmptyTitle = 'Todavía no hay análisis';
  static const homeEmptyBody = 'Tome una foto de una hoja para empezar.';
  static const homeTipTitle = 'Consejo';
  static const homeTips = [
    'Una sola hoja por foto, llenando el cuadro.',
    'Mejor con luz natural y sin sombra sobre la hoja.',
    'Limpie el lente de la cámara antes de tomar la foto.',
    'Revise varias hojas del mismo lote, no solo una.',
  ];

  // ── Analizar ───────────────────────────────────────────────────────────
  static const analyzeSourceTitle = '¿De dónde sale la foto?';
  static const analyzeCamera = 'Cámara';
  static const analyzeGallery = 'Galería';
  static const analyzeHint = 'Una hoja, llenando el cuadro, con luz natural y sin sombra.';
  static const analyzeRetake = 'Tomar otra';
  static const analyzeRunning = 'Analizando…';
  static const failTimeoutTitle = 'El análisis tardó demasiado';
  static const failTimeoutBody = 'Cierre otras aplicaciones e intente de nuevo.';
  static const failErrorTitle = 'No se pudo analizar esta foto';
  static const failErrorBody = 'Pruebe con otra foto o intente de nuevo.';
  static const failModelTitle = 'El modelo no está disponible';
  static const failModelBody = 'Esta instalación está incompleta. Reinstale la aplicación.';

  // ── Ubicación ──────────────────────────────────────────────────────────
  static const locRationaleTitle = '¿Guardar la ubicación de cada análisis?';
  static const locRationaleBody =
      'Así podrá ver en el mapa dónde aparece cada problema en su finca. La ubicación se '
      'guarda solo en su teléfono. Puede usar la app sin ubicación.';
  static const locRationaleNo = 'Ahora no';
  static const locRationaleYes = 'Continuar';
  static const locGpsOff = 'Active la ubicación (GPS) del teléfono.';
  static const locBlockedTitle = 'La ubicación está desactivada para DECAF IA';
  static const locBlockedBody =
      'Para usarla, actívela en los ajustes del teléfono: Aplicaciones › DECAF IA › Permisos › Ubicación.';
  static const locBlockedOpen = 'Abrir ajustes';

  // ── Resultado ──────────────────────────────────────────────────────────
  static const resultTitleNew = 'Resultado';
  static const resultTitleSaved = 'Análisis guardado';
  static const snackSaved = 'Análisis guardado';
  static const snackUndo = 'Deshacer';
  static const snackDiscarded = 'Análisis descartado';
  static String chip(String className, double conf) => '$className ${fmtConf(conf)}';
  static String count(int n) => n == 1 ? '1 detección' : '$n detecciones';
  static const confLabel = 'Confianza del modelo';
  static const confMaxLabel = 'Confianza máxima';
  static const confHelp =
      'Qué tan seguro está el modelo de cada detección, de 0 a 1. No mide la gravedad ni es '
      'la probabilidad de que la planta esté enferma.';
  static const noneTitle = 'Sin detecciones';
  static const noneBody = 'El modelo no encontró roya, picudo ni minador con confianza mayor a 0,50.';
  static const noneCaution = 'Esto no confirma que la planta esté sana. Revise otras hojas.';
  static const noneTipsTitle = 'Para una foto más útil:';
  static const noneTips = [
    'Acerque la cámara a una sola hoja.',
    'Que la hoja ocupe casi toda la foto.',
    'Use luz natural, sin sombras ni reflejos.',
  ];
  static const todoTitle = 'Qué hacer';
  static const todo = [
    'Revise otras hojas y otras plantas del mismo lote antes de decidir.',
    'Anote el lote y la fecha en Notas para hacer seguimiento.',
    'Consulte al Servicio de Extensión del Comité de Cafeteros antes de aplicar cualquier producto.',
  ];
  static const photoMissing = 'La foto ya no está disponible.';
  static const legacyBadge = 'modelo anterior';
  static const legacyBadgeSemantics = 'Análisis hecho con un modelo anterior';
  static const legacyBody =
      'Este análisis se hizo con un modelo anterior de la app. Sus resultados no se pueden '
      'comparar con los actuales.';
  static const locOk = 'Ubicación registrada';
  static const locNoneTitle = 'Sin ubicación';
  static const locNoneBody = 'No se registró la ubicación de esta muestra.';
  static const locFakeTitle = 'Ubicación no real';
  static const locFakeBody = 'Una versión anterior guardó un punto fijo de El Socorro cuando no había GPS.';
  static const notesTitle = 'Notas';
  static const notesHint = 'Lote, variedad, observaciones…';
  static const notesSave = 'Guardar notas';
  static const notesSaved = 'Notas guardadas';
  static const share = 'Compartir';
  static String shareClassLine(String className, int n, double maxConf) =>
      '$className: ${count(n)} (confianza máx. ${fmtConf(maxConf)})';
  static String shareText(String date, List<String> lines) =>
      ['$appName · $date', ...lines, disclaimerShort].join('\n');
  static const shareFailed = 'No se pudo preparar la imagen para compartir.';
  static const photoOpenHint = 'Toque la foto para ampliarla';
  static const viewerTitle = 'Foto analizada';
  static const viewerHideBoxes = 'Ocultar cajas';
  static const viewerShowBoxes = 'Mostrar cajas';
  static String meta(String modelId, int inferenceMs) => 'Modelo $modelId · análisis ${fmtSeconds(inferenceMs)} s';

  // ── Historial ──────────────────────────────────────────────────────────
  static const historyTitle = 'Historial';
  static const historyAll = 'Todos';
  static const historySearch = 'Buscar en notas';
  static const historyToday = 'Hoy';
  static const historyYesterday = 'Ayer';
  static const historyDeleted = 'Análisis eliminado';
  static const historyEmptyTitle = 'Sin análisis guardados';
  static const historyEmptyBody = 'Toque «Analizar hoja» para revisar su primera hoja.';
  static const historyEmptyFiltered = 'Ningún análisis coincide con el filtro.';
  static const historyDeleteTitle = '¿Eliminar este análisis?';
  static const historyDeleteConfirm = 'Eliminar';
  static const historyClearTitle = '¿Borrar todo el historial?';
  static String historyClearBody(int n) => 'Se borrarán $n análisis y sus fotos. No se puede deshacer.';
  static const historyClearConfirm = 'Borrar todo';
  static const historyCleared = 'Historial borrado';

  // ── Mapa ───────────────────────────────────────────────────────────────
  static const mapTitle = 'Mapa';
  static const mapOffline = 'El mapa necesita internet; sus diagnósticos sí están guardados sin conexión.';
  static const mapEmptyTitle = 'Ningún análisis tiene ubicación';
  static const mapEmptyBody = 'Permita la ubicación al analizar para ver los puntos aquí.';
  static const mapMe = 'Mi ubicación';
  static const mapFit = 'Ver todos';
  static const mapFake = 'Ubicación no real (versión anterior sin GPS).';
  static const mapDetail = 'Ver análisis';
  static const mapLocating = 'Buscando su ubicación…';

  // ── Guía ───────────────────────────────────────────────────────────────
  static const guideIntro = 'Lo que la app puede detectar en una foto de una hoja.';
  static const guideLook = 'Qué buscar';
  static const guideTodo = 'Qué hacer';
  static const guideNote = 'Según Cenicafé';
  static const guideSource = 'Fuente';

  // ── Ajustes ────────────────────────────────────────────────────────────
  static const settingsTitle = 'Ajustes';
  static const settingsModel = 'Modelo';
  static const settingsModelReady = 'Listo en este teléfono';
  static const settingsModelPending = 'Se carga en el primer análisis';
  static const settingsModelMissing = 'No disponible en esta instalación. Reinstale la aplicación.';
  static const settingsLocation = 'Ubicación';
  static const settingsClear = 'Borrar historial';
  static const settingsAbout = 'Acerca de DECAF IA';
  static String settingsSaved(int n) => n == 1 ? '1 análisis guardado' : '$n análisis guardados';

  static const settingsLocOn = 'Permitida';
  static const settingsLocOff = 'No permitida';
  static const settingsLocGps = 'GPS del teléfono apagado';
  static const settingsLocActivate = 'Activar';
  static const settingsData = 'Datos';

  // ── Acerca de ──────────────────────────────────────────────────────────
  static const aboutWhatTitle = 'Qué es';
  static const aboutWhatPre = 'DECAF IA detecta roya, picudo y minador en fotos de hojas de café (';
  static const aboutWhatSci = 'Coffea arabica';
  static const aboutWhatPost = '). El análisis se hace en su teléfono, sin internet.';
  static const aboutMetricsHead1 = 'mAP50';
  static const aboutMetricsHead2 = 'mAP50-95';
  static const aboutOpenLicenses = 'Licencias de software y fuentes';
  static const aboutModelTitle = 'Modelo';
  static const aboutModelKind = 'YOLOv8m (detector de objetos)';
  static const aboutMetricsTitle = 'Desempeño en imágenes de prueba';
  static const aboutMetricsIntro =
      'Medido en 356 imágenes que el modelo no vio durante el entrenamiento (partición split_grouped_v1).';
  static const aboutMetricsAll = 'Todas';
  static const aboutMetricsNote = 'La roya es la clase en la que el modelo es menos preciso.';
  static const aboutMetricsHelp =
      'mAP50 y mAP50-95 son medidas estándar de qué tan bien el modelo encuentra y ubica cada '
      'problema; 1 sería perfecto.';
  static const aboutDataTitle = 'Datos';
  static const aboutDataBody = 'Entrenado con CoffeeLeaf-CO v2.1.0 (Zenodo, doi:10.5281/zenodo.24691602, CC BY 4.0).';
  static const aboutDataCredit =
      'Incluye imágenes propias de El Socorro (Santander) e imágenes de Silva et al. (2020), '
      'Mendeley Data, doi:10.17632/vfxf4trtcg.5 (CC BY 4.0).';
  static const aboutLicensesTitle = 'Licencias';
  static const aboutLicenses =
      'Pesos del modelo: AGPL-3.0 · Datos: CC BY 4.0 · Código de la app: ver repositorio · '
      'Fuentes tipográficas: SIL Open Font License 1.1';
  static const aboutPrivacyTitle = 'Privacidad';
  static const aboutPrivacy =
      'Las fotos, los resultados y la ubicación se guardan solo en su teléfono. La app usa '
      'internet únicamente para mostrar el mapa.';
  static const aboutAuthor = 'Desarrollado por Luis Esteban Rosas Ruiz.';
  static const aboutWebsite = 'decaf-ia.netlify.app';
  static String aboutVersion(String v) => 'Versión $v';
}
