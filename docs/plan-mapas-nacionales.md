# Plan de cobertura nacional con mínima huella

**Estado:** propuesta para debate, agrupada en el issue [#14](https://github.com/Mudo0/calculadora-zon/issues/14). **No reemplaza ni modifica** `PLAN-IMPLEMENTACION.md`; es un plan paralelo para el problema puntual de pasar a Argentina completa sin disparar el tamaño de los mapas.

## 1. Problema

Hoy el paquete portable medido cubre Córdoba con 310,6 MiB (JRE + Photon + OSRM + datos). El objetivo es atender orígenes de todo el país manteniendo el arch resultante lo más chico posible. La pregunta no es solo «qué motor usamos», sino **qué datos descartamos sin romper el cálculo**.

Mediciones disponibles en `docs/deployment.md`:

| Dato | Valor medido |
|---|---|
| ZIP portable Windows x64 (Córdoba) | 310,6 MiB |
| Archivos generados por OSRM (Córdoba) | 382,5 MiB |
| RAM residente de `osrm-routed` | 292,8 MiB |
| p95 de 20 consultas OSRM | 3,2 ms |
| Índice Photon del candidato provincial | 2,0 MiB en disco / 1,2 MiB en el ZIP |
| Índice Photon nacional prearmado | ~4,07 GB comprimido |

Conclusión: **el salto de tamaño no lo provoca el enrutador, lo provoca el índice de geocodificación y la cobertura de la red vial**. Cambiar de OSRM a GraphHopper no reduce nada por sí solo.

## 2. Diagnóstico: qué pesa de verdad

| Componente | Impacto en el tamaño | Palanca real |
|---|---|---|
| Índice de Photon nacional | ~4,07 GB comprimido | No embarcarlo. Usar un archivo `text;lat;lon` derivado de GeoRef. |
| Grafo de OSRM | Crece con los km de vías incluidas | Podar el PBF y mantener un solo perfil motorizado. |
| JRE portable | Costo fijo del bundle offline | No incluirlo en despliegue de servidor; en bundle, evaluar `jlink` solo con test completo. |
| CH/LM de GraphHopper | Datos de preparación por perfil | No activar preparación extra sin evidencia de que hace falta. |
| Caché | **Cero bytes en disco** | Ahorra HTTP y tiempo, no tamaño. |

## 3. Decisión de arquitectura (sin cambios en el core)

El núcleo sigue dependiendo solo de puertos: `Geocoder` y `Router`. Los adaptadores (`PhotonGeocoder`, `FileGeocoder`, `OsrmRouteCalculator`) y el runtime (nativo o Docker) son detalles de infraestructura. Cualquier optimización debe poder probarse sin tocar el cálculo ni las reglas de emisiones. La única excepción prevista es la columna nueva `origen_fuente`, necesaria para saber si cada ubicación salió de la tabla, del respaldo externo o no se encontró; las columnas existentes no cambian de nombre ni de orden relativo.

Docker se usa para **reproducir y medir**, no para achicar. Los datos van en volúmenes (`data/maps/...`), nunca dentro de la imagen. El modo nativo debe seguir funcionando con los mismos `baseUrl`.

## 4. Cómo reducir el tamaño, en orden de impacto

### 4.1 Tabla de ubicaciones: reemplazo del índice nacional de Photon (palanca grande)

**Decisión:** los orígenes se guardan en un **archivo de texto**, no en una base de datos.

**Por qué texto y no SQLite/PostgreSQL:** el proyecto hoy no tiene base de datos; agregarla implicaría dependencia, esquema, migraciones y una nueva superficie de errores para unas pocas centenas de filas. `FileGeocoder` ya lee `texto;lat;lon` y lo carga en un `Map` en memoria, así que leer la tabla no requiere código nuevo. El archivo se revisa en git como cualquier diff y se regenera sin migraciones.

**Por qué `.txt` y no `.csv`:** `.gitignore` excluye `*.csv` salvo `samples/**` y `src/test/resources/**`. La tabla debe quedar versionada, así que vive en `config/origenes.txt` (UTF-8, sin BOM; `FileGeocoder` ya tolera BOM). `data/maps/` tampoco sirve: está ignorado y es para datos generados pesados.

#### 4.1.0 Glosario de la clave de ubicación

Esta es la definición oficial de los cuatro campos. Cualquier código, archivo o conversación que use esta clave se rige por aquí.

| Campo | Significado | Ejemplo AR | Ejemplo UY |
|---|---|---|---|
| `nombre` | Nombre canónico del barrio o de la localidad. Un alias se guarda como otra fila con las mismas coordenadas. | `Nueva Córdoba` | `Punta Carretas` |
| `localidad` | Ciudad que contiene al barrio. Se deja vacío cuando `nombre` ya es una localidad. | `Córdoba` | `Montevideo` |
| `region` | División administrativa de primer nivel. **No significa "provincia"**: es provincia en Argentina, departamento en Uruguay, estado en Brasil, región en España, o el equivalente local. Se deja vacío si el país no tiene esa división. | `Córdoba` | `Montevideo` |
| `pais` | Código ISO 3166-1 alpha-2, en mayúsculas. Nunca el nombre del país en texto libre. | `AR` | `UY` |

Forma de leer la clave: se ordena de lo más chico a lo más grande (`nombre` → `localidad` → `region` → `pais`). `region` no es la ciudad y no es el país; es el primer nivel administrativo entre ambos.

Cuando se implemente, esta misma tabla se copia como Javadoc de `OriginRequest` y del método que arma la clave. Si cambia el significado de un campo, se cambia primero aquí y después en el código.

#### 4.1.1 Formato del archivo

Tres campos separados por `;`, sin comillas:

```
# texto;lat;lon  — las líneas que empiezan con # se ignoran
Córdoba,,Córdoba,AR;-31.4201;-64.1888
Nueva Córdoba,Córdoba,Córdoba,AR;-31.4284;-64.1865
nva cba,Córdoba,Córdoba,AR;-31.4284;-64.1865
Guemes,Córdoba,Córdoba,AR;-31.4201;-64.1888
Güemes,Córdoba,Córdoba,AR;-31.4201;-64.1888
Río Tercero,,Córdoba,AR;-32.1408;-64.1065
Resistencia,,Chaco,AR;-27.4501;-58.9866
Montevideo,,Montevideo,UY;-34.9011;-56.1645
```

- El primer campo es **la clave ya armada**, no un nombre suelto: `nombre,localidad,region,pais`. El separador del archivo es `;`; las cuatro partes de la clave van separadas por `,`.
- `nombre`: localidad o barrio en su forma canónica.
- `localidad`: ciudad contenedora cuando `nombre` es un barrio; se deja vacío cuando `nombre` ya es una localidad (por eso aparecen dos comas seguidas).
- `region`: división administrativa de primer nivel con el nombre que use cada país: provincia, estado, departamento, región, etc. No se llama "provincia" en el código.
- `pais`: código ISO 3166-1 de dos letras (`AR`, `UY`, `ES`). Evita variantes de escritura del nombre del país.
- Esta clave sirve para otro país sin cambiar el formato: `Montevideo,,Montevideo,UY` es una localidad y `Punta Carretas,Montevideo,Montevideo,UY` sería un barrio.
- Las coordenadas de barrio del ejemplo son ilustrativas. Al generar el archivo se toman del índice provincial que ya existe y se validan contra el centroide de la localidad; **no se inventan puntos**.
- Cada variante de nombre es una fila propia con las mismas coordenadas. No hay columna de alias: el alias *es* otra fila.
- `FileGeocoder` descarta líneas con un número distinto de tres campos y coordenadas fuera de rango, así que los comentarios con `#` son seguros.
- La etiqueta que aparece en el informe es el texto de la fila encontrada; por eso un alias se muestra con la forma que escribió el encuestado.
- Si un nombre contiene `,` o `;`, se reemplaza por un espacio antes de escribir la fila.

**Configuración de producción:**

```properties
geocoder.mode=FILE
geocoder.file=./config/origenes.txt
geocoder.fallback.enabled=false
```

`photon.baseUrl` se mantiene y se reutiliza solo si el respaldo se activa. No se agrega una segunda URL.

#### 4.1.2 DTO de entrada (`OriginRequest`) — provisional

Es lo que se extrae de cada fila de la encuesta. **No es permanente**: si aparece un tercer formulario se agregan campos y un mapeo, sin cambiar la forma de construir la clave.

```java
public record OriginRequest(
    String paisCiudadExterior,  // "Ciudad, País"
    String pais,                // ISO 3166-1 alpha-2, se deduce o se informa
    String region,              // división de primer nivel: provincia, estado, departamento...
    String esCapital,           // "SI" / "NO" / vacío
    String localidad,           // "Ciudad/Localidad?"
    String barrio,
    String esExterior           // "SI" / "NO" / null; solo en la encuesta 1
) {}
```

Mapeo de columnas según el formulario:

| Campo del DTO | Encuesta 1 (46 filas) | Encuesta 2 (281 filas) |
|---|---|---|
| `paisCiudadExterior` | `Ciudad, País` | `Ciudad, País` |
| `pais` | `AR` si no hay exterior; si el país es otro, su código ISO | igual |
| `region` | `¿De dónde nos visitas hoy?` | `Provincia` |
| `esCapital` | `¿Capital?` | `¿Capital?` |
| `localidad` | `Ciudad/Localidad?` | `Ciudad/Localidad?` |
| `barrio` | `¿De qué barrio nos visitas?` | `Barrio` |
| `esExterior` | `¿Nos visitas del exterior del país?` | no existe → `null` |

Ejemplos reales ya normalizados a este DTO:

```json
{"paisCiudadExterior":"","pais":"AR","region":"Cordoba","esCapital":"SI","localidad":null,"barrio":"nva cba","esExterior":"NO"}
{"paisCiudadExterior":"","pais":"AR","region":"Cordoba","esCapital":"NO","localidad":"Río Tercero","barrio":null,"esExterior":"NO"}
{"paisCiudadExterior":"","pais":"AR","region":"Chaco","esCapital":null,"localidad":"Resistencia","barrio":null,"esExterior":"NO"}
```

Salida del normalizador, que es lo que se le pasa al geocodificador como texto:

```json
{"origen_tipo":"CAPITAL_BARRIO","query":"Nueva Córdoba,Córdoba,Córdoba,AR","calidad":"OK","origen_fuente":"FILE"}
```

Valores de `origen_tipo`: `CAPITAL_BARRIO`, `LOCALIDAD`, `EXTERIOR`, `SIN_UBICACION`. Valores de `calidad`: `OK`, `INFERIDO`, `AMBIGUO`, `SIN_DATOS`. `origen_fuente`: `FILE`, `PHOTON_EXTERNO`, `SIN_UBICACION`.

#### 4.1.3 Cómo se arma la clave

1. Normalizar cada texto con `TextNormalizer.normalize` (recorta, baja a minúsculas, quita acentos, colapsa espacios). La comparación final la hace `FileGeocoder` con esa misma función.
2. Reemplazar equivalencias conocidas antes de armar la clave: `nva cba` → `Nueva Córdoba`, `Guemes` → `Güemes`, `Alta gracia` → `Alta Gracia`, `Villa maria` → `Villa María`, `Cordoba` → `Córdoba`, `BS as` → `Buenos Aires`. La lista completa sale de `docs/samples/real/estandarizacion-ubicacion-encuestas.md`, sección 4.
3. Armar `nombre,localidad,region,pais` en ese orden. Si `nombre` es una localidad, `localidad` queda vacío. Si es un barrio, `localidad` es la ciudad que lo contiene y `region` es la división de primer nivel de esa ciudad.
4. La ciudad sede del evento, su `region` y su `pais` se leen de la configuración (`event.city`, `event.region`, `event.country`), no de constantes en el código. Hoy se cargan con `Córdoba`, `Córdoba` y `AR`. Estas tres claves se agregan a `PropertiesConfigLoader`, `ConfigValidator` y `config/application.example.properties`. Así el mismo normalizador sirve para otro país cambiando configuración y tabla.

Reglas por caso, en este orden:

| Caso | Resultado |
|---|---|
| `esExterior=SI`, o `paisCiudadExterior` completo con `region` vacía | `EXTERIOR` con el código ISO correspondiente. Si el valor está en la lista de argentinos cargados por error (`Cordoba`, `Rosario`, `Villa Mercedes San Luis`, `Río cuarto`), se reclasifica como `LOCALIDAD` con `pais=AR` y región inferida, `calidad=INFERIDO`. Si no, no hay fila en la tabla: `SIN_UBICACION` salvo respaldo activo. |
| `esCapital=SI` y hay barrio | `barrio,event.city,event.region,event.country` |
| `esCapital=SI` sin barrio | `event.city,,event.region,event.country` |
| `esCapital=NO` y hay localidad | `localidad,,region,pais` |
| `localidad` = `Capital` o `Capital federal` | Regla de Argentina: si `region` es Córdoba → Córdoba capital; si es Buenos Aires → CABA; si no hay región → `AMBIGUO`, sin cálculo. En otro país la regla se define en la tabla, no en el código. |
| Solo `region`, o ningún dato | `SIN_UBICACION`, sin cálculo. |

Nunca se sustituye un lugar desconocido por una coordenada inventada.

#### 4.1.4 Respaldo externo (opcional)

- `geocoder.fallback.enabled=false` es el valor por defecto del paquete offline. Con `true`, un texto que no esté en la tabla se consulta con el `PhotonGeocoder` existente usando `photon.baseUrl`. La clave se agrega en `PropertiesConfigLoader`, `ConfigValidator` y `config/application.example.properties`; `FileGeocoder` no cambia.
- Photon **no se instala ni se distribuye** con la aplicación: el servidor debe tener el servicio andando. Si no responde, la fila queda `SIN_UBICACION`; no se detiene el lote por esto.
- El resultado del respaldo se marca `origen_fuente=PHOTON_EXTERNO` en el informe.
- El destino del evento no usa este mecanismo: se pasa una vez como `--destination "-31.4201,-64.1888"` o con `destination.lat`/`destination.lon`. Es la única dirección exacta y no necesita índice en el paquete.

#### 4.1.5 Cómo se genera y se mantiene la tabla

1. **Localidades:** consulta única a GeoRef `/localidades` por provincia (`https://apis.datos.gob.ar/georef/api/v2.0/localidades?provincia=14&max=5000` es el ejemplo ya usado para Córdoba). Se guarda el centroide oficial y su ID de GeoRef en un archivo de trabajo fuera del repo. La provincia de GeoRef pasa a `region` y el país se fija como `AR`. Para otro país se usa su fuente oficial y su código ISO; el formato del archivo no cambia.
2. **Barrios de Córdoba capital:** son el 55-60 % de las respuestas, así que se listan todos los valores distintos que aparecen en los dos Excel y se les asigna un punto del índice provincial actual. Se revisan a mano los casos marcados en la sección 4 del documento de estandarización.
3. **Alias y casos raros:** se incorporan los siete alias aceptados y los 59 centroides de respaldo de `docs/stage-0-localidades.md`, más las equivalencias de tildes y typos de la sección 4.
4. **Escritura:** se genera `config/origenes.txt` con una fila por nombre y se ordena por `pais`, `region`, `localidad` y `nombre` para que el diff sea legible.
5. **Caducidad:** el archivo no tiene fecha de vencimiento. Se regenera cuando cambia una encuesta o cuando GeoRef publica una versión nueva; el cambio queda registrado en el `## Log` de este plan.
6. **Responsable:** quien implemente la tabla es responsable de que cada nombre del corpus tenga fila o esté marcado como `SIN_UBICACION`; no se agrega una fila "parecida" para tapar un miss.

#### 4.1.6 Pruebas de aceptación de esta parte

- `nva cba` con `region=Córdoba`, `pais=AR` y `esCapital=SI` resuelve el mismo punto que `Nueva Córdoba,Córdoba,Córdoba,AR`.
- `Guemes` y `Güemes` resuelven el mismo punto.
- `Alta gracia` y `Alta Gracia` resuelven el mismo punto.
- `Río Tercero` con `esCapital=NO` arma `Río Tercero,,Córdoba,AR`.
- `Resistencia` con `region=Chaco` arma `Resistencia,,Chaco,AR`.
- Una fila con `pais=UY` arma una clave terminada en `,UY` y no usa reglas de Argentina.
- `Capital federal` sin `region` queda `AMBIGUO` y no produce fila calculada.
- Un barrio ausente de la tabla queda `SIN_UBICACION` con el respaldo apagado, y `PHOTON_EXTERNO` con el respaldo encendido.
- El destino por coordenadas no consulta ningún geocodificador.
- `mvn verify` verde con los tests nuevos.

### 4.2 Podar el PBF conservando los tags de ruteo

- Partir del filtro seguro con osmium:

  ```bash
  osmium tags-filter -t -o argentina-routing.osm.pbf \
    argentina-latest.osm.pbf nw/highway r/type=restriction
  ```

- `-t/--remove-tags` solo quita tags a los objetos incluidos **por referencia**; las vías que coinciden conservan `maxspeed`, `access`, `oneway`, `surface` y `ref`. Quitar esos tags de las vías coincidentes degradaría el ruteo.
- Medir primero ese resultado. Solo después evaluar una lista más estrecha de clases de `highway` y comparar la tasa de `ROUTE_NOT_FOUND` contra la línea base. Si una clase eliminada aumenta los fallos, se conserva.
- Registrar en `data/maps/VERSION.txt`: fecha del PBF, expresión exacta del filtro y tamaños antes/después.
- **Tradeoff:** menos vías = menos grafo, pero más riesgo en zonas rurales. La decisión la fija el corpus, no la corazonada.

### 4.3 Un solo perfil motorizado

- Mantener `car.lua` para AUTO, MOTO y COLECTIVO. PIE/BICI ya se omiten con `SKIPPED_NON_MOTORIZED`, así que no hay perfiles `foot` ni `bike`.
- Elevación desactivada y encoded values mínimos.
- Turn restrictions solo si el corpus muestra que su ausencia cambia rutas de forma relevante.
- **Tradeoff:** MOTO y COLECTIVO comparten red vial con AUTO, como hoy. Es una limitación documentada, no un error nuevo.

### 4.4 Motor: OSRM como línea base, GraphHopper como spike

- Medir OSRM nacional sobre el PBF podado: tamaño de `.osrm.*`, tiempo de preproceso, RAM pico y residente, primera respuesta y p95.
- Solo si el resultado es inaceptable, correr GraphHopper sobre **el mismo PBF**, con un perfil `car`, `graph.location` en volumen, elevación off y CH desactivado al principio. CH/LM AGREGA tiempo, RAM y disco por perfil.
- Adoptar GraphHopper únicamente si gana en huella y RAM **sin** empeorar `ROUTE_NOT_FOUND` ni la tolerancia de ±10 %.
- **Afectación real si se adopta:** cambia la URL de ruteo, el config de importación (`config.yml`), el volumen de datos y el ajuste de memoria (`-Xmx`, `graph.dataaccess.default_type`, que además depende de la versión). No cambian el core, el caché, el informe ni las emisiones. Es un cambio de adaptador y de operación.

### 4.5 Contenedores

- Materializar `deploy/docker/docker-compose.maps.yml` y `.env.maps.example`; imágenes con versión fijada, puertos en localhost/red privada, healthchecks y datos en volúmenes.
- Repetir el smoke con `services.mode=EXTERNAL` y `osrm.baseUrl` / `photon.baseUrl` apuntando a Docker, y comparar con el modo nativo.
- Esto cierra el issue #7 y hace repetible la medición; **no reduce bytes**.

## 5. Caché: ¿hace falta?

### 5.1 Qué hay hoy

- `CachingRouter`: LRU sincronizada, clave `lat,lon origen > lat,lon destino` con 7 decimales, `route.cache.enabled=true`, `route.cache.maxEntries=10000`.
- Caché de geocodificación por texto normalizado + bias, `geo.cache.enabled=true`, `geo.cache.maxEntries=10000`.
- Ambas son **en memoria y por proceso**; se pierden al terminar la corrida.

### 5.2 Veredicto

- **Sí hace falta la caché actual:** en corridas de 20k-50k filas con pocos orígenes repetidos evita miles de llamadas HTTP. Es barata, acotada y ya está implementada.
- **No reduce el tamaño del mapa.** No confundir "menos llamadas" con "menos archivo".
- **No hace falta caché persistente ni DB en este alcance.** Agregar base de datos, `mapVersion` e invalidación multiplica estados posibles y no achica el paquete. Si más adelante se persiste, la clave debe incluir versión del mapa y modo de geocoder, y la invalidación debe atarse a `data/maps/VERSION.txt`; recién ahí `mapVersion` tiene sentido.
- **Mejora mínima recomendada:** contar hits/misses por corrida y exponerlos en el resumen o log. Es un cambio chico, con test, y permite saber si el caché está aportando. No tocar la clave existente ni agregar UUID.

### 5.3 Pruebas para el caché

- Un test que demuestre que un segundo `route` con el mismo par no llama al delegate.
- Un test que demuestre que distinto destino sí genera otra entrada (la clave incluye ambos extremos).
- Un test de expulsión LRU al superar `maxEntries`.
- Un test de contadores de hits/misses si se agregan métricas.

## 6. Secuencia de trabajo y criterios de aceptación

1. **Línea base nacional.** Descargar PBF argentino, preprocesar con OSRM y medir disco/RAM/latencia. Criterio: tabla de métricas registrada en `docs/deployment.md`.
2. **Poda del PBF.** Aplicar el filtro de 4.2 y medir de nuevo. Criterio: tamaño reducido sin aumento de `ROUTE_NOT_FOUND` en el corpus.
3. **Tabla de orígenes y normalizador.** Generar `config/origenes.txt` según 4.1.5; implementar `OriginRequest`, las equivalencias y las reglas de 4.1.2-4.1.3; dejar el respaldo externo apagado por defecto según 4.1.4; agregar `origen_fuente` a los dos escritores de informe. Criterio: los casos de 4.1.6 pasan, las 46 + 281 filas reales se resolvieron o quedaron marcadas `SIN_UBICACION`/`AMBIGUO` con motivo, y el índice nacional de Photon no está en el paquete.
4. **Docker y #7.** Compose desde el Anexo C del plan original, smoke y comparación nativo vs Docker. Criterio: mismo informe en ambos modos, métricas documentadas, issue #7 cerrado.
5. **Métricas de caché.** Contadores y tests. Criterio: `mvn verify` verde y resumen con hits/misses.
6. **Spike opcional de GraphHopper.** Solo con autorización explícita. Criterio: tabla comparativa; si no gana, se documenta el descarte y se sigue con OSRM.

Corpus de validación: 515 localidades de `docs/stage-0-localidades.md`, las 46 filas de `Copia de Encuesta Movilidad.xlsx`, las 281 filas de `Copia de Encuesta Movilidad_ Congreso Nacional de Alimentos, Salud y Ambiente_.xlsx` y al menos una capital y una localidad del interior por provincia. Para cada origen: normalizar, resolver con la tabla, enrutar al destino fijo y registrar distancia, estado, motivo, `origen_fuente` y hit de caché. Tolerancia propuesta: ±10 % contra muestra de referencia.

## 7. Decisiones

**Resueltas en este plan:**

1. Geocoder de producción: tabla `FILE` en `config/origenes.txt`, con clave neutra `nombre,localidad,region,pais`. El índice nacional de Photon queda fuera del paquete. Photon solo existe como respaldo externo opcional. Motivo: las encuestas reales no traen direcciones, solo barrio o localidad, y la clave no debe depender de que el país tenga provincias.
2. Formato: archivo de texto, no base de datos. Motivo: no hay DB en el proyecto, la tabla es chica y `FileGeocoder` ya la lee.
3. Trazabilidad: se agrega la columna `origen_fuente` al informe. Motivo: `docs/deployment.md` ya promete indicar cuando se usa un punto menos preciso, y hoy no hay forma de verlo.

**Abiertas:**

1. ¿Cuál es el máximo aceptable de disco y RAM residente para Argentina completa?
2. ¿Se autoriza el spike de GraphHopper, o seguimos con OSRM hasta terminar las palancas 4.1-4.3?
3. ¿Qué clases de `highway` se permiten podar si el corpus lo respalda?

## 8. Relación con otros documentos

- `PLAN-IMPLEMENTACION.md`: plan general del Incremento 1. Este archivo no lo modifica.
- `docs/pendientes.md`: inventario de issues; #6, #7 y el paraguas #14 siguen abiertos y son parte de este trabajo.
- `docs/deployment.md`: mediciones de la línea base.
- `docs/stage-0-localidades.md`: corpus de localidades, alias y centroides.
- `docs/samples/real/estandarizacion-ubicacion-encuestas.md`: campos reales de las dos encuestas, patrones de resolución, equivalencias y casos ambiguos.
- `config/origenes.txt`: tabla a crear; no existe todavía. `.gitignore` excluye `*.csv`, por eso la extensión es `.txt`.
