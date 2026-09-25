{{ config(
    materialized='table',
    table_type='iceberg'
) }}

with reservas as (
    select * from {{ ref('stg_reservas') }}
    where estado_reserva in ('CONFIRMED', 'MODIFIED')
)

select
    concat(origen, '-', destino) as codigo_ruta,
    origen,
    destino,
    count(distinct id_reserva) as total_reservas,
    count(distinct id_viajero) as pasajeros_unicos,
    sum(precio_usd) as ingresos_totales_usd,
    round(avg(precio_usd), 2) as precio_promedio_usd,
    {{ clasificar_precio('avg(precio_usd)') }} as categoria_tarifa
from reservas
group by 1, 2, 3