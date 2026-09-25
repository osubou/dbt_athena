{{ config(
    materialized='view'
) }}

with source as (
    select * from {{ source('viajes_curated', 'reservas') }}
),

cleaned as (
    select
        booking_id as id_reserva,
        cast(booking_date as date) as fecha_reserva,
        traveler_id as id_viajero,
        upper(trim(origin)) as origen,
        upper(trim(destination)) as destino,
        upper(trim(airline)) as codigo_aerolinea,
        fare_amount as precio_local,
        currency as moneda,
        fare_usd as precio_usd,
        status as estado_reserva,
        cast(updated_at as timestamp) as fecha_actualizacion,
        anio as partition_anio,
        mes as partition_mes,
        -- Deduplicación: ordena por última actualización
        row_number() over (
            partition by booking_id 
            order by updated_at desc
        ) as rn
    from source
)

select 
    id_reserva,
    fecha_reserva,
    id_viajero,
    origen,
    destino,
    codigo_aerolinea,
    precio_local,
    moneda,
    precio_usd,
    estado_reserva,
    fecha_actualizacion,
    partition_anio,
    partition_mes
from cleaned
where rn = 1