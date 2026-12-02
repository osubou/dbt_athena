# Analytics_athena

Proyecto de analítica de reservas aéreas con [dbt](https://www.getdbt.com/) y Amazon Athena. Convierte los datos curados de reservas en modelos analíticos que ayudan a entender la evolución de las tarifas, el rendimiento de las rutas y la actividad de los pasajeros.

## Objetivo funcional y de negocio

El proyecto ofrece una base analítica común para responder preguntas como:

- ¿Cómo evolucionan mes a mes los importes de las reservas por aerolínea?
- ¿Qué rutas concentran más reservas, pasajeros e importes?
- ¿Cuál es la tarifa media de cada ruta y en qué rango se encuentra?
- ¿Qué pasajeros acumulan más reservas y gasto registrado?
- ¿Qué reservas han cambiado desde la última actualización procesada?

El resultado está pensado para consultas analíticas y consumo desde herramientas de BI o SQL. No es un sistema de reservas ni reemplaza a las fuentes operacionales. En particular, el campo denominado «ingresos» en los marts es la suma de `fare_usd` de las reservas incluidas; no debe interpretarse como ingreso contable reconocido sin una definición financiera adicional.

## Modelos y significado de sus datos

| Modelo | Granularidad | Uso funcional y medidas |
| --- | --- | --- |
| `stg_reservas` | Una fila por `id_reserva` (la versión más recientemente actualizada). | Vista normalizada de reservas curadas. Expone origen, destino, aerolínea, fecha, estado, tarifa local, moneda y tarifa en USD. Mantiene todos los estados. |
| `mart_ingresos_aerolinea` | Mes de reserva y aerolínea. | Suma de tarifas en USD, número de reservas (`total_vuelos`) y tarifa media. Permite comparar tendencias mensuales y aerolíneas. |
| `mart_analisis_rutas` | Ruta dirigida `origen-destino`. | Número de reservas, pasajeros distintos, suma de tarifas y tarifa media; clasifica la tarifa media en una categoría. |
| `mart_top_pasajeros` | Pasajero. | Número de reservas, gasto total registrado y gasto medio. Es una agregación; el consumidor puede ordenar por estas medidas y aplicar un límite para mostrar un top. |
| `mart_reservas_incrementales` | Una fila por reserva. | Estado consolidado actual, actualizado de forma incremental; el `merge` reemplaza la fila de la reserva y no conserva versiones históricas de sus cambios. |

Los cuatro marts se materializan como tablas Iceberg en Athena; `stg_reservas` es una vista. En el modelo de aerolíneas, `total_vuelos` cuenta reservas, no segmentos ni vuelos operados.

## Reglas y supuestos de negocio

- Los marts de ingresos, rutas y pasajeros consideran únicamente reservas con estado `CONFIRMED` o `MODIFIED`. `stg_reservas` conserva también otros estados.
- Las tarifas analíticas se expresan en USD usando `fare_usd` de la fuente curada. `precio_local` y `moneda` se conservan en staging, pero no se convierten dentro de estos marts.
- La categoría de tarifa se calcula sobre la tarifa media de la ruta: **Económico** si es menor que 500 USD, **Estándar** entre 500 y 1.000 USD inclusive y **Premium** si supera 1.000 USD.
- La ruta es direccional: `MAD-LHR` y `LHR-MAD` son grupos distintos.
- El catálogo de aerolíneas es una semilla mantenida en `seeds/aerolineas.csv`. Si no hay correspondencia, el nombre se informa como `Desconocida` y `es_low_cost` toma `false`; ese valor por defecto no confirma que la aerolínea no sea de bajo coste.
- La actualización incremental selecciona filas cuya `fecha_actualizacion` es estrictamente mayor que la marca máxima ya cargada. Una actualización tardía o con la misma marca temporal máxima puede requerir una decisión operativa específica.

Estas reglas describen la lógica SQL actual; conviene validarlas con negocio antes de usar las cifras como indicadores financieros oficiales.

## Requisitos

- Python 3.11 (la versión usada por el flujo de CI).
- Acceso a AWS mediante un perfil local o credenciales de entorno con permisos para Athena, Glue y las ubicaciones S3 de datos y resultados.
- Una base de datos de Athena/Glue Catalog con las tablas de origen descritas en [`models/staging/sources.yml`](models/staging/sources.yml).
- Un bucket S3 propio para los datos generados y los resultados de Athena. Los valores del flujo CI son de ejemplo y deben sustituirse.

## Inicio rápido

Desde la raíz del repositorio, instala el adaptador, configura las credenciales de AWS y crea el perfil de dbt según la [guía de setup y runbook](docs/setup_and_runbook.md). Después ejecuta:

```powershell
python -m pip install dbt-athena-community
dbt deps
dbt debug
dbt build
```

`dbt build` carga las semillas y ejecuta modelos y pruebas seleccionados. Para ejecutar solo modelos, asegúrate de cargar antes la semilla que usa el mart de aerolíneas:

```powershell
dbt seed
dbt run
dbt test
```

## Componentes del proyecto

| Área | Contenido |
| --- | --- |
| `models/staging/` | Lectura de fuentes y vista deduplicada `stg_reservas`. |
| `models/marts/` | Ingresos mensuales por aerolínea, análisis de rutas, top de pasajeros y estado incremental consolidado de reservas. Los marts se configuran como tablas Iceberg en Athena. |
| `seeds/aerolineas.csv` | Catálogo de aerolíneas usado por `mart_ingresos_aerolinea`. |
| `macros/` | Macro para clasificar el precio medio como Económico, Estándar o Premium. |
| `tests/` y archivos `schema.yml` | Pruebas de calidad y reconciliación de ingresos. |
| `.github/workflows/dbt_ci.yml` | Flujo de CI que ejecuta `dbt debug` y `dbt build` al abrir pull requests o publicar cambios en `main`. |

## Orígenes, flujo y calidad de datos

El proyecto espera que AWS Glue Catalog exponga:

- `awsdatacatalog.viajes_raw.reservas`: origen crudo, descrito como CSV.
- `awsdatacatalog.viajes_curated.reservas`: datos curados (Parquet), incluyendo los campos usados por los modelos, como `booking_id`, `booking_date`, `traveler_id`, `fare_amount`, `fare_usd`, `status`, `updated_at`, `anio` y `mes`.

El flujo lógico es:

1. Un proceso externo publica las reservas crudas en S3 y las expone como `viajes_raw.reservas`.
2. Un proceso externo de curación publica la tabla Parquet `viajes_curated.reservas` en Glue Catalog. El modelo `base_viajes_raw_reservas` permite consultar la fuente cruda, mientras que los marts analíticos parten de la tabla curada.
3. `stg_reservas` normaliza nombres y tipos, y conserva una fila por reserva, eligiendo la actualización más reciente.
4. Los marts agregan las reservas para análisis por mes/aerolínea, ruta y pasajero; otro modelo mantiene el estado consolidado de las reservas mediante cargas incrementales.

La carga/curación hacia S3, Glue y Athena es un prerrequisito externo: este repositorio contiene las transformaciones dbt, no esos procesos de ingestión.

Las pruebas configuradas comprueban, entre otros aspectos, que las reservas de staging tengan identificador único y no nulo, que origen y destino tengan formato de tres letras mayúsculas, y que las tarifas y fechas estén dentro de los rangos definidos. La tarifa superior a 15.000 USD se configura como advertencia. También se comprueba la frescura de la fuente curada.

**Nota sobre reconciliación:** la prueba `assert_reconciliacion_ingresos_aerolinea` compara la suma de todas las reservas de staging con la suma del mart de ingresos, que filtra los estados a `CONFIRMED` y `MODIFIED`. Si existen otros estados, la diferencia puede ser legítima según la regla actual; debe validarse antes de interpretar el resultado como un error de datos.

## Documentación operativa

Consulta [`docs/setup_and_runbook.md`](docs/setup_and_runbook.md) para configurar AWS y dbt, desplegar modelos, ejecutar controles y diagnosticar errores frecuentes.
