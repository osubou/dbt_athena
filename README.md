# Analytics_athena

Proyecto de analítica con [dbt](https://www.getdbt.com/) y Amazon Athena. Transforma datos de reservas registrados en AWS Glue Catalog en modelos de staging y marts para analizar ingresos, rutas y pasajeros.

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

## Qué contiene

| Área | Contenido |
| --- | --- |
| `models/staging/` | Lectura de fuentes y vista deduplicada `stg_reservas`. |
| `models/marts/` | Ingresos mensuales por aerolínea, análisis de rutas, top de pasajeros e historial incremental de reservas. Los marts se configuran como tablas Iceberg en Athena. |
| `seeds/aerolineas.csv` | Catálogo de aerolíneas usado por `mart_ingresos_aerolinea`. |
| `macros/` | Macro para clasificar el precio medio como Económico, Estándar o Premium. |
| `tests/` y archivos `schema.yml` | Pruebas de calidad y reconciliación de ingresos. |
| `.github/workflows/dbt_ci.yml` | Flujo de CI que ejecuta `dbt debug` y `dbt build` al abrir pull requests o publicar cambios en `main`. |

## Orígenes y flujo de datos

El proyecto espera que AWS Glue Catalog exponga:

- `awsdatacatalog.viajes_raw.reservas`: origen crudo, descrito como CSV.
- `awsdatacatalog.viajes_curated.reservas`: datos curados (Parquet), incluyendo los campos usados por los modelos, como `booking_id`, `booking_date`, `traveler_id`, `fare_amount`, `fare_usd`, `status`, `updated_at`, `anio` y `mes`.

`stg_reservas` consume la tabla curada, normaliza campos y conserva el registro más actualizado por reserva. Los marts de ingresos y rutas filtran reservas con estado `CONFIRMED` o `MODIFIED`. La carga/curación de datos hacia S3, Glue y Athena es un prerrequisito externo: este repositorio contiene las transformaciones dbt, no el proceso de ingestión.

## Documentación operativa

Consulta [`docs/setup_and_runbook.md`](docs/setup_and_runbook.md) para configurar AWS y dbt, desplegar modelos, ejecutar controles y diagnosticar errores frecuentes.
