# Inventario de pendientes

Este archivo es el lugar único para consultar qué falta, por qué está pendiente y cómo cerrarlo. El detalle de decisiones por etapa sigue en cada documento de etapa.

Fecha: 2026-11-26. Rama: `main`. Estado verificado con `gh issue list --state all`: **#3, #4, #5 y #9 CLOSED**; **#6, #7 y #14 OPEN**. El plan general sigue siendo `PLAN-IMPLEMENTACION.md`; el trabajo específico de cobertura nacional con mínima huella está en [plan-mapas-nacionales.md](plan-mapas-nacionales.md), agrupado en el issue paraguas [#14](https://github.com/Mudo0/calculadora-zon/issues/14).

**Estado de Stage 3:** sigue sin marcarse porque faltan #6 y #7. El smoke real (#3) ya se ejecutó y se mergeó en la PR #13, así que ya no bloquea. En esta actualización no se ejecutaron tests ni se modificó código.

## Resumen

| Ítem | Estado | Próximo paso |
|---|---|---|
| [#7] OSRM nativo vs Docker y PC limpia | OPEN | Materializar el compose del Anexo C, medir y documentar; repetir el smoke con endpoints Docker. |
| [#6] Alias y respaldos GeoRef en 515 localidades | OPEN | Extender el geocoder `FILE` a nivel nacional y verificar homónimos. |
| [#14] Argentina completa con mínima huella | OPEN | Agrupa poda del PBF, geocoder, caché, Docker y decisión de motor; detalle en el plan de mapas nacionales. |
| Podar el PBF nacional y medir huella | #14 | Aplicar el filtro de la sección 4.2 del plan de mapas nacionales y registrar tamaños. |
| Decidir geocoder, límite de huella y spike de GraphHopper | #14 | Confirmar antes de importar mapa nacional o cambiar de motor. |
| [#3], [#4], [#5], [#9] | CLOSED | Conservar como histórico; no requieren acción. |

## Abiertos

### P0 — Argentina completa con mínima huella de mapas — [#14](https://github.com/Mudo0/calculadora-zon/issues/14)

**Qué falta.** Ejecutar el plan de [mapas nacionales](plan-mapas-nacionales.md): medir la línea base OSRM sobre PBF nacional, podar vías conservando tags de ruteo, pasar el geocoder a `FILE`/GeoRef, repetir el smoke en Docker y nativo, agregar métricas de caché y decidir si el spike de GraphHopper se autoriza.

**Por qué.** Es el issue paraguas del problema de tamaño. El índice Photon nacional (~4,07 GB) y la cobertura vial, no el motor, explican el crecimiento. La caché actual ahorra tiempo, no bytes; no se agregará DB ni `mapVersion` en este alcance.

**Cómo hacerlo.** Seguir la secuencia de 6 pasos del plan; usa #6 para alias/centroides y #7 para la comparación Docker. Cerrar cada paso con evidencia en `docs/deployment.md` y el corpus del plan.

**Cierre:** huella final (disco y RAM) registrada, decisión de motor documentada, `mvn verify` verde y #6/#7 resueltos.

### P3 — Comparación OSRM nativo contra Docker y chequeo en PC limpia — [#7](https://github.com/Mudo0/calculadora-zon/issues/7)

**Qué falta.** Materializar `deploy/docker/docker-compose.maps.yml` y `.env.maps.example` desde el Anexo C del plan, levantar OSRM y Photon con volúmenes para los datos, medir las mismas rutas que en nativo y repetir el smoke en una PC limpia.

**Por qué.** La comparación se difirió en Stage 0 por falta de entorno de servidor candidato. Hoy `deploy/docker/` no existe, aunque el compose ya está descrito. Con el objetivo de Argentina completa, además, hay que medir tamaño en disco, RAM residente, arranque y latencia sobre el PBF podado, no solo sobre el extracto de Córdoba.

**Cómo hacerlo.** Usar los archivos del Anexo C con imágenes de versión fijada; montar PBF, grafo generado (`graph-cache`/`.osrm.*`) e índice de geocodificación como volúmenes, nunca dentro de la imagen. Repetir el smoke de `RealMapsSmokeTest` apuntando a `osrm.baseUrl` y `photon.baseUrl` del contenedor, y comparar contra los servicios nativos del ZIP portable. Registrar la comparativa en `docs/docker-maps.md` y `docs/deployment.md`.

**Cierre:** comparación documentada con números (disco, RAM, arranque, p95) y mismo resultado de reporte en Docker y nativo. Si se descarta Docker, dejar la decisión y su motivo por escrito; el plan mantiene el modo nativo como alternativa válida.

### P3 — Integración de alias y respaldos GeoRef — [#6](https://github.com/Mudo0/calculadora-zon/issues/6)

**Qué falta.** Integrar los siete alias aceptados con su departamento y los 59 centroides de GeoRef como respaldo, repetir las 515 consultas de localidades y extender la tabla a todo el país.

**Por qué.** El usuario lo difirió después del Stage 0. Con el plan de mapas nacionales pasa a ser además la vía para evitar el índice nacional de Photon (~4,07 GB comprimidos frente a 1,2 MiB del índice de Córdoba). Photon queda como modo opcional para texto libre.

**Cómo hacerlo.** Tomar `docs/stage-0-localidades.md` como fuente y alimentar el geocoder `FILE` (`text;lat;lon`) con localidades y centroides departamentales de Argentina, conservando el ID de GeoRef. Resolver alias normalizados con departamento y usar el centroide como respaldo cuando no haya coincidencia; marcar casos ambiguos o compuestos en vez de inventar una coordenada. Verificar las 515 localidades más al menos una capital y una localidad del interior por provincia (corpus del plan de mapas nacionales).

**Cierre:** cada nombre y departamento resuelve el origen esperado, los casos ambiguos quedan marcados y la huella del geocoder queda registrada.

### Podar el PBF nacional y medir la huella real (sección 4.2 del plan de mapas nacionales)

**Qué falta.** Generar el PBF de ruteo con el filtro documentado, registrar tamaños y medir no-route rate sobre el corpus nacional antes de aceptar una cobertura más estrecha de vías.

**Por qué.** El peso lo define la cobertura y el índice de geocodificación, no el motor. El filtro `osmium tags-filter -t ... nw/highway r/type=restriction` conserva los tags de las vías coincidentes y solo limpia los objetos incluidos por referencia; quitar `maxspeed`, `access`, `oneway` o `surface` de esas vías degradaría el ruteo.

**Cómo hacerlo.** Seguir la sección 4.2 del plan de mapas nacionales: primero el filtro seguro y medir; recién después probar una lista más estrecha de clases de `highway` y comparar `ROUTE_NOT_FOUND` contra la línea base. Guardar el tamaño del PBF de entrada, el filtrado y la fecha de datos en `data/maps/VERSION.txt` y `docs/deployment.md`.

**Cierre:** tamaño medido, filter expression registrada y decisión sobre las clases de vías documentada con el corpus del plan de mapas nacionales.

### Decidir geocoder, límite de huella y motor (sección 7 del plan de mapas nacionales)

**Qué falta.** Confirmar tres decisiones antes de importar el mapa nacional: (1) `FILE`/GeoRef como producción o Photon nacional, (2) máximo aceptado de disco y RAM residente para Argentina completa, y (3) autorización para el spike de GraphHopper.

**Por qué.** OSRM es la línea base medida; GraphHopper solo se adopta si gana en huella y RAM sin aumentar el no-route rate ni romper la tolerancia de ±10 %. Cambiar de motor no reduce el mapa por sí solo y modifica config, volúmenes y el adaptador infractor, no el puerto `Router` ni el core.

**Cómo hacerlo.** Ejecutar primero el spike de la sección 4.4 del plan de mapas nacionales sobre el mismo PBF podado, con un solo perfil `car`, elevación desactivada y CH apagado inicialmente. Registrar los resultados en `docs/deployment.md` junto a la línea base OSRM.

**Cierre:** decisiones abiertas resueltas y registradas en el plan de mapas nacionales; si se autoriza el spike, comparativa publicada antes de tocar el adaptador de producción.

## Cerrados (histórico)

- **[#3] Smoke con servicios reales.** CLOSED el 2026-11-25; mergeado en la PR #13 (commit `48b05ac`). Ejecutado contra servicios nativos del ZIP portable: smoke parametrizado y CLI sobre Córdoba, fallback por fila con `ROUTER_ERROR` y salida `2` con health-check activo. Detalle en [stage-3.md](stage-3.md). La variante Docker queda en #7.
- **[#4] Hardening del cliente HTTP.** CLOSED el 2026-11-25; detalle en `odd/tasks/stage-3-real-maps.md`.
- **[#5] CVE de `jackson-databind` 2.21.5.** CLOSED el 2026-11-25; verificado y descartado por no aplicar las vías de explotación. Evidencia en [jackson-cve-verificacion.md](jackson-cve-verificacion.md).
- **[#9] `distance_straight_km` en modo `BOTH`.** CLOSED el 2026-11-25; cubierto con prueba CSV. Detalle en [stage-3.md](stage-3.md).

## Entrega y checklist

Los ítems abiertos se cierran con evidencia en el documento correspondiente; #6 y #7 además requieren el issue en GitHub cerrado. El checkbox de Stage 3 de `PLAN-IMPLEMENTACION.md` se marca únicamente cuando estén resueltos #6 y #7. La cobertura nacional se considera lista cuando existan la comparativa de motores, el corpus del plan de mapas nacionales y la huella final documentada.

[Índice de documentación](README.md) · [Stage 3](stage-3.md) · [Registro de tareas](../odd/tasks/stage-3-real-maps.md) · [Plan](../PLAN-IMPLEMENTACION.md)
