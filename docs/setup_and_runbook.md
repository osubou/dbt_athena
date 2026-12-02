# Setup y runbook

Guía para preparar el entorno, ejecutar el proyecto dbt y diagnosticar los problemas operativos habituales.

## 1. Prerrequisitos

- Python 3.11 y `pip`.
- AWS CLI configurada con un perfil o credenciales de entorno. La identidad debe poder consultar Athena, leer Glue Catalog y leer/escribir en los prefijos S3 usados por Athena y dbt.
- Una ubicación S3 propia para los datos creados por dbt y otra para los resultados de consulta de Athena.
- Las tablas `awsdatacatalog.viajes_raw.reservas` y `awsdatacatalog.viajes_curated.reservas` creadas y accesibles. La segunda debe contener las columnas referenciadas por `stg_reservas`.

La ingestión del CSV, el proceso de curación con AWS Glue y la creación de tablas externas no están implementados en este repositorio. Deben estar operativos antes de construir los modelos.

## 2. Preparar el entorno local (Windows / PowerShell)

Desde la raíz del proyecto:

```powershell
py -3.11 -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
python -m pip install dbt-athena-community
dbt --version
```

Si PowerShell impide activar el entorno virtual por la política de ejecución, sigue la política de tu organización o ejecuta los comandos de Python usando `.\.venv\Scripts\python.exe`.

Instala las dependencias dbt del proyecto:

```powershell
dbt deps
```

Esto instala, entre otros, los paquetes fijados en `package-lock.yml`.

## 3. Configurar AWS y el perfil dbt

El proyecto solicita el perfil `Analytics_athena` en `dbt_project.yml`. Crea `%USERPROFILE%\.dbt\profiles.yml` con la configuración siguiente y sustituye los prefijos S3 de ejemplo por ubicaciones de tu cuenta:

```yaml
Analytics_athena:
  target: dev
  outputs:
    dev:
      type: athena
      database: awsdatacatalog
      schema: viajes_curated
      region_name: eu-north-1
      s3_data_dir: s3://REEMPLAZAR_BUCKET/viajes_curated/
      s3_staging_dir: s3://REEMPLAZAR_BUCKET/athena-dbt-staging/
      threads: 4
```

Configura las credenciales fuera del repositorio. Por ejemplo, con un perfil ya configurado en AWS:

```powershell
$env:AWS_PROFILE = "mi-perfil"
$env:AWS_DEFAULT_REGION = "eu-north-1"
```

También se pueden usar las credenciales temporales que proporcione el mecanismo corporativo de AWS. No guardes claves en `profiles.yml`, en el repositorio ni en archivos compartidos.

Comprueba que dbt encuentra el perfil y que la identidad puede conectarse:

```powershell
dbt debug
```

Revisa que la región, el catálogo, el esquema y ambos prefijos S3 correspondan al entorno esperado. Las rutas S3 de ejemplo no son valores desplegables.

## 4. Ejecución habitual

### Validación completa

```powershell
dbt deps
dbt debug
dbt source freshness
dbt build
```

`dbt build` ejecuta las semillas, pruebas y modelos según sus dependencias. La semilla `aerolineas.csv` alimenta `mart_ingresos_aerolinea`.

### Ejecución por etapas

```powershell
dbt seed
dbt run
dbt test
```

`dbt run` no ejecuta pruebas; usa `dbt build` para un ciclo integrado. Para reconstruir el incremental `mart_reservas_incrementales`, `dbt run --full-refresh --select mart_reservas_incrementales` solicita un reemplazo completo: úsalo solo de forma deliberada, con permisos y coste revisados.

### Inspección y selección

```powershell
dbt ls
dbt compile
dbt build --select stg_reservas+
dbt test --select assert_reconciliacion_ingresos_aerolinea
```

Los modelos analíticos principales son `mart_ingresos_aerolinea`, `mart_analisis_rutas` y `mart_top_pasajeros`. `mart_reservas_incrementales` usa estrategia `merge` y `id_reserva` como clave única.

## 5. CI en GitHub Actions

El flujo `.github/workflows/dbt_ci.yml` se ejecuta en pull requests hacia `main`, pushes a `main` y manualmente. Instala Python 3.11 y `dbt-athena-community`, crea un perfil, ejecuta `dbt deps`, `dbt debug` y `dbt build`.

Antes de habilitarlo:

1. Sustituye en el workflow `s3://mi-bucket-viajes-oussama/...` por prefijos válidos y autorizados para el entorno de CI.
2. Configura los secretos `AWS_ACCESS_KEY_ID` y `AWS_SECRET_ACCESS_KEY` en GitHub Actions, o adapta el flujo al mecanismo de identidad temporal aprobado por el equipo.
3. Confirma que la identidad de CI tiene acceso a Athena, Glue y S3. No imprimas ni registres credenciales en los logs.

El workflow actual contiene una ruta S3 de ejemplo; un build de CI no funcionará hasta que se configure con recursos reales.

## 6. Runbook de incidencias

### dbt no encuentra el perfil

- Confirma que el archivo está en `%USERPROFILE%\.dbt\profiles.yml`.
- Verifica que la clave superior se llama exactamente `Analytics_athena`.
- Ejecuta `dbt debug` desde la raíz del proyecto.

### Error de credenciales o acceso denegado

- Comprueba `AWS_PROFILE`, la región y el vencimiento de las credenciales.
- Verifica con el responsable de AWS que la identidad tenga permisos para el catálogo/consultas y para leer o escribir en los prefijos S3 configurados.
- No copies credenciales a archivos del proyecto para intentar resolver el error.

### Athena no puede escribir resultados

- Comprueba que `s3_staging_dir` apunta a un bucket y prefijo existentes en la región configurada.
- Confirma permisos de escritura/lectura y la configuración de cifrado o políticas de bucket del entorno.
- Comprueba en Athena que el workgroup activo permite usar esa ubicación de resultados.

### No se encuentra una tabla o una columna

- Confirma en Glue Catalog los nombres `viajes_raw.reservas` y `viajes_curated.reservas`.
- Verifica el catálogo (`awsdatacatalog`), la región y el esquema seleccionados.
- Compara las columnas de la tabla curada con las que usa `models/staging/stg_reservas.sql`; por ejemplo, `booking_id`, `fare_amount`, `fare_usd`, `status`, `updated_at`, `anio` y `mes`.
- Si Glue aún no refleja los datos, resuelve primero la carga/curación externa a este proyecto y vuelve a ejecutar `dbt source freshness`.

### Falla la reconciliación de ingresos

`assert_reconciliacion_ingresos_aerolinea` compara la suma de `precio_usd` de todo `stg_reservas` con el total del mart. El mart filtra estados `CONFIRMED` y `MODIFIED`, mientras que el test actualmente no aplica ese filtro. Si hay reservas con otros estados, valida primero cuál es la regla de negocio esperada antes de interpretar la diferencia.

### El incremental no incorpora registros

`mart_reservas_incrementales` filtra en modo incremental por `fecha_actualizacion > max(fecha_actualizacion)` ya cargada. Revisa si los datos nuevos tienen una marca temporal mayor que el máximo procesado. Si hay llegadas tardías o actualizaciones con la misma marca temporal, evalúa el comportamiento con el responsable del modelo antes de hacer una recarga completa.

## 7. Limpieza local

Para borrar los artefactos de compilación y los paquetes instalados por dbt:

```powershell
dbt clean
dbt deps
```

`dbt clean` elimina `target` y `dbt_packages`, tal como está indicado en `dbt_project.yml`. No borra los datos administrados en AWS.
