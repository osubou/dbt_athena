{{ config(materialized='table' , table_type='iceberg') }}
select id_viajero,
count(distinct id_reserva) as total_viajes,
sum(precio_usd) as total_gastado_usd,
round(avg(precio_usd), 2) as promedio_gastado_usd
from {{ ref('stg_reservas') }}
where estado_reserva in ('CONFIRMED', 'MODIFIED')
group by 1