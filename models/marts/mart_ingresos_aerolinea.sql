{{ config(
    materialized='table',
    table_type='iceberg'
) }}

with reservas as (
    select * from {{ ref('stg_reservas') }}
),

aerolineas as (
    select * from {{ ref('aerolineas') }}
),

ingresos_mensuales as (
    select
        date_trunc('month', r.fecha_reserva) as mes_reserva,
        coalesce(a.airline_name, 'Desconocida') as nombre_aerolinea,
        coalesce(a.is_low_cost, false) as es_low_cost,
        count(r.id_reserva) as total_vuelos,
        sum(r.precio_usd) as ingresos_totales_usd,
        avg(r.precio_usd) as ticket_promedio_usd
    from reservas r
    left join aerolineas a on r.codigo_aerolinea = a.airline_code
    where r.estado_reserva in ('CONFIRMED', 'MODIFIED')
    group by 1, 2, 3
)

select * from ingresos_mensuales