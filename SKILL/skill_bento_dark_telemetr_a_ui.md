## name: diseno-bento-telemetria-oscura
description: Sistema de diseño Bento Dark UI con fondo negro profundo, tarjetas modulares gris carbón mate, tipografía geométrica con cifras tabulares y acentos luminosos en degradados suaves (menta-cian, ámbar-coral y magenta) para aplicaciones móviles de fitness y telemetría en Flutter.

# Guía de Diseño: Bento Dark Telemetría UI

## 1. Identidad Visual y Dirección Estética

Esta skill implementa una interfaz **Bento Dark UI de alta precisión**, organizada en tarjetas modulares oscuras con bordes redondeados suaves, tipografía geométrica limpia y visualizaciones de datos con degradados luminosos sutiles sobre superficies mate.

* **Prohibiciones:** No usar colores sólidos planos sin jerarquía, fondos claros mezclados sin contraste ni emojis como iconos de interfaz.

* **Iconografía:** Usar exclusivamente iconos vectoriales redondeados (`Icons.*_rounded`) en blanco suave o tintados al acento de cada módulo.

## 2. Paleta de Color (Tema Oscuro Mate + Acentos Luminosos)

* **Fondo base (`scaffoldBackgroundColor`):** `#0A0A0C` (Negro obsidiana profundo).

* **Superficie de tarjetas principales (`surface`):** `#16171A` (Carbón mate suave).

* **Superficie secundaria / sub-tarjetas e inputs:** `#1F2126` (Grafito oscuro).

* **Bordes sutiles de tarjetas:** `#272A30` (`1 px`).

* **Texto Principal:** `#F5F6F8` (Blanco humo de alta legibilidad).

* **Texto Secundario / Etiquetas:** `#8A8F99` (Gris neutro frío).

* **Acentos y Degradados de Telemetría:**

  * **Degradado Pasos / Actividad (Menta → Cian → Azul suave):** `#45EBA5` → `#38BDF8` → `#6366F1`.

  * **Degradado Energía / Calorías / Velocidad (Ámbar Solar → Coral → Rosa):** `#FBBF24` → `#FB7185` → `#EC4899`.

  * **Acento GPS / Ruta Activa (Turquesa Eléctrico → Azul):** `#2DD4BF` → `#3B82F6`.

  * **Alerta Crítica / Detección de Caída:** `#F43F5E` (Carmesí luminoso) sobre contenedor `#2B141A` con borde `#F43F5E`.

## 3. Tipografía y Jerarquía Numérica (`google_fonts`)

Configurar el paquete `google_fonts` para lograr una lectura técnica y moderna:

* **Títulos, encabezados y cifras principales:** `Plus Jakarta Sans` o `Outfit` (`w300`, `w500`, `w600`, `w700`) con `fontFeatures: [FontFeature.tabularFigures()]` para evitar saltos horizontales al actualizar pasos, tiempo o velocidad.

* **Etiquetas y cuerpo:** `Inter` o `Plus Jakarta Sans` (`w400`, `w500`).

* **Escala recomendada:**

  * Cifra principal de pasos / métrica central: `44sp`–`56sp`, peso `w300` o `w600` (estilo reloj/tablero moderno), color `#F5F6F8`.

  * Títulos de tarjeta Bento: `16sp`–`18sp`, peso `w600`, color `#F5F6F8`.

  * Subtítulos y etiquetas de métricas: `12sp`, peso `w500`, color `#8A8F99`.

## 4. Arquitectura Modular Bento & Visualizaciones

1. **Tarjetas Bento (`BorderRadius.circular(22)`):**

   * Fondo `#16171A`, borde fino `#272A30` (`1 px`), padding interno de `18–20 px` y separación de `12–14 px` entre módulos.

   * Combinar tarjetas de ancho completo con cuadrículas de 2 columnas (`Row` con `Expanded`) para métricas secundarias (distancia, tiempo, velocidad, calorías).

2. **Anillos y Barras de Progreso con Degradado (`CustomPainter`):**

   * En el bloque de **Contador de Pasos**, incluir un anillo circular o arco radial con pista oscura (`#252830`) y progreso en degradado (`#45EBA5` → `#38BDF8` → `#A855F7`), mostrando el número de pasos en el centro y el estado de actividad (`Quieto`, `Caminando`, `Corriendo`) debajo.

3. **Mapa / Ruta GPS Oscuro Elegante (alimentado por `geolocator`):**

   * Contenedor `#121316` con cuadrícula cartográfica muy sutil en `#1E2026`, trazo de ruta con halo luminoso difuso + línea principal en degradado (`#2DD4BF` → `#38BDF8` → `#F472B6`), punto de inicio en menta `#45EBA5` y posición actual con pulso ámbar `#FBBF24`.

4. **Botones y Controles:**

   * Botón principal (**Iniciar / Guardar sesión**): relleno luminoso con degradado suave o color sólido `#45EBA5` / `#FBBF24` con texto oscuro `#0A0A0C` (`w700`) para máximo contraste.

   * Botón de detener: fondo `#2B141A` con borde `#F43F5E` y texto `#FDA4AF`.

## 5. Formularios e Historial (CRUD)

* **Inputs en tema oscuro (`InputDecorationTheme`):**

  * Fondo `#1F2126` (`filled: true`), bordes redondeados `BorderRadius.circular(14)`, borde en reposo `#2C3038` (`1 px`) y borde enfocado en turquesa `#38BDF8` (`1.8 px`).

* **Tarjetas de Historial:**

  * Cada registro se muestra como una tarjeta Bento `#16171A` con los iconos de cada métrica (pasos, distancia, tiempo, velocidad y calorías), fecha en etiqueta discreta y miniatura oscura de la ruta GPS si tuvo recorrido.

  * Al tocar un registro se abre una vista de detalle limpia con opción de **Editar** o **Eliminar**.

## 6. Preservación Funcional Obligatoria

* Mantener intacta toda la lógica existente: autenticación biométrica con **Pigeon**, sesión y CRUD privado en **Supabase**, ubicación con **`geolocator`**, acelerómetro/caídas con **`sensors_plus`** y avisos de voz en español con **`flutter_tts`**.