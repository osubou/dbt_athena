{{ config(
    materialized='incremental',
    incremental_strategy='merge',
    unique_key='id_reserva',
    table_type='iceberg'
) }}

select
    id_reserva,
    fecha_reserva,
    id_viajero,
    origen,
    destino,
    codigo_aerolinea,
    precio_usd,
    estado_reserva,
    fecha_actualizacion
from {{ ref('stg_reservas') }}

{% if is_incremental() %}
  -- En ejecuciones incrementales, solo procesamos registros actualizados
  where fecha_actualizacion > (select max(fecha_actualizacion) from {{ this }})
{% endif %}